import ArdoiseCore
import SwiftUI

/// What the "Tâche" menu acts on: the task selected in the day, Plus tard or history window.
/// An action left nil does not apply to that list, and its menu item is greyed out.
struct TaskActions {
    let todo: Todo
    var toggleDone: (() -> Void)?
    var openContext: (() -> Void)?
    var pullToToday: (() -> Void)?
    var moveUp: (() -> Void)?
    var moveDown: (() -> Void)?
    var rename: (() -> Void)?
    var edit: (() -> Void)?
    var later: (() -> Void)?
    var drop: (() -> Void)?
    var delete: (() -> Void)?
}

extension FocusedValues {
    @Entry var taskActions: TaskActions?
}

/// Menu commands on the selected task, so every action on a task list has a key and a visible name.
struct TaskCommands: Commands {
    @FocusedValue(\.taskActions) private var actions

    var body: some Commands {
        CommandMenu("Tâche") {
            item(actions?.todo.status == .done ? "Marquer comme à faire" : "Marquer comme faite", \.toggleDone)
                .keyboardShortcut(.return, modifiers: .command)
            item("Ouvrir le contexte", \.openContext).keyboardShortcut("o")
            item("Pour aujourd'hui", \.pullToToday).keyboardShortcut("t")
            Divider()
            item("Monter", \.moveUp).keyboardShortcut(.upArrow, modifiers: [.command, .option])
            item("Descendre", \.moveDown).keyboardShortcut(.downArrow, modifiers: [.command, .option])
            Divider()
            item("Renommer", \.rename)
            item("Modifier le contexte…", \.edit)
            item("Plus tard", \.later)
            Divider()
            // ⌫ itself is the list's delete command: as a menu key it would swallow backspace in text fields.
            item("Abandonner", \.drop)
            item("Supprimer", \.delete).keyboardShortcut(.delete, modifiers: .command)
        }
    }

    private func item(_ title: String, _ action: KeyPath<TaskActions, (() -> Void)?>) -> some View {
        let run = actions?[keyPath: action]
        return Button(title) { run?() }.disabled(run == nil)
    }
}
