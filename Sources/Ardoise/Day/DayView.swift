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
    @State private var showLater = false
    @State private var showHistory = false
    /// Last day the review was opened automatically, so it is offered once, not on every window open.
    @AppStorage("reviewOfferedDay") private var reviewOfferedDay = ""

    var body: some View {
        VStack(spacing: 0) {
            header
            if !store.toTriage().isEmpty {
                Button { openWindow(id: "review") } label: {
                    Label("Hier, à trier (\(store.toTriage().count))", systemImage: "tray.full")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.borderless)
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            Divider()
            list
            Divider()
            footer
        }
        .frame(minWidth: 420, minHeight: 300)
        .background(moveShortcuts)
        .sheet(item: $editing) { EditTodoView(todo: $0, store: store) }
        .sheet(isPresented: $showLater) { LaterView(store: store) }
        .sheet(isPresented: $showHistory) { HistoryView(store: store) }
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

    private var footer: some View {
        HStack {
            Button("Plus tard (\(store.laterList().count))") { showLater = true }
            Button("Historique") { showHistory = true }
            Spacer()
            Button("Faire la revue") { openWindow(id: "review") }
        }
        .buttonStyle(.borderless)
        .padding(10)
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
            if let id = ids.first {
                Button("Modifier…") { editing = store.todos.first { $0.id == id } }
                Button("Plus tard") { change(id, "Plus tard") { store.triage(id, .later) } }
                Divider()
                Button("Supprimer", role: .destructive) { change(id, "Supprimer") { store.delete(id) } }
            }
        } primaryAction: { ids in
            editing = store.todos.first { $0.id == ids.first }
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

    /// Hidden buttons carrying the ⌥↑ / ⌥↓ shortcuts that reorder the selected task.
    private var moveShortcuts: some View {
        Group {
            Button("") { selection.map(store.moveUp) }.keyboardShortcut(.upArrow, modifiers: .option)
            Button("") { selection.map(store.moveDown) }.keyboardShortcut(.downArrow, modifiers: .option)
        }
        .opacity(0)
    }
}
