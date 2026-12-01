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
    /// Decisions taken in this review, told back at the end.
    @State private var tally: [Triage: Int] = [:]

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
                    // Empty when the tasks were settled from the day window instead: no blank line then.
                    if !summary.isEmpty { Text(summary).foregroundStyle(.secondary) }
                }
                Button("Fermer") { dismissWindow(id: "review") }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(minWidth: 460, minHeight: 200)
        .onAppear {
            store.refreshToday()
            handled = []
            tally = [:]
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
            tally[triage, default: 0] += 1
            // ⌘Z brings the task back to the front of the review.
            store.undoably(id, label, undoManager: undoManager, then: {
                handled.remove(id)
                tally[triage, default: 1] -= 1
            }) { store.triage(id, triage) }
        } label: {
            // The key is shown, not spoken: VoiceOver users get the label, everyone learns the shortcut.
            HStack(spacing: 6) {
                Text(label)
                Text(String(key).uppercased()).foregroundStyle(.secondary).accessibilityHidden(true)
            }
        }
        .keyboardShortcut(KeyEquivalent(key), modifiers: [])
    }

    /// "3 pour demain · 1 plus tard · 1 abandonnée": where the day's leftovers went.
    private var summary: String {
        func count(_ triage: Triage, _ one: String, _ many: String) -> String? {
            guard let n = tally[triage], n > 0 else { return nil }
            return "\(n) \(n > 1 ? many : one)"
        }
        let next = mode == .leftovers ? "pour aujourd'hui" : "pour demain"
        return [
            count(.done, "faite", "faites"),
            count(.nextDay, next, next),
            count(.later, "plus tard", "plus tard"),
            count(.drop, "abandonnée", "abandonnées"),
        ].compactMap { $0 }.joined(separator: " · ")
    }

    private func nextDayLabel(for todo: Todo) -> String {
        let target = reviewTarget(for: todo, today: store.today)
        if target == store.today { return "Aujourd'hui" }
        if target == store.today.adding(days: 1) { return "Demain" }
        let weekday = target.date().formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "fr_FR")))
        return "Demain (\(weekday))"
    }
}
