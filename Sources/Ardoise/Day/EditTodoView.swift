import ArdoiseCore
import SwiftUI

struct EditTodoView: View {
    let todo: Todo
    let store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var context: TaskContext?
    @State private var link = ""
    /// Checked on Return, not while typing: a half-pasted link is not an error yet.
    @State private var linkRejected = false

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
                .onChange(of: link) { linkRejected = false }
                .onSubmit {
                    guard !link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                    guard let pasted = ContextParsing.pasted(link) else { return linkRejected = true }
                    context = pasted
                    link = ""
                }
            if linkRejected {
                Label("Lien non reconnu", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(width: 420)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") {
                    let (title, context) = ContextParsing.linkInTitle(title, context: ContextParsing.pasted(link) ?? context)
                    store.update(todo.id, title: title, context: context)
                    dismiss()
                }
            }
        }
    }
}
