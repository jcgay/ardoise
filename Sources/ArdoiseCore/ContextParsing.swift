import Foundation

/// Turns raw facts gathered from the frontmost app into a `TaskContext`. No AppKit here, so it is unit tested.
public enum ContextParsing {
    /// A Slack link copied longer ago than this is probably not about what the user is capturing.
    public static let slackClipboardMaxAge: TimeInterval = 60

    public static func browser(url: URL, title: String, bundleID: String) -> TaskContext {
        if url.host == "mail.google.com" {
            return TaskContext(kind: .gmail, label: gmailSubject(title), url: url, bundleID: bundleID)
        }
        return TaskContext(kind: .browser, label: title.isEmpty ? (url.host ?? url.absoluteString) : title, url: url, bundleID: bundleID)
    }

    /// Gmail titles read "Subject - account@domain - Gmail" (or the Workspace name instead of Gmail).
    private static func gmailSubject(_ title: String) -> String {
        let parts = title.components(separatedBy: " - ")
        guard parts.count >= 3, parts[parts.count - 2].contains("@") else { return title }
        return parts.dropLast(2).joined(separator: " - ")
    }

    /// The conversation comes from the window title and the page's address; the link to a message only
    /// from a fresh clipboard, as Slack exposes none.
    public static func slack(windowTitle: String?, page: URL? = nil, clipboard: String?, changedAt: Date?, now: Date) -> TaskContext {
        let fresh = changedAt.map { now.timeIntervalSince($0) <= slackClipboardMaxAge } ?? false
        let url = fresh ? clipboard.flatMap(httpURL).flatMap { isSlackMessage($0) ? $0 : nil } : nil
        return TaskContext(kind: .slack, label: windowTitle.flatMap(slackConversation) ?? "Slack",
                           url: url ?? page.flatMap(slackConversationLink), bundleID: "com.tinyspeck.slackmacgap")
    }

    /// The app link to the conversation shown at "https://app.slack.com/client/<team>/<conversation>";
    /// nil for the other views ("threads", "later"…), which have no uppercase id.
    private static func slackConversationLink(_ page: URL) -> URL? {
        let parts = page.pathComponents  // ["/", "client", team, conversation]
        guard page.host == "app.slack.com", parts.count >= 4, parts[1] == "client",
              let first = parts[3].first, "CDG".contains(first) else { return nil }
        return slackChannelLink([URLQueryItem(name: "team", value: parts[2]), URLQueryItem(name: "id", value: parts[3])])
    }

    /// Slack titles read "Name (DM) - Workspace - [3 new items -] Slack" or "name (Channel) - …".
    private static func slackConversation(_ title: String) -> String? {
        let parts = title.components(separatedBy: " - ")
        guard parts.count >= 3, parts.last == "Slack", var name = parts.first, !name.isEmpty else { return nil }
        if name.hasSuffix(" (Channel)") { return "#" + name.dropLast(" (Channel)".count) }
        if name.hasSuffix(")"), let open = name.range(of: " (", options: .backwards) { name = String(name[..<open.lowerBound]) }
        return name
    }

    private static func isSlackMessage(_ url: URL) -> Bool {
        (url.host?.hasSuffix(".slack.com") ?? false) && url.path.hasPrefix("/archives/")
    }

    /// Slack's own link to a message, which the app opens directly; the https permalink goes through
    /// a browser tab that hands over to the app and then takes the focus back.
    /// `teamIDs` maps a workspace host ("acme.slack.com") to its team id, which the permalink lacks.
    public static func slackAppLink(_ url: URL, teamIDs: [String: String]) -> URL? {
        let parts = url.pathComponents  // ["/", "archives", channel, "p1700000000123456"]
        guard isSlackMessage(url), parts.count >= 3, let team = url.host.flatMap({ teamIDs[$0] }) else { return nil }
        var items = [URLQueryItem(name: "team", value: team), URLQueryItem(name: "id", value: parts[2])]
        if parts.count >= 4, parts[3].hasPrefix("p"), parts[3].count > 7 {
            let digits = parts[3].dropFirst()
            items.append(URLQueryItem(name: "message", value: "\(digits.dropLast(6)).\(digits.suffix(6))"))
        }
        return slackChannelLink(items)
    }

    private static func slackChannelLink(_ items: [URLQueryItem]) -> URL? {
        var link = URLComponents()
        link.scheme = "slack"
        link.host = "channel"
        link.queryItems = items
        return link.url
    }

    /// Workspace hosts to team ids, from the Slack desktop app's `storage/root-state.json`.
    public static func slackTeamIDs(rootState: Data) -> [String: String] {
        struct State: Decodable {
            struct Workspace: Decodable { let id: String; let url: URL }
            let workspaces: [String: Workspace]
        }
        guard let state = try? JSONDecoder().decode(State.self, from: rootState) else { return [:] }
        return Dictionary(state.workspaces.values.compactMap { w in w.url.host.map { ($0, w.id) } }) { first, _ in first }
    }

    public static func intellij(windowTitle: String, documentURL: URL?) -> TaskContext {
        let url = documentURL.flatMap { document -> URL? in
            guard document.isFileURL else { return nil }
            var components = URLComponents(string: "idea://open")!
            components.queryItems = [URLQueryItem(name: "file", value: document.path)]
            return components.url
        }
        return TaskContext(kind: .intellij, label: windowTitle, url: url, bundleID: "com.jetbrains.intellij")
    }

    /// A link the user pasted by hand in the capture panel.
    public static func pasted(_ text: String) -> TaskContext? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // A link copied from an address bar often comes without its scheme.
        let schemeless = !text.contains("://") && text.contains(".") && !text.contains(where: \.isWhitespace)
        guard let url = httpURL(text) ?? (schemeless ? httpURL("https://\(text)") : nil) else { return nil }
        if isSlackMessage(url) { return TaskContext(kind: .slack, label: "Slack", url: url) }
        if url.host == "mail.google.com" { return TaskContext(kind: .gmail, label: "Gmail", url: url) }
        return TaskContext(kind: .browser, label: url.host ?? url.absoluteString, url: url)
    }

    /// A link written in the title becomes the task's context and leaves the title, which keeps it
    /// only when the chosen context points elsewhere or when nothing else would be left.
    public static func linkInTitle(_ title: String, context: TaskContext?) -> (title: String, context: TaskContext?) {
        let words = title.split(whereSeparator: \.isWhitespace)
        guard let word = words.first(where: { httpURL(String($0)) != nil }),
              let found = pasted(String(word)) else { return (title, context) }
        guard context == nil || context?.url == found.url else { return (title, context) }
        let rest = words.filter { $0 != word }.joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: ":-–—").union(.whitespaces))
        return (rest.isEmpty ? title : rest, context ?? found)
    }

    public static let copiedSelectionMaxAge: TimeInterval = 5

    /// Text copied just before the capture, standing in for a selection Accessibility cannot read:
    /// Claude Code copies what it selects itself, Herdr's terminals expose no text. A lone link is left
    /// out: it is the task's context (a Slack message link), not its title.
    public static func copiedSelection(_ clipboard: String?, changedAt: Date?, now: Date) -> String? {
        guard let clipboard, let changedAt, now.timeIntervalSince(changedAt) <= copiedSelectionMaxAge,
              httpURL(clipboard) == nil else { return nil }
        return clipboard
    }

    /// Text selected in the frontmost app, as a one-line task title; nil when there is nothing to keep.
    public static func selectionTitle(_ selection: String?) -> String? {
        let words = selection?.split(whereSeparator: \.isWhitespace) ?? []
        guard !words.isEmpty else { return nil }
        let line = words.joined(separator: " ")
        // A whole selected page is not a title: the start says what it is about.
        guard line.count > 200 else { return line }
        let start = line.prefix(199)
        // Cut after the last whole word, so no truncated link ends up as the task's context.
        let cut = start.lastIndex(of: " ").map { start[...$0] } ?? start
        return cut + "…"
    }

    public static func app(name:String, bundleID: String?, windowTitle: String?) -> TaskContext {
        let title = windowTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return TaskContext(kind: .app, label: title.isEmpty ? name : "\(name) · \(title)", bundleID: bundleID)
    }

    private static func httpURL(_ text: String) -> URL? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host != nil else { return nil }
        return url
    }

    /// Returns `work`'s result, or `fallback` if it takes longer than `timeout`.
    /// Unlike a task group, it does not wait for `work` to finish: a hung AppleScript is simply abandoned.
    public static func firstResult<T: Sendable>(
        timeout: Duration, fallback: T, _ work: @escaping @Sendable () async -> T
    ) async -> T {
        let gate = OnceGate<T>()
        return await withCheckedContinuation { continuation in
            gate.set(continuation)
            Task { gate.resume(await work()) }
            Task {
                try? await Task.sleep(for: timeout)
                gate.resume(fallback)
            }
        }
    }
}

/// Resumes a continuation with the first value it receives and ignores the others.
private final class OnceGate<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T, Never>?

    func set(_ continuation: CheckedContinuation<T, Never>) {
        lock.withLock { self.continuation = continuation }
    }

    func resume(_ value: T) {
        let pending = lock.withLock {
            defer { continuation = nil }
            return continuation
        }
        pending?.resume(returning: value)
    }
}
