import AppKit
import ArdoiseCore

extension Store {
    /// Runs `change` on a task and registers ⌘Z to put the task back as it was.
    func undoably(_ id: Todo.ID, _ actionName: String, undoManager: UndoManager?, then onUndo: @escaping @MainActor () -> Void = {}, _ change: () -> Void) {
        guard let before = todos.first(where: { $0.id == id }) else { return }
        change()
        let after = unordered(todos.first { $0.id == id })
        undoManager?.registerUndo(withTarget: self) { store in
            MainActor.assumeIsolated {
                // Another window or `ardoise done` changed the task since: putting it back would erase that.
                // Its position is left out, since moving or adding other tasks renumbers it.
                guard unordered(store.todos.first(where: { $0.id == id })) == after else { return NSSound.beep() }
                store.restore(before)
                onUndo()
            }
        }
        undoManager?.setActionName(actionName)
    }
}

private func unordered(_ todo: Todo?) -> Todo? {
    var todo = todo
    todo?.position = 0
    return todo
}
