import ArdoiseCore
import KeyboardShortcuts
import SwiftUI

@main
struct ArdoiseApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            Text("Ardoise")
                .padding()
        }
    }
}

/// Objects living as long as the app.
@MainActor
enum AppState {
    static let store = Store(fileURL: Store.defaultFileURL)
    static let clipboard = ClipboardWatcher()
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var capture: CaptureController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppState.clipboard.start()
        let capture = CaptureController(store: AppState.store, detector: ContextDetector(clipboard: AppState.clipboard))
        self.capture = capture
        KeyboardShortcuts.onKeyUp(for: .capture) { capture.show() }
    }
}
