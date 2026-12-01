import ArdoiseCore
import SwiftUI

struct LaterView: View {
    let store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        VStack(alignment: .leading) {
            Text("Plus tard").font(.title2.bold())
            List(store.laterList()) { todo in
                HStack {
                    Text(todo.title)
                    Spacer()
                    if let context = todo.context {
                        ContextChip(context: context, onTap: { ContextOpener.open(context) })
                    }
                    Button("Pour aujourd'hui") { store.pullToToday(todo.id) }
                    Button("Abandonner", systemImage: "xmark", role: .destructive) {
                        store.undoably(todo.id, "Abandonner", undoManager: undoManager) { store.triage(todo.id, .drop) }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Abandonner")
                }
            }
            .overlay {
                if store.laterList().isEmpty { ContentUnavailableView("Rien pour plus tard", systemImage: "tray") }
            }
            HStack {
                Spacer()
                Button("Fermer") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 520, height: 400)
    }
}
