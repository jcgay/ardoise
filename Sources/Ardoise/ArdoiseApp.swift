import ArdoiseCore
import KeyboardShortcuts
import SwiftUI
import UserNotifications

@main
struct ArdoiseApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Ardoise", id: "day") {
            DayView(store: AppState.store)
        }
        Window("Plus tard", id: "later") {
            LaterView(store: AppState.store)
        }
        .defaultSize(width: 520, height: 400)
        Window("Historique", id: "history") {
            HistoryView(store: AppState.store)
        }
        .defaultSize(width: 520, height: 480)
        Window("Revue", id: "review") {
            ReviewView(store: AppState.store)
        }
        .windowResizability(.contentSize)
        MenuBarExtra {
            MenuContent()
        } label: {
            MenuBarLabel()
        }
        Settings {
            SettingsView()
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Capturer") { AppState.capture.show() }.keyboardShortcut("n")
            }
            // In the menus rather than the toolbar, so the shortcuts work from every Ardoise window.
            CommandGroup(before: .windowList) { WindowCommands() }
            // The system item looks for a help book Ardoise does not have, and says help is unavailable.
            CommandGroup(replacing: .help) {
                Link("Aide d'Ardoise", destination: URL(string: "https://github.com/jcgay/ardoise#keyboard-shortcuts")!)
            }
            TaskCommands()
        }
    }
}

private struct WindowCommands: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Journée") { openWindow(id: "day") }.keyboardShortcut("0")
        Button("Plus tard") { openWindow(id: "later") }.keyboardShortcut("l")
        Button("Historique") { openWindow(id: "history") }.keyboardShortcut("y")
        Button("Faire la revue") { openWindow(id: "review") }.keyboardShortcut("r")
        Divider()
    }
}

extension Store {
    /// Leftovers from past days, or tasks still open today: what the review would sort.
    var hasReview: Bool { !toTriage().isEmpty || !reviewList(.today).isEmpty }
}

/// Objects living as long as the app.
@MainActor
enum AppState {
    static let store = Store(fileURL: Store.defaultFileURL)
    static let clipboard = ClipboardWatcher()
    static let capture = CaptureController(store: store, detector: ContextDetector(clipboard: clipboard))
}

private struct MenuContent: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Ouvrir la journée") { open("day") }
        Button("Capturer") { AppState.capture.show() }
            .globalKeyboardShortcut(.capture)
        Button("Faire la revue") { open("review") }
            .disabled(!AppState.store.hasReview)
        Divider()
        SettingsLink { Text("Réglages…") }
        Button("Quitter") { NSApp.terminate(nil) }
    }

    private func open(_ id: String) {
        openWindow(id: id)
        NSApp.activate()
    }
}

/// The menu bar icon is always alive, so it relays requests to open the review (from the notification),
/// shows when leftovers wait, and keeps the review reminder (and the count it gives) in step with today's open tasks.
private struct MenuBarLabel: View {
    @Environment(\.openWindow) private var openWindow
    private let store = AppState.store
    /// A checkmark for a second after a capture: swapped, not animated, so Reduce Motion has nothing to tone down.
    @State private var captured = false

    var body: some View {
        let leftovers = !store.toTriage().isEmpty
        Group {
            if captured {
                Image(systemName: "checkmark").accessibilityLabel("Ardoise, tâche ajoutée")
            } else {
                Image(nsImage: leftovers ? MenuBarIcon.attention : MenuBarIcon.image)
                    .accessibilityLabel(leftovers ? "Ardoise, tâches des jours passés à trier" : "Ardoise")
            }
        }
        .task(id: captured) {
            guard captured else { return }
            try? await Task.sleep(for: .seconds(1.2))
            captured = false
        }
        .onReceive(NotificationCenter.default.publisher(for: .taskCaptured)) { _ in
            captured = true
            AccessibilityNotification.Announcement("Tâche ajoutée").post()
        }
        .onChange(of: "\(store.today.iso) \(store.reviewList(.today).count)", initial: true) {
            ReviewReminder.reschedule(store: store)
        }
        .onReceive(NotificationCenter.default.publisher(for: .openReview)) { _ in
            openWindow(id: "review")
            NSApp.activate()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppState.clipboard.start()
        KeyboardShortcuts.onKeyUp(for: .capture) { AppState.capture.show() }
        // The day switches at 04:00: a Mac that slept overnight must not keep showing yesterday.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AppState.store.refreshToday() }
        }
        // Nor one that stayed awake past it: the menu bar dot and the reminder follow the day.
        Timer.scheduledTimer(withTimeInterval: 15 * 60, repeats: true) { _ in
            MainActor.assumeIsolated { AppState.store.refreshToday() }
        }
        UNUserNotificationCenter.current().delegate = self
    }

    /// `ardoise done` asks for its change here, so the app stays the only writer of the tasks file.
    func application(_ application: NSApplication, open urls: [URL]) {
        for id in urls.compactMap(ArdoiseURL.doneID(from:)) {
            AppState.store.markDone(id)
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        await MainActor.run { NotificationCenter.default.post(name: .openReview, object: nil) }
    }
}
