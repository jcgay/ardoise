import ArdoiseCore
import SwiftUI

struct DayView: View {
    let store: Store
    @Environment(\.openWindow) private var openWindow
    @State private var selection: Todo.ID?
    @State private var editing: Todo?
    @State private var showError = false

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
        }
        .frame(minWidth: 420, minHeight: 300)
        .background(moveShortcuts)
        .sheet(item: $editing) { EditTodoView(todo: $0, store: store) }
        .onAppear {
            store.refreshToday()
            showError = store.loadError != nil
        }
        .onChange(of: store.saveError) { _, error in showError = error != nil }
        .alert("Ardoise", isPresented: $showError) {
            Button("OK") {}
        } message: {
            Text(store.saveError ?? store.loadError ?? "")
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
        .contextMenu(forSelectionType: Todo.ID.self) { _ in
        } primaryAction: { ids in
            editing = store.todos.first { $0.id == ids.first }
        }
        .overlay {
            if store.dayList().isEmpty {
                ContentUnavailableView("Ardoise vide", systemImage: "square.and.pencil", description: Text("⌃⌥Espace pour noter une tâche."))
            }
        }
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
