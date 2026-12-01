import ArdoiseCore
import SwiftUI

struct LaterView: View {
    let store: Store
    @Environment(\.undoManager) private var undoManager
    @State private var selection: Todo.ID?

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
            if let id = ids.first, let todo = store.laterList().first(where: { $0.id == id }) {
                Button("Pour aujourd'hui") { pullToToday(id) }
                if let context = todo.context { Button("Ouvrir le contexte") { ContextOpener.open(context) } }
                Divider()
                Button("Abandonner", role: .destructive) { drop(id) }
            }
        }
        .onDeleteCommand { selection.map(drop) }
        .focusedSceneValue(\.taskActions, selectedActions)
        .overlay {
            if store.laterList().isEmpty {
                ContentUnavailableView("Rien pour plus tard", systemImage: "tray", description: Text("Les tâches mises de côté attendent ici, jusqu'au jour où elles reviennent dans la journée."))
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Group {
                    Button("Pour aujourd'hui", systemImage: "sun.max") { selection.map(pullToToday) }
                        .help("Remettre dans la journée (⌘T)")
                    Button("Abandonner", systemImage: "minus.circle") { selection.map(drop) }
                        .help("Abandonner (⌫)")
                }
                .disabled(!selected)
            }
        }
        .frame(minWidth: 420, minHeight: 300)
    }

    private var selected: Bool { selection.map { id in store.laterList().contains { $0.id == id } } ?? false }

    private var selectedActions: TaskActions? {
        guard let id = selection, let todo = store.laterList().first(where: { $0.id == id }) else { return nil }
        return TaskActions(
            todo: todo,
            openContext: todo.context.map { context in { ContextOpener.open(context) } },
            pullToToday: { pullToToday(id) },
            drop: { drop(id) })
    }

    private func pullToToday(_ id: Todo.ID) {
        store.undoably(id, "Pour aujourd'hui", undoManager: undoManager) { store.pullToToday(id) }
    }

    private func drop(_ id: Todo.ID) {
        store.undoably(id, "Abandonner", undoManager: undoManager) { store.triage(id, .drop) }
    }
}
