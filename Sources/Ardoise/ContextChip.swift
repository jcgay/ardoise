import ArdoiseCore
import SwiftUI

/// Small rounded label showing where a task came from.
struct ContextChip: View {
    let context: TaskContext
    var onTap: (() -> Void)?
    var onRemove: (() -> Void)?

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: context.kind.symbol)
            Text(context.label).lineLimit(1).truncationMode(.middle)
            if let onRemove {
                Button(action: onRemove) { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
                    .help("Retirer le contexte")
            }
        }
        .font(.caption)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(.quaternary, in: Capsule())
        .contentShape(Capsule())
        .onTapGesture { onTap?() }
        // A tap gesture alone is invisible to VoiceOver and Accessibility clients: expose the chip as one button.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onTap?() }
        .accessibilityActions {
            if let onRemove { Button("Retirer le contexte", action: onRemove) }
        }
    }
}

extension TaskContext.Kind {
    var symbol: String {
        switch self {
        case .gmail: "envelope"
        case .slack: "bubble.left.and.bubble.right"
        case .intellij: "chevron.left.forwardslash.chevron.right"
        case .herdr: "terminal"
        case .browser: "globe"
        case .finder: "doc"
        case .app: "app"
        }
    }
}
