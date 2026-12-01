import ArdoiseCore
import SwiftUI

/// What the "Tâche" menu acts on: the task selected in the day window.
struct TaskActions {
    let todo: Todo
    let toggleDone: () -> Void
    let openContext: (() -> Void)?
    let moveUp: () -> Void
    let moveDown: () -> Void
    let rename: () -> Void
    let edit: () -> Void
    let later: () -> Void
}

extension FocusedValues {
    @Entry var taskActions: TaskActions?
}

/// Menu commands on the selected task, so every action on the day list has a key and a visible name.
struct TaskCommands: Commands {
    @FocusedValue(\.taskActions) private var actions

    var body: some Commands {
        CommandMenu("Tâche") {
            Group {
                Button(actions?.todo.status == .done ? "Marquer comme à faire" : "Marquer comme faite") { actions?.toggleDone() }
                    .keyboardShortcut(.return, modifiers: .command)
                Button("Ouvrir le contexte") { actions?.openContext?() }
                    .keyboardShortcut("o")
                    .disabled(actions?.openContext == nil)
                Divider()
                Button("Monter") { actions?.moveUp() }.keyboardShortcut(.upArrow, modifiers: [.command, .option])
                Button("Descendre") { actions?.moveDown() }.keyboardShortcut(.downArrow, modifiers: [.command, .option])
                Divider()
                Button("Renommer") { actions?.rename() }
                Button("Modifier le contexte…") { actions?.edit() }
                Button("Plus tard") { actions?.later() }
            }
            .disabled(actions == nil)
        }
    }
}
