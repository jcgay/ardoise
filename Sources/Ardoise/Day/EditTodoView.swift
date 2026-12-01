import ArdoiseCore
import SwiftUI

struct EditTodoView: View {
    let todo: Todo
    let store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var context: TaskContext?
    @State private var link = ""

    init(todo: Todo, store: Store) {
        self.todo = todo
        self.store = store
        _title = State(initialValue: todo.title)
        _context = State(initialValue: todo.context)
    }

    var body: some View {
        Form {
            TextField("Tâche", text: $title)
            LabeledContent("Contexte") {
                if let context {
                    ContextChip(context: context, onRemove: { self.context = nil })
                } else {
                    Text("Aucun").foregroundStyle(.secondary)
                }
            }
            TextField("Remplacer par un lien", text: $link)
                .onSubmit { context = ContextParsing.pasted(link) ?? context }
        }
        .padding()
        .frame(width: 420)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") {
                    store.update(todo.id, title: title, context: ContextParsing.pasted(link) ?? context)
                    dismiss()
                }
            }
        }
    }
}
