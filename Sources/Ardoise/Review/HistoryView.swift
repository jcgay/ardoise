import ArdoiseCore
import SwiftUI

struct HistoryView: View {
    let store: Store
    @Environment(\.undoManager) private var undoManager
    @State private var selection: Todo.ID?
    @State private var query = ""

    /// Days whose tasks match the search, in title or context.
    private var days: [(Day, [Todo])] {
        guard !query.isEmpty else { return store.history() }
        return store.history().compactMap { day, todos in
            let found = todos.filter { $0.title.localizedStandardContains(query) || ($0.context?.label.localizedStandardContains(query) ?? false) }
            return found.isEmpty ? nil : (day, found)
        }
    }

    var body: some View {
        List(selection: $selection) {
            ForEach(days, id: \.0) { day, todos in
                Section(day.date().formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR")))) {
                    ForEach(todos) { todo in
                        HStack {
                            Image(systemName: todo.status == .done ? "checkmark" : "xmark")
                                .foregroundStyle(todo.status == .done ? .green : .secondary)
                                .accessibilityLabel(todo.status == .done ? "Faite" : "Abandonnée")
                            Text(todo.title).foregroundStyle(todo.status == .done ? .primary : .secondary)
                            Spacer()
                            if let context = todo.context {
                                ContextChip(context: context, onTap: { ContextOpener.open(context) })
                            }
                        }
                        .tag(todo.id)
                    }
                }
            }
        }
        .contextMenu(forSelectionType: Todo.ID.self) { ids in
            if let id = ids.first { Button("Pour aujourd'hui") { bringBack(id) } }
        }
        .searchable(text: $query, prompt: "Rechercher")
        .focusedSceneValue(\.taskActions, selectedActions)
        .toolbar {
            Button("Pour aujourd'hui", systemImage: "sun.max") { selection.map(bringBack) }
                .help("Remettre dans la journée, à faire (⌘T)")
                .disabled(!selected)
        }
        .overlay {
            if store.history().isEmpty {
                ContentUnavailableView("Rien dans l'historique", systemImage: "clock", description: Text("Les tâches faites ou abandonnées apparaissent ici, jour par jour."))
            } else if days.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .frame(minWidth: 420, minHeight: 300)
    }

    private var selected: Bool { selection.map { id in days.contains { $0.1.contains { $0.id == id } } } ?? false }

    private var selectedActions: TaskActions? {
        guard let id = selection, let todo = days.flatMap(\.1).first(where: { $0.id == id }) else { return nil }
        return TaskActions(
            todo: todo,
            openContext: todo.context.map { context in { ContextOpener.open(context) } },
            pullToToday: { bringBack(id) })
    }

    private func bringBack(_ id: Todo.ID) {
        store.undoably(id, "Pour aujourd'hui", undoManager: undoManager) { store.pullToToday(id) }
    }
}
