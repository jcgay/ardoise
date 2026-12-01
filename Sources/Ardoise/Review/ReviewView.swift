import ArdoiseCore
import SwiftUI

/// Goes through unfinished tasks one at a time: F done, D tomorrow (or today for leftovers), P later, A drop.
struct ReviewView: View {
    let store: Store
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.undoManager) private var undoManager
    /// Tasks already decided in this review: a leftover sent to today would otherwise come back.
    @State private var handled: Set<Todo.ID> = []
    /// Chosen when the review opens and kept until it closes.
    @State private var mode = ReviewMode.today
    /// Tasks to sort when the review opened: none means there was nothing to clean, not a clean slate earned.
    @State private var started = 0

    private var pending: [Todo] {
        store.reviewList(mode).filter { !handled.contains($0.id) }
    }

    var body: some View {
        VStack(spacing: 16) {
            if let todo = pending.first {
                Text("\(mode == .leftovers ? "Jours passés" : "Aujourd'hui") · \(pending.count) à trier").font(.caption).foregroundStyle(.secondary)
                Text(todo.title).font(.title2).multilineTextAlignment(.center)
                if let context = todo.context {
                    ContextChip(context: context, onTap: { ContextOpener.open(context) })
                }
                HStack {
                    decision("Faite", key: "f", .done)
                    decision(nextDayLabel(for: todo), key: "d", .nextDay)
                    decision("Plus tard", key: "p", .later)
                    decision("Abandonner", key: "a", .drop, role: .destructive)
                }
                .id(todo.id)
            } else {
                if started == 0 {
                    Label("Rien à trier", systemImage: "tray").font(.title2)
                } else {
                    Label("Ardoise propre", systemImage: "checkmark.circle").font(.title2)
                }
                Button("Fermer") { dismissWindow(id: "review") }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(minWidth: 460, minHeight: 200)
        .onAppear {
            store.refreshToday()
            handled = []
            // Read from the store, not from the state just set.
            let mode = store.reviewMode()
            self.mode = mode
            started = store.reviewList(mode).count
        }
    }

    private func decision(_ label: String, key: Character, _ triage: Triage, role: ButtonRole? = nil) -> some View {
        Button(role: role) {
            guard let id = pending.first?.id else { return }
            handled.insert(id)
            // ⌘Z brings the task back to the front of the review.
            store.undoably(id, label, undoManager: undoManager, then: { handled.remove(id) }) { store.triage(id, triage) }
        } label: {
            // The key is shown, not spoken: VoiceOver users get the label, everyone learns the shortcut.
            HStack(spacing: 6) {
                Text(label)
                Text(String(key).uppercased()).foregroundStyle(.secondary).accessibilityHidden(true)
            }
        }
        .keyboardShortcut(KeyEquivalent(key), modifiers: [])
    }

    private func nextDayLabel(for todo: Todo) -> String {
        let target = reviewTarget(for: todo, today: store.today)
        if target == store.today { return "Aujourd'hui" }
        if target == store.today.adding(days: 1) { return "Demain" }
        let weekday = target.date().formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "fr_FR")))
        return "Demain (\(weekday))"
    }
}
