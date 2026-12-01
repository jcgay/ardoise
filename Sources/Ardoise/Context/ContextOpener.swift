import AppKit
import ArdoiseCore

/// Takes the user back to where a task came from.
@MainActor
enum ContextOpener {
    static func open(_ context: TaskContext) {
        if context.kind == .herdr, let workspace = context.herdrWorkspaceID {
            Task {
                _ = await Herdr.run(["workspace", "focus", workspace])
                activate(bundleID: context.bundleID)
            }
        } else if context.kind == .finder, let url = context.url {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else if let url = context.url {
            NSWorkspace.shared.open(url)
        } else {
            activate(bundleID: context.bundleID)
        }
    }

    private static func activate(bundleID: String?) {
        guard let bundleID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
