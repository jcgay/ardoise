import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    /// ⌃⌥Space by default: ⌘Space and ⌥Space are often taken by Spotlight, Alfred or Raycast.
    static let capture = Self("capture", initial: .init(.space, modifiers: [.control, .option]))
}
