import ArdoiseCore
import Foundation

extension Store {
    /// Runs `change` on a task and registers ⌘Z to put the task back as it was.
    func undoably(_ id: Todo.ID, _ actionName: String, undoManager: UndoManager?, then onUndo: @escaping @MainActor () -> Void = {}, _ change: () -> Void) {
        guard let before = todos.first(where: { $0.id == id }) else { return }
        change()
        undoManager?.registerUndo(withTarget: self) { store in
            MainActor.assumeIsolated {
                store.restore(before)
                onUndo()
            }
        }
        undoManager?.setActionName(actionName)
    }
}
