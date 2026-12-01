import AppKit
import ArdoiseCore

/// Guesses the context of the app that was frontmost when the capture shortcut was pressed.
@MainActor
struct ContextDetector {
    let clipboard: ClipboardWatcher

    /// Never takes longer than this: the capture panel is usable meanwhile, and a slow app just
    /// yields the generic app context.
    static let timeout = Duration.milliseconds(1500)

    func detect(frontmost app: NSRunningApplication) async -> TaskContext? {
        let bundleID = app.bundleIdentifier ?? ""
        let name = app.localizedName ?? "App"
        let pid = app.processIdentifier
        // Slack has no scripting API: the clipboard is read here, on the main actor.
        if bundleID == "com.tinyspeck.slackmacgap" {
            return ContextParsing.slack(clipboard: clipboard.string, changedAt: clipboard.lastChange, now: Date())
                ?? TaskContext(kind: .slack, label: "Slack", bundleID: bundleID)
        }

        // Everything touching the other app, Accessibility included, runs off the main actor:
        // a hung app must not freeze typing in the capture panel.
        let appOnly = ContextParsing.app(name: name, bundleID: bundleID, windowTitle: nil)
        return await ContextParsing.firstResult(timeout: Self.timeout, fallback: appOnly) {
            if let context = await Self.detectSlow(bundleID: bundleID, pid: pid) { return context }
            return ContextParsing.app(name: name, bundleID: bundleID, windowTitle: Accessibility.focusedWindow(pid: pid)?.title)
        }
    }

    /// Detection paths that may block (AppleScript, external process).
    private nonisolated static func detectSlow(bundleID: String, pid: pid_t) async -> TaskContext? {
        switch bundleID {
        case "com.apple.Safari":
            let tab = await AppleScript.run(#"tell application id "com.apple.Safari" to get {URL, name} of current tab of front window"#)
            return browserContext(tab, bundleID: bundleID)
        case let id where id.hasPrefix("com.google.Chrome"):
            let tab = await AppleScript.run(#"tell application id "\#(id)" to get {URL, title} of active tab of front window"#)
            return browserContext(tab, bundleID: bundleID)
        case "com.apple.finder":
            let path = await AppleScript.run(#"tell application id "com.apple.finder" to get POSIX path of (item 1 of (get selection) as alias)"#)
            guard let path = path?.first else { return nil }
            let url = URL(fileURLWithPath: path)
            return TaskContext(kind: .finder, label: url.lastPathComponent, url: url, bundleID: bundleID)
        case let id where id.hasPrefix("com.jetbrains.intellij"):
            guard let window = Accessibility.focusedWindow(pid: pid) else { return nil }
            var context = ContextParsing.intellij(windowTitle: window.title ?? "IntelliJ IDEA", documentURL: window.document)
            context.bundleID = id
            return context
        case "dev.herdr.app":
            guard let output = await Herdr.run(["api", "snapshot"]) else { return nil }
            return ContextParsing.herdr(snapshotJSON: output)
        default:
            return nil
        }
    }

    private nonisolated static func browserContext(_ values: [String]?, bundleID: String) -> TaskContext? {
        guard let values, values.count == 2, let url = URL(string: values[0]), url.scheme != nil else { return nil }
        return ContextParsing.browser(url: url, title: values[1], bundleID: bundleID)
    }
}

/// Runs AppleScript on one dedicated queue (NSAppleScript is not safe to use concurrently).
enum AppleScript {
    private static let queue = DispatchQueue(label: "ardoise.applescript")

    /// The script's result as strings: one for a text result, several for a list.
    static func run(_ source: String) async -> [String]? {
        await withCheckedContinuation { continuation in
            queue.async {
                var error: NSDictionary?
                let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
                guard error == nil, let result else { return continuation.resume(returning: nil) }
                if result.numberOfItems > 0 {
                    continuation.resume(returning: (1...result.numberOfItems).map { result.atIndex($0)?.stringValue ?? "" })
                } else {
                    continuation.resume(returning: result.stringValue.map { [$0] })
                }
            }
        }
    }
}

/// Front window facts read through the Accessibility API (needs the user's permission).
enum Accessibility {
    struct Window {
        let title: String?
        let document: URL?
    }

    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func focusedWindow(pid: pid_t) -> Window? {
        let app = AXUIElementCreateApplication(pid)
        // The default messaging timeout is about 6 s per call against a hung app.
        AXUIElementSetMessagingTimeout(app, 0.25)
        var window: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &window) == .success,
              let window else { return nil }
        let element = window as! AXUIElement
        let title = string(element, kAXTitleAttribute)
        let document = string(element, kAXDocumentAttribute).flatMap(URL.init(string:))
        return Window(title: title, document: document)
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }
}

/// The `herdr` CLI. Apps launched from Finder get a minimal PATH, so known install paths are tried.
enum Herdr {
    static let executable: URL? = ["/opt/homebrew/bin/herdr", "/usr/local/bin/herdr", "\(NSHomeDirectory())/.local/bin/herdr"]
        .map(URL.init(fileURLWithPath:))
        .first { FileManager.default.isExecutableFile(atPath: $0.path) }

    /// Standard output, or nil if herdr is missing or fails.
    static func run(_ arguments: [String]) async -> Data? {
        guard let executable else { return nil }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                let process = Process()
                let pipe = Pipe()
                process.executableURL = executable
                process.arguments = arguments
                process.standardOutput = pipe
                process.standardError = FileHandle.nullDevice
                do { try process.run() } catch { return continuation.resume(returning: nil) }
                // Read while it runs: waiting first would deadlock once the output fills the pipe buffer.
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                continuation.resume(returning: process.terminationStatus == 0 ? data : nil)
            }
        }
    }
}
