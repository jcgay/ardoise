import AppKit
import ArdoiseCore

/// Takes the user back to where a task came from.
@MainActor
enum ContextOpener {
    static func open(_ context: TaskContext) {
        if context.kind == .herdr, let location = context.herdr {
            Task {
                await HerdrApp.open(location, label: context.label)
                activate(bundleID: context.bundleID)
            }
        } else if context.kind == .finder, let url = context.url {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else if context.kind == .slack, let url = context.url {
            NSWorkspace.shared.open(ContextParsing.slackAppLink(url, teamIDs: slackTeamIDs()) ?? url)
        } else if let url = context.url {
            NSWorkspace.shared.open(url)
        } else {
            activate(bundleID: context.bundleID)
        }
    }

    /// Slack keeps its workspaces here: the direct download, then the Mac App Store build.
    private static func slackTeamIDs() -> [String: String] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ["Library/Application Support/Slack/storage/root-state.json",
                "Library/Containers/com.tinyspeck.slackmacgap/Data/Library/Application Support/Slack/storage/root-state.json"]
            .lazy.compactMap { try? Data(contentsOf: home.appending(path: $0)) }
            .map(ContextParsing.slackTeamIDs(rootState:))
            .first { !$0.isEmpty } ?? [:]
    }

    private static func activate(bundleID: String?) {
        guard let bundleID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
