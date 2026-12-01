import KeyboardShortcuts
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @AppStorage("reviewHour") private var reviewHour = 18
    @AppStorage("reviewMinute") private var reviewMinute = 0
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var accessibilityGranted = Accessibility.isTrusted

    var body: some View {
        Form {
            KeyboardShortcuts.Recorder("Capture :", name: .capture)
            DatePicker("Revue du soir :", selection: reviewTime, displayedComponents: .hourAndMinute)
            Toggle("Lancer au démarrage", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, enabled in
                    do {
                        if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    } catch {
                        launchAtLogin = SMAppService.mainApp.status == .enabled
                    }
                }
            Section("Autorisations") {
                LabeledContent("Accessibilité") {
                    if accessibilityGranted {
                        Label("Accordée", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Ouvrir les réglages") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }
                    }
                }
                Text("Sert à lire le titre de la fenêtre active (IntelliJ, autres apps). L'accès aux navigateurs et au Finder est demandé à la première capture depuis chacun.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .onAppear { accessibilityGranted = Accessibility.isTrusted }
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
