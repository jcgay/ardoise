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
    /// The pasted text is not a link: the field stays open to fix it.
    var linkRejected = false
    /// The last task was added but could not be written to disk.
    var saveError: String?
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
        linkRejected = false
        saveError = nil
    }
}

struct CaptureView: View {
    @Bindable var model: CaptureModel
    let onSubmit: () -> Void
    let onCancel: () -> Void
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                TextField("Nouvelle tâche…", text: $model.title)
                    .textFieldStyle(.plain)
                    .font(.title2)
                    .focused($titleFocused)
                    .onSubmit(onSubmit)
                Text("⏎ ajouter · ⎋ annuler").font(.caption).foregroundStyle(.tertiary).fixedSize().accessibilityHidden(true)
            }
            contextRow
            if let error = model.saveError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(width: 520, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        // Escape first leaves the link field, keeping the typed title; a second one cancels.
        .onExitCommand {
            guard model.editingLink else { return onCancel() }
            model.editingLink = false
            model.linkText = ""
            model.linkRejected = false
            titleFocused = true
        }
        .onChange(of: model.focusRequest, initial: true) {
            // Deferred: focus set before the panel is key is ignored.
            DispatchQueue.main.async { titleFocused = true }
        }
    }

    @ViewBuilder private var contextRow: some View {
        if model.editingLink {
            // The error stays on the field's row: the panel's size is set when it opens.
            HStack {
                TextField("Coller un lien (Slack, Gmail, Jira…)", text: $model.linkText)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
                    .onChange(of: model.linkText) { model.linkRejected = false }
                    .onSubmit(submitLink)
                if model.linkRejected {
                    Label("Lien non reconnu", systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
            }
        } else if let context = model.context {
            HStack(spacing: 8) {
                ContextChip(context: context, onRemove: { model.context = nil })
                Button("Remplacer") { model.editingLink = true }
                    .buttonStyle(.link)
                    .font(.caption)
                    .fixedSize()
            }
        } else if model.detecting {
            Text("Détection…").font(.caption).foregroundStyle(.secondary)
        } else {
            Button("Ajouter un lien") { model.editingLink = true }
                .buttonStyle(.link)
                .font(.caption)
        }
    }

    private func submitLink() {
        let text = model.linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            guard let context = ContextParsing.pasted(text) else { return model.linkRejected = true }
            model.context = context
        }
        model.editingLink = false
        titleFocused = true
    }
}
