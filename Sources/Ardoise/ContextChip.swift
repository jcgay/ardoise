import ArdoiseCore
import SwiftUI

/// Small rounded label showing where a task came from. With `onTap`, it is the way back there:
/// a trailing arrow and a hover state say it opens.
struct ContextChip: View {
    let context: TaskContext
    var onTap: (() -> Void)?
    var onRemove: (() -> Void)?
    @State private var hovering = false

    /// Capped so a long Herdr or page title leaves room for the task's own title.
    /// shortcut: counts characters, not points; measure the text if wide glyphs make chips uneven.
    private var shortLabel: String {
        let label = context.label
        guard label.count > 40 else { return label }
        return "\(label.prefix(20))…\(label.suffix(19))"
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: context.kind.symbol).foregroundStyle(context.kind.tint)
            Text(shortLabel).lineLimit(1).truncationMode(.middle)
            if onTap != nil {
                Image(systemName: "arrow.up.forward").imageScale(.small).foregroundStyle(.secondary)
            }
            if let onRemove {
                Button(action: onRemove) { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
                    .help("Retirer le contexte")
            }
        }
        .font(.caption)
        .fixedSize()
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(hovering ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.quaternary), in: Capsule())
        .contentShape(Capsule())
        .onTapGesture { onTap?() }
        .onHover { hovering = onTap != nil && $0 }
        .help(onTap != nil ? context.openHint : "")
        .pointerStyle(onTap != nil ? .link : nil)
        // A tap gesture alone is invisible to VoiceOver and Accessibility clients: expose the chip as one button.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(onTap != nil ? .isButton : [])
        .accessibilityAction { onTap?() }
        .accessibilityActions {
            if let onRemove { Button("Retirer le contexte", action: onRemove) }
        }
    }
}

extension TaskContext {
    /// Says where a click on the chip leads.
    var openHint: String {
        switch kind {
        case .gmail: "Ouvrir le mail dans Gmail"
        case .slack where url == nil: "Revenir à Slack"
        case .slack: url?.scheme == "slack" ? "Ouvrir la conversation dans Slack" : "Ouvrir le message dans Slack"
        case .intellij: "Ouvrir le fichier dans IntelliJ"
        case .herdr: herdr?.claudeSession != nil ? "Reprendre la session Claude dans Herdr" : "Ouvrir l'espace dans Herdr"
        case .browser: "Ouvrir la page"
        case .finder: "Afficher dans le Finder"
        case .app: "Revenir à l'app"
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

    /// Tints the symbol only, so chips stay quiet while their sources tell apart at a glance.
    var tint: Color {
        switch self {
        case .gmail: .red
        case .slack: .purple
        case .intellij: .blue
        case .herdr: .orange
        case .browser: .teal
        case .finder: .cyan
        case .app: .secondary
        }
    }
}
