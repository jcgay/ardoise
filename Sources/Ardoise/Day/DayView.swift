import ArdoiseCore
import KeyboardShortcuts
import SwiftUI

struct DayView: View {
    let store: Store
    @Environment(\.openWindow) private var openWindow
    @Environment(\.undoManager) private var undoManager
    @State private var selection: Todo.ID?
    @State private var editing: Todo?
    @State private var showError = false
    /// Last day the review was opened automatically, so it is offered once, not on every window open.
    @AppStorage("reviewOfferedDay") private var reviewOfferedDay = ""

    var body: some View {
        VStack(spacing: 0) {
            header
            if !store.toTriage().isEmpty { triageBanner }
            Divider()
            list
        }
        .toolbar { toolbar }
        .frame(minWidth: 420, minHeight: 300)
        .focusedSceneValue(\.taskActions, selectedActions)
        .sheet(item: $editing) { EditTodoView(todo: $0, store: store) }
        .onAppear {
            store.refreshToday()
            showError = store.loadError != nil
            if !store.toTriage().isEmpty, reviewOfferedDay != store.today.iso {
                reviewOfferedDay = store.today.iso
                openWindow(id: "review")
            }
        }
        .onChange(of: store.saveError) { _, error in showError = error != nil }
        .alert("Ardoise", isPresented: $showError) {
            Button("OK") {}
        } message: {
            Text(store.saveError ?? store.loadError ?? "")
        }
    }

    /// Leftovers from past days wait for the morning review: say so with the one action that clears them.
    private var triageBanner: some View {
        HStack {
            Label("\(store.toTriage().count) tâche\(store.toTriage().count > 1 ? "s" : "") des jours passés à trier", systemImage: "tray.full")
            Spacer()
            Button("Trier") { openWindow(id: "review") }
                .buttonStyle(.borderedProminent)
        }
        .padding(10)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal)
        .padding(.bottom, 10)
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
            // Only worth a click when today still has open tasks.
            if !store.reviewList(store.reviewMode()).isEmpty {
                Button("Faire la revue", systemImage: "checklist") { openWindow(id: "review") }
                    .help("Faire la revue (⌘R)")
            }
        }
    }

    private var header: some View {
        Text(store.today.date().formatted(.dateTime.weekday(.wide).day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))))
            .font(.title2.bold())
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
    }

    private var list: some View {
        List(selection: $selection) {
            ForEach(store.dayList()) { todo in
                TodoRow(todo: todo, store: store).tag(todo.id)
            }
            .onMove { store.move(fromOffsets: $0, toOffset: $1) }
        }
        // Double-click (or Return) on a row edits it.
        .contextMenu(forSelectionType: Todo.ID.self) { ids in
            if let id = ids.first, let actions = actions(for: id) {
                Button(actions.todo.status == .done ? "Marquer comme à faire" : "Marquer comme faite", action: actions.toggleDone)
                if let openContext = actions.openContext { Button("Ouvrir le contexte", action: openContext) }
                Divider()
                Button("Modifier…", action: actions.edit)
                Button("Plus tard", action: actions.later)
                Divider()
                Button("Supprimer", role: .destructive) { change(id, "Supprimer") { store.delete(id) } }
            }
        } primaryAction: { ids in
            editing = store.todos.first { $0.id == ids.first }
        }
        // Space ticks the selected task, like a checkbox that has focus.
        .onKeyPress(.space) {
            guard let selection else { return .ignored }
            store.toggleDone(selection)
            return .handled
        }
        .onDeleteCommand { selection.map { id in change(id, "Supprimer") { store.delete(id) } } }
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

    private var selectedActions: TaskActions? {
        selection.flatMap(actions(for:))
    }

    private func actions(for id: Todo.ID) -> TaskActions? {
        guard let todo = store.dayList().first(where: { $0.id == id }) else { return nil }
        return TaskActions(
            todo: todo,
            toggleDone: { store.toggleDone(id) },
            openContext: todo.context.map { context in { ContextOpener.open(context) } },
            moveUp: { store.moveUp(id) },
            moveDown: { store.moveDown(id) },
            edit: { editing = todo },
            later: { change(id, "Plus tard") { store.triage(id, .later) } })
    }
}
