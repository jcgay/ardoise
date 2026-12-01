import ArdoiseCore
import SwiftUI

struct LaterView: View {
    let store: Store
    @Environment(\.undoManager) private var undoManager
    /// Several at once: cleaning out a stale Plus tard should not take one ⌫ per task.
    @State private var selection: Set<Todo.ID> = []

    var body: some View {
        List(selection: $selection) {
            ForEach(store.laterList()) { todo in
                HStack {
                    Text(todo.title)
                    Spacer()
                    // How long it has waited: "Plus tard" must not quietly become a backlog.
                    Text(todo.createdAt.formatted(.relative(presentation: .named).locale(Locale(identifier: "fr_FR"))))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .help("Notée le \(todo.createdAt.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "fr_FR"))))")
                    if let context = todo.context {
                        ContextChip(context: context, onTap: { ContextOpener.open(context) })
                    }
                }
                .tag(todo.id)
            }
        }
        .contextMenu(forSelectionType: Todo.ID.self) { ids in
            if !ids.isEmpty {
                Button("Pour aujourd'hui") { pullToToday(ids) }
                if ids.count == 1, let context = store.laterList().first(where: { ids.contains($0.id) })?.context {
                    Button("Ouvrir le contexte") { ContextOpener.open(context) }
                }
                Divider()
                Button("Abandonner", role: .destructive) { drop(ids) }
            }
        }
        .onDeleteCommand { drop(selection) }
        .focusedSceneValue(\.taskActions, selectedActions)
        .overlay {
            if store.laterList().isEmpty {
                ContentUnavailableView("Rien pour plus tard", systemImage: "tray", description: Text("Les tâches mises de côté attendent ici, jusqu'au jour où elles reviennent dans la journée."))
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Group {
                    Button("Pour aujourd'hui", systemImage: "sun.max") { pullToToday(selection) }
                        .help("Remettre dans la journée (⌘T)")
                    Button("Abandonner", systemImage: "minus.circle") { drop(selection) }
                        .help("Abandonner (⌫)")
                }
                .disabled(!selected)
            }
        }
        .frame(minWidth: 420, minHeight: 300)
    }

    private var selected: Bool { store.laterList().contains { selection.contains($0.id) } }

    private var selectedActions: TaskActions? {
        let todos = store.laterList().filter { selection.contains($0.id) }
        guard let todo = todos.first else { return nil }
        let ids = selection
        return TaskActions(
            todo: todo,
            openContext: todos.count == 1 ? todo.context.map { context in { ContextOpener.open(context) } } : nil,
            pullToToday: { pullToToday(ids) },
            drop: { drop(ids) })
    }

    // Registered in one event, the undo steps of a multiple selection group into a single ⌘Z.
    private func pullToToday(_ ids: Set<Todo.ID>) {
        for todo in store.laterList() where ids.contains(todo.id) {
            store.undoably(todo.id, "Pour aujourd'hui", undoManager: undoManager) { store.pullToToday(todo.id) }
        }
    }

    private func drop(_ ids: Set<Todo.ID>) {
        for todo in store.laterList() where ids.contains(todo.id) {
            store.undoably(todo.id, "Abandonner", undoManager: undoManager) { store.triage(todo.id, .drop) }
        }
    }
}
