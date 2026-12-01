import ArdoiseCore
import SwiftUI

/// State of one capture, reset each time the panel opens.
@MainActor
@Observable
final class CaptureModel {
    var title = ""
    var context: TaskContext?
    var detecting = false
    var editingLink = false
    var linkText = ""
    /// Bumped on each opening so the view moves keyboard focus back to the title field.
    var focusRequest = 0

    /// `keepingTitle`: the previous capture was interrupted (e.g. by a permission prompt), not finished.
    func reset(keepingTitle: Bool) {
        focusRequest += 1
        if !keepingTitle { title = "" }
        context = nil
        detecting = true
        editingLink = false
        linkText = ""
    }
}

struct CaptureView: View {
    @Bindable var model: CaptureModel
    let onSubmit: () -> Void
    let onCancel: () -> Void
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Nouvelle tâche…", text: $model.title)
                .textFieldStyle(.plain)
                .font(.title2)
                .focused($titleFocused)
                .onSubmit(onSubmit)
            contextRow
        }
        .padding(14)
        .frame(width: 520, alignment: .leading)
        .onExitCommand(perform: onCancel)
        .onChange(of: model.focusRequest, initial: true) {
            // Deferred: focus set before the panel is key is ignored.
            DispatchQueue.main.async { titleFocused = true }
        }
    }

    @ViewBuilder private var contextRow: some View {
        if model.editingLink {
            TextField("Coller un lien (Slack, Gmail, Jira…)", text: $model.linkText)
                .textFieldStyle(.roundedBorder)
                .font(.caption)
                .onSubmit {
                    model.context = ContextParsing.pasted(model.linkText) ?? model.context
                    model.editingLink = false
                    titleFocused = true
                }
        } else if let context = model.context {
            ContextChip(context: context, onTap: { model.editingLink = true }, onRemove: { model.context = nil })
                .help("Cliquer pour remplacer par un lien")
        } else if model.detecting {
            Text("Détection…").font(.caption).foregroundStyle(.secondary)
        } else {
            Button("Ajouter un lien") { model.editingLink = true }
                .buttonStyle(.link)
                .font(.caption)
        }
    }
}
