import ArdoiseCore
import SwiftUI

struct EditTodoView: View {
    let todo: Todo
    /// Saves the new context; the day view puts it behind its window's undo.
    let onSave: (TaskContext?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var context: TaskContext?
    @State private var link = ""
    /// Checked on Return, not while typing: a half-pasted link is not an error yet.
    @State private var linkRejected = false

    init(todo: Todo, onSave: @escaping (TaskContext?) -> Void) {
        self.todo = todo
        self.onSave = onSave
        _context = State(initialValue: todo.context)
    }

    var body: some View {
        Form {
            // Renaming happens in the list itself: here the title only says which task this is.
            LabeledContent("Tâche", value: todo.title)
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
                    onSave(ContextParsing.pasted(link) ?? context)
                    dismiss()
                }
            }
        }
    }
}
