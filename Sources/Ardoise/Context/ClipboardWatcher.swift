import AppKit

/// Remembers when the clipboard last changed: the pasteboard itself has no timestamp,
/// and a Slack link only counts as context if it was copied just before capturing.
@MainActor
final class ClipboardWatcher {
    private(set) var lastChange: Date?
    private var changeCount = NSPasteboard.general.changeCount
    private var timer: Timer?

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
    }

    private func poll() {
        let current = NSPasteboard.general.changeCount
        guard current != changeCount else { return }
        changeCount = current
        lastChange = Date()
    }

    var string: String? { NSPasteboard.general.string(forType: .string) }
}
