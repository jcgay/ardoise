import ArdoiseCore
import SwiftUI

struct TodoRow: View {
    let todo: Todo
    let store: Store

    var body: some View {
        HStack {
            Toggle(todo.title, isOn: Binding(get: { todo.status == .done }, set: { _ in store.toggleDone(todo.id) }))
                .toggleStyle(.checkbox)
                .labelsHidden()
            Text(todo.title)
                .strikethrough(todo.status == .done)
                .foregroundStyle(todo.status == .done ? .secondary : .primary)
            Spacer()
            if let context = todo.context {
                ContextChip(context: context, onTap: { ContextOpener.open(context) })
                    .help("Ouvrir")
            }
        }
    }
}
