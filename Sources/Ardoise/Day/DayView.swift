import ArdoiseCore
import KeyboardShortcuts
import SwiftUI

struct DayView: View {
    let store: Store
    @Environment(\.openWindow) private var openWindow
    @Environment(\.undoManager) private var undoManager
    @State private var selection: Todo.ID?
    @State private var editing: Todo?
    @State private var renaming: Todo.ID?
    @State private var showError = false
    /// Last day the review was opened automatically, so it is offered once, not on every window open.
    @AppStorage("reviewOfferedDay") private var reviewOfferedDay = ""

    var body: some View {
        VStack(spacing: 0) {
            if !store.toTriage().isEmpty {
                triageBanner
                Divider()
            }
            list
        }
        .navigationTitle(store.today.date().formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))))
        .navigationSubtitle(progress)
        .toolbar { toolbar }
        .frame(minWidth: 420, minHeight: 300)
        // Not behind the edit sheet or while renaming: ⌘Return there must not tick the task.
        .focusedSceneValue(\.taskActions, editing == nil && renaming == nil ? selectedActions : nil)
        .sheet(item: $editing) { todo in
            EditTodoView(todo: todo) { context in
                change(todo.id, "Modifier le contexte") { store.update(todo.id, title: todo.title, context: context) }
            }
        }
        .onAppear {
            store.refreshToday()
            showError = store.loadError != nil
            if !store.toTriage().isEmpty, reviewOfferedDay != store.today.iso {
                reviewOfferedDay = store.today.iso
                openWindow(id: "review")
            }
        }
        .onChange(of: store.saveError) { _, error in showError = error != nil }
        .alert(store.saveError != nil ? "Tâches non enregistrées" : "Fichier de tâches illisible", isPresented: $showError) {
            Button("Afficher dans le Finder") { NSWorkspace.shared.open(Store.defaultFileURL.deletingLastPathComponent()) }
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.saveError ?? store.loadError ?? "")
        }
    }

    /// Leftovers from past days wait for the morning review: say so with the one action that clears them.
    private var triageBanner: some View {
        HStack {
            Label("\(store.toTriage().count) tâche\(store.toTriage().count > 1 ? "s" : "") des jours passés à trier", systemImage: "tray.full")
            Spacer()
            Button("Faire la revue") { openWindow(id: "review") }
                .buttonStyle(.borderedProminent)
        }
        .padding(10)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
        .padding(10)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Button("Capturer", systemImage: "square.and.pencil") { AppState.capture.show() }
                .help("Noter une tâche (⌘N)")
            Button("Plus tard", systemImage: "tray") { openWindow(id: "later") }
                .help("Plus tard (⌘L)")
                .badge(store.laterList().count)
            Button("Historique", systemImage: "clock") { openWindow(id: "history") }
                .help("Historique (⌘Y)")
            // Greyed out when there is nothing to sort, not removed, so the toolbar keeps its shape.
            Button("Faire la revue", systemImage: "checklist") { openWindow(id: "review") }
                .help("Faire la revue (⌘R)")
                .disabled(!store.hasReview)
        }
    }

    /// "3 sur 7 faites": how far the day has gone.
    private var progress: String {
        let tasks = store.dayList()
        let done = tasks.filter { $0.status == .done }.count
        switch done {
        case _ where tasks.isEmpty: return ""
        case 0: return "\(tasks.count) à faire"
        case tasks.count: return "Tout est fait"
        default: return "\(done) sur \(tasks.count) faite\(done > 1 ? "s" : "")"
        }
    }

    private var list: some View {
        List(selection: $selection) {
            ForEach(store.dayList()) { todo in
                TodoRow(todo: todo, onToggle: { toggleDone(todo.id) }, renaming: renaming == todo.id) { rename(todo.id, to: $0) }
                    .tag(todo.id)
            }
            .onMove { source, destination in
                // One row at a time: the list selects a single task, and undo puts that one back.
                let tasks = store.dayList()
                guard let index = source.first, tasks.indices.contains(index) else { return }
                change(tasks[index].id, "Déplacer") { store.move(fromOffsets: source, toOffset: destination) }
            }
        }
        // Double-click (or Return) on a row renames it in place.
        .contextMenu(forSelectionType: Todo.ID.self) { ids in
            if let id = ids.first, let actions = actions(for: id) {
                Button(actions.todo.status == .done ? "Marquer comme à faire" : "Marquer comme faite") { actions.toggleDone?() }
                if let openContext = actions.openContext { Button("Ouvrir le contexte", action: openContext) }
                Divider()
                Button("Renommer") { actions.rename?() }
                Button("Modifier le contexte…") { actions.edit?() }
                Button("Plus tard") { actions.later?() }
                Divider()
                Button("Abandonner") { actions.drop?() }
                Button("Supprimer", role: .destructive) { actions.delete?() }
            }
        } primaryAction: { ids in
            renaming = ids.first
        }
        // Space ticks the selected task, like a checkbox that has focus.
        .onKeyPress(.space) {
            guard let selection, renaming == nil else { return .ignored }
            toggleDone(selection)
            return .handled
        }
        // ⌫ drops, as in Plus tard: the task stays in history. Supprimer (⌘⌫) is for a mistaken capture.
        .onDeleteCommand { selection.flatMap(actions(for:))?.drop?() }
        .overlay {
            if store.dayList().isEmpty {
                ContentUnavailableView("Ardoise vide", systemImage: "square.and.pencil", description: Text(captureHint))
            }
        }
    }

    private var captureHint: String {
        guard let shortcut = KeyboardShortcuts.Name.capture.shortcut else { return "« Capturer » dans la barre des menus pour noter une tâche." }
        return "\(shortcut) pour noter une tâche, depuis n'importe quelle app."
    }

    private func change(_ id: Todo.ID, _ actionName: String, _ change: () -> Void) {
        store.undoably(id, actionName, undoManager: undoManager, change)
    }

    private func rename(_ id: Todo.ID, to title: String?) {
        // Return then the field's loss of focus both report: only the first one counts.
        guard renaming == id else { return }
        renaming = nil
        guard let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let todo = store.dayList().first(where: { $0.id == id }), title != todo.title else { return }
        change(id, "Renommer") { store.update(id, title: title, context: todo.context) }
    }

    /// Every way of ticking (checkbox, Space, ⌘Return) goes through undo, so ⌘Z never skips it to undo an older change.
    private func toggleDone(_ id: Todo.ID) {
        let done = store.dayList().first { $0.id == id }?.status == .done
        change(id, done ? "Marquer comme à faire" : "Marquer comme faite") { store.toggleDone(id) }
    }

    private var selectedActions: TaskActions? {
        selection.flatMap(actions(for:))
    }

    private func actions(for id: Todo.ID) -> TaskActions? {
        guard let todo = store.dayList().first(where: { $0.id == id }) else { return nil }
        return TaskActions(
            todo: todo,
            toggleDone: { toggleDone(id) },
            openContext: todo.context.map { context in { ContextOpener.open(context) } },
            moveUp: { change(id, "Monter") { store.moveUp(id) } },
            moveDown: { change(id, "Descendre") { store.moveDown(id) } },
            rename: { renaming = id },
            edit: { editing = todo },
            later: { change(id, "Plus tard") { store.triage(id, .later) } },
            drop: { change(id, "Abandonner") { store.triage(id, .drop) } },
            delete: { change(id, "Supprimer") { store.delete(id) } })
    }
}
