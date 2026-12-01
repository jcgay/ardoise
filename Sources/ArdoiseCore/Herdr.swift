import Foundation

/// Where a task was noted in the Herdr desktop app.
public struct HerdrLocation: Codable, Equatable, Sendable {
    public var space: String
    public var terminal: String
    /// The terminal's working directory, where its Claude session can be resumed.
    public var folder: String
    /// The repository's main checkout, opened when `folder` was a worktree deleted since.
    public var checkout: String?
    public var claudeSession: String?

    public init(space: String, terminal: String, folder: String, checkout: String? = nil, claudeSession: String? = nil) {
        self.space = space
        self.terminal = terminal
        self.folder = folder
        self.checkout = checkout
        self.claudeSession = claudeSession
    }
}

/// How to take the user back to a Herdr location.
public enum HerdrAction: Equatable, Sendable {
    case focus(terminal: String)
    /// `space`: the local space already showing `folder`, else a new space.
    case resume(space: String?, folder: String, session: String)
    case select(space: String)
    case newSpace(folder: String)
    case folderGone(checkout: String?)
}

/// Reads the outputs of `herdr-app status`, `herdr-app ls`, `hc get`, `hc ls` and Claude Code's
/// `~/.claude/sessions/<pid>.json`.
public enum HerdrParsing {
    private struct Status: Decodable {
        let space: String?
        let focused_pane: String?
        let agent: String?
    }

    private struct Listing: Decodable {
        struct Space: Decodable {
            struct Tab: Decodable {
                struct Terminal: Decodable { let terminal: String; let pane: String? }
                let terminals: [Terminal]
            }
            let id: String
            let name: String?
            let folder: String?
            let machine: String?
            let tabs: [Tab]
        }
        let spaces: [Space]
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ data: Data) -> T? {
        try? JSONDecoder().decode(type, from: data)
    }

    /// The shown local space and its focused terminal: the focused agent's, else the focused pane's.
    public static func focus(status: Data, ls: Data) -> (space: String, spaceName: String?, spaceFolder: String?, terminal: String)? {
        guard let status = decode(Status.self, status), let listing = decode(Listing.self, ls),
              let space = listing.spaces.first(where: { $0.id == status.space }), space.machine == nil
        else { return nil }
        let terminals = space.tabs.flatMap(\.terminals)
        guard let terminal = status.agent ?? terminals.first(where: { $0.pane != nil && $0.pane == status.focused_pane })?.terminal
        else { return nil }
        return (space.id, space.name, space.folder, terminal)
    }

    public static func terminal(get: Data) -> (live: Bool, pid: Int32?, cwd: String?, title: String?)? {
        struct Get: Decodable {
            struct Foreground: Decodable { let pid: Int32?; let cwd: String? }
            let state: String?
            let cwd: String?
            let title: String?
            let foreground: Foreground?
        }
        guard let get = decode(Get.self, get) else { return nil }
        return (get.state == "live", get.foreground?.pid, get.foreground?.cwd ?? get.cwd, get.title)
    }

    public static func claudeSession(sessionFile: Data) -> (pid: Int32, session: String)? {
        struct File: Decodable { let pid: Int32?; let sessionId: String? }
        guard let file = decode(File.self, sessionFile), let pid = file.pid, let session = file.sessionId else { return nil }
        return (pid, session)
    }

    /// The session of the Claude process `pid` or of its direct child: Herdr starts agents as
    /// `fish -lic "command claude …"`, and hc reports fish as the foreground process.
    /// `sessions`: session id by Claude pid.
    public static func claudeSession(under pid: Int32, sessions: [Int32: String], parentOf: (Int32) -> Int32?) -> String? {
        sessions[pid] ?? sessions.first { parentOf($0.key) == pid }?.value
    }

    /// The main checkout from `git rev-parse --path-format=absolute --git-common-dir`.
    public static func checkout(gitCommonDir: String) -> String? {
        let path = gitCommonDir.trimmingCharacters(in: .whitespacesAndNewlines)
        guard path.hasSuffix("/.git") else { return nil }
        return String(path.dropLast("/.git".count))
    }

    public static func liveClaudeTerminals(hcLs: Data) -> [String] {
        struct Ls: Decodable {
            struct Terminal: Decodable { let address: String; let agent: String?; let state: String? }
            let terminals: [Terminal]
        }
        return decode(Ls.self, hcLs)?.terminals.filter { $0.state == "live" && $0.agent == "claude-code" }.map(\.address) ?? []
    }

    /// Compared resolved: a space may show `~/dev/x` while hc reports the symlink's target.
    public static func spaceShowing(folder: String, ls: Data) -> String? {
        let target = resolved(folder)
        return decode(Listing.self, ls)?.spaces.first { $0.machine == nil && $0.folder.map(resolved) == target }?.id
    }

    private static func resolved(_ path: String) -> String {
        URL(fileURLWithPath: path).resolvingSymlinksInPath().path
    }

    public static func spaceExists(_ id: String, ls: Data) -> Bool {
        decode(Listing.self, ls)?.spaces.contains { $0.id == id } ?? false
    }

    /// `runningIn`: the live terminal running the location's Claude session, if any.
    public static func action(for location: HerdrLocation, runningIn: String?, spaceExists: Bool,
                              spaceShowingFolder: String?, folderExists: Bool) -> HerdrAction {
        if let runningIn { return .focus(terminal: runningIn) }
        if location.claudeSession == nil, spaceExists { return .select(space: location.space) }
        // wt-prune deletes merged worktrees: a session cannot be resumed outside its folder.
        guard folderExists else { return .folderGone(checkout: location.checkout) }
        if let session = location.claudeSession {
            return .resume(space: spaceShowingFolder, folder: location.folder, session: session)
        }
        return .newSpace(folder: location.folder)
    }

    /// The terminal title (Claude sets it to the conversation's topic), else the space name, then the folder.
    public static func label(title: String?, spaceName: String?, folder: String) -> String {
        let leaf = URL(fileURLWithPath: folder).lastPathComponent
        let name = [title, spaceName].lazy
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        guard let name, name != leaf else { return leaf }
        return "\(name) · \(leaf)"
    }
}
