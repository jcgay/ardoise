import ArdoiseCore
import SwiftUI

struct HistoryView: View {
    let store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading) {
            Text("Historique").font(.title2.bold())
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
            HStack {
                Spacer()
                Button("Fermer") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 520, height: 480)
    }
}
