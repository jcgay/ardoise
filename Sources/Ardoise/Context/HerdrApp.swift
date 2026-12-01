import AppKit
import ArdoiseCore

/// Command-line tools. Apps launched from Finder get a minimal PATH, so known install paths are tried.
enum CLI {
    private static let directories = ["/opt/homebrew/bin", "/usr/local/bin", "\(NSHomeDirectory())/.local/bin", "/usr/bin"]

    static func executable(_ name: String) -> URL? {
        directories.map { URL(fileURLWithPath: "\($0)/\(name)") }.first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    /// Standard output, or nil if the tool is missing, fails or runs past `timeout` (then it is killed).
    static func run(_ name: String, _ arguments: [String], timeout: TimeInterval = 3) async -> Data? {
        guard let executable = executable(name) else { return nil }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                let process = Process()
                let pipe = Pipe()
                process.executableURL = executable
                process.arguments = arguments
                process.standardOutput = pipe
                process.standardError = FileHandle.nullDevice
                do { try process.run() } catch { return continuation.resume(returning: nil) }
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { if process.isRunning { process.terminate() } }
                // Read while it runs: waiting first would deadlock once the output fills the pipe buffer.
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                continuation.resume(returning: process.terminationReason == .exit && process.terminationStatus == 0 ? data : nil)
            }
        }
    }
}

/// The Herdr desktop app, driven through `herdr-app` (window) and `hc` (its terminals).
enum HerdrApp {
    static let bundleID = "dev.herdr.app"

    /// The focused terminal of the shown space, with the Claude session it runs, if any.
    static func capture() async -> TaskContext? {
        guard let status = await CLI.run("herdr-app", ["status"]), let ls = await CLI.run("herdr-app", ["ls"]),
              let focus = HerdrParsing.focus(status: status, ls: ls) else { return nil }
        let terminal = await CLI.run("hc", ["get", focus.terminal]).flatMap(HerdrParsing.terminal(get:))
        guard let folder = terminal?.cwd ?? focus.spaceFolder else { return nil }
        let commonDir = await CLI.run("git", ["-C", folder, "rev-parse", "--path-format=absolute", "--git-common-dir"])
        let location = HerdrLocation(
            space: focus.space, terminal: focus.terminal, folder: folder,
            checkout: commonDir.flatMap { HerdrParsing.checkout(gitCommonDir: String(decoding: $0, as: UTF8.self)) },
            claudeSession: terminal?.pid.flatMap(claudeSession(pid:)))
        let label = HerdrParsing.label(title: terminal?.title, spaceName: focus.spaceName, folder: folder)
        return TaskContext(kind: .herdr, label: label, bundleID: bundleID, herdr: location)
    }

    @MainActor
    static func open(_ location: HerdrLocation, label: String) async {
        let ls = await CLI.run("herdr-app", ["ls"]) ?? Data()
        let action = HerdrParsing.action(
            for: location, runningIn: await terminalRunning(location),
            spaceExists: HerdrParsing.spaceExists(location.space, ls: ls),
            spaceShowingFolder: HerdrParsing.spaceShowing(folder: location.folder, ls: ls),
            folderExists: FileManager.default.fileExists(atPath: location.folder))
        switch action {
        case .focus(let terminal):
            await run("agent.focus", ["terminal": terminal])
        case .resume(let space, let folder, let session):
            let tab = "↺ \(label.prefix(30))", argv = ["claude", "--resume", session]
            if let space {
                await run("tab.new", ["space": space, "folder": folder, "name": tab, "argv": argv])
            } else {
                await run("space.new", ["folder": folder, "tab": tab, "argv": argv])
            }
        case .select(let space):
            await run("space.select", ["id": space])
        case .newSpace(let folder):
            await run("space.new", ["folder": folder])
        case .folderGone(let checkout):
            let alert = NSAlert()
            alert.messageText = "Worktree supprimé"
            alert.informativeText = "Le dossier \(location.folder) n'existe plus" + (location.claudeSession == nil ? "." : " : la session Claude ne peut pas être reprise.")
                + (checkout == nil ? "" : " Ardoise ouvre le dépôt à la place.")
            alert.runModal()
            if let checkout { await run("space.new", ["folder": checkout]) }
        }
    }

    /// The live terminal running the location's Claude session: the captured one first, then any Claude terminal.
    private static func terminalRunning(_ location: HerdrLocation) async -> String? {
        guard let session = location.claudeSession else { return nil }
        let others = await CLI.run("hc", ["ls"]).map(HerdrParsing.liveClaudeTerminals(hcLs:)) ?? []
        for terminal in [location.terminal] + others.filter({ $0 != location.terminal }) {
            guard let info = await CLI.run("hc", ["get", terminal]).flatMap(HerdrParsing.terminal(get:)),
                  info.live, let pid = info.pid else { continue }
            if claudeSession(pid: pid) == session { return terminal }
        }
        return nil
    }

    /// Claude Code writes `~/.claude/sessions/<pid>.json` for each running session.
    private static func claudeSession(pid: Int32) -> String? {
        let folder = URL(fileURLWithPath: "\(NSHomeDirectory())/.claude/sessions")
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        let entries = files.filter { $0.pathExtension == "json" }
            .compactMap { (try? Data(contentsOf: $0)).flatMap(HerdrParsing.claudeSession(sessionFile:)) }
        let sessions = Dictionary(entries.map { ($0.pid, $0.session) }, uniquingKeysWith: { first, _ in first })
        return HerdrParsing.claudeSession(under: pid, sessions: sessions, parentOf: parent(of:))
    }

    private static func parent(of pid: Int32) -> Int32? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return Int32(info.pbi_ppid)
    }

    private static func run(_ command: String, _ arguments: [String: Any]) async {
        guard let json = try? JSONSerialization.data(withJSONObject: arguments) else { return }
        _ = await CLI.run("herdr-app", ["do", command, String(decoding: json, as: UTF8.self)])
    }
}
