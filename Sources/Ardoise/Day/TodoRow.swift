import ArdoiseCore
import SwiftUI

struct TodoRow: View {
    let todo: Todo
    var onToggle: () -> Void = {}
    var renaming = false
    /// The new title, or nil when renaming is cancelled.
    var onRename: (String?) -> Void = { _ in }
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack {
            Toggle(todo.title, isOn: Binding(get: { todo.status == .done }, set: { _ in onToggle() }))
                .toggleStyle(.checkbox)
                .labelsHidden()
            if renaming {
                // Like a Finder name: Return or a click elsewhere keeps it, Escape gives it up.
                TextField("Tâche", text: $draft)
                    .focused($focused)
                    .onAppear {
                        draft = todo.title
                        focused = true
                    }
                    .onSubmit { onRename(draft) }
                    .onExitCommand { onRename(nil) }
                    .onChange(of: focused) { _, focused in if !focused { onRename(draft) } }
            } else {
                Text(todo.title)
                    .strikethrough(todo.status == .done)
                    .foregroundStyle(todo.status == .done ? .secondary : .primary)
                    // The checkbox already carries the title as its label: VoiceOver would read it twice.
                    .accessibilityHidden(true)
            }
            Spacer()
            if let context = todo.context {
                ContextChip(context: context, onTap: { ContextOpener.open(context) })
            }
        }
    }
}
