import ArdoiseCore
import SwiftUI

struct HistoryView: View {
    let store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            List {
                ForEach(store.history(), id: \.0) { day, todos in
                    Section(day.date().formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR")))) {
                        ForEach(todos) { todo in
                            HStack {
                                Image(systemName: todo.status == .done ? "checkmark" : "xmark")
                                    .foregroundStyle(todo.status == .done ? .green : .secondary)
                                    .accessibilityLabel(todo.status == .done ? "Faite" : "Abandonnée")
                                Text(todo.title).foregroundStyle(todo.status == .done ? .primary : .secondary)
                                Spacer()
                                if let context = todo.context {
                                    ContextChip(context: context, onTap: { ContextOpener.open(context) })
                                }
                            }
                        }
                    }
                }
            }
            .overlay {
                if store.history().isEmpty {
                    ContentUnavailableView("Rien dans l'historique", systemImage: "clock", description: Text("Les tâches faites ou abandonnées apparaissent ici, jour par jour."))
                }
            }
        }
        .frame(minWidth: 420, minHeight: 300)
    }
}
