import KeyboardShortcuts
import ServiceManagement
import SwiftUI
import UserNotifications

struct SettingsView: View {
    @AppStorage("reviewHour") private var reviewHour = 18
    @AppStorage("reviewMinute") private var reviewMinute = 0
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var accessibilityGranted = Accessibility.isTrusted
    @State private var automation: [(name: String, status: Automation.Status)] = []
    @State private var notifications = UNAuthorizationStatus.notDetermined

    var body: some View {
        Form {
            KeyboardShortcuts.Recorder("Capture", name: .capture)
            DatePicker("Revue du soir", selection: reviewTime, displayedComponents: .hourAndMinute)
            Toggle("Lancer au démarrage", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, enabled in
                    do {
                        if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    } catch {
                        launchAtLogin = SMAppService.mainApp.status == .enabled
                    }
                }
            Section("Autorisations") {
                LabeledContent("Notifications") {
                    switch notifications {
                    case .authorized, .provisional: Label("Accordées", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .notDetermined: Text("Demandées au lancement").foregroundStyle(.secondary)
                    default:
                        Button("Ouvrir les réglages") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(Bundle.main.bundleIdentifier ?? "")")!)
                        }
                    }
                }
                Text("Servent au rappel de la revue du soir.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                LabeledContent("Accessibilité") {
                    if accessibilityGranted {
                        Label("Accordée", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Ouvrir les réglages") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }
                    }
                }
                Text("Sert à lire le titre de la fenêtre active (IntelliJ, autres apps).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(automation, id: \.name) { app in
                    LabeledContent("Automatisation : \(app.name)") {
                        switch app.status {
                        case .granted: Label("Accordée", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        case .denied:
                            Button("Ouvrir les réglages") {
                                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                            }
                        case .notAsked: Text("Demandée à la première capture").foregroundStyle(.secondary)
                        case .notRunning: Text("Ouvrir l'app pour vérifier").foregroundStyle(.secondary)
                        }
                    }
                }
                Text("Sert à lire l'onglet ou l'élément sélectionné au moment de la capture.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .onAppear(perform: refreshPermissions)
        // Coming back from System Settings: show what was just granted.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refreshPermissions() }
    }

    private func refreshPermissions() {
        Task { notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus }
        accessibilityGranted = Accessibility.isTrusted
        automation = Automation.scriptedApps.compactMap { name, bundleID in
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) == nil ? nil : (name, Automation.status(of: bundleID))
        }
    }

    private var reviewTime: Binding<Date> {
        Binding {
            Calendar.current.date(from: DateComponents(hour: reviewHour, minute: reviewMinute)) ?? Date()
        } set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            reviewHour = components.hour ?? 18
            reviewMinute = components.minute ?? 0
            ReviewReminder.schedule(hour: reviewHour, minute: reviewMinute)
        }
    }
}

/// Automation (Apple Events) permission for the apps the capture scripts, read without prompting.
enum Automation {
    enum Status { case granted, denied, notAsked, notRunning }

    static let scriptedApps = [("Safari", "com.apple.Safari"), ("Chrome", "com.google.Chrome"), ("Finder", "com.apple.finder")]

    static func status(of bundleID: String) -> Status {
        let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        switch AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, false) {
        case noErr: return .granted
        case OSStatus(errAEEventWouldRequireUserConsent): return .notAsked
        case OSStatus(procNotFound): return .notRunning
        default: return .denied
        }
    }
}
