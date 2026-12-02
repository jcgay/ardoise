import AppKit
import ArdoiseCore
import SwiftUI

/// Floating panel that takes keyboard focus without activating Ardoise,
/// so the app the user was in stays frontmost and gets focus back on close.
final class CapturePanel: NSPanel {
    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered, defer: true)
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // Translucent like Spotlight: the view draws the material.
        isOpaque = false
        backgroundColor = .clear
    }

    override var canBecomeKey: Bool { true }
}

@MainActor
final class CaptureController: NSObject, NSWindowDelegate {
    private let store: Store
    private let detector: ContextDetector
    private let model = CaptureModel()
    private lazy var panel: CapturePanel = {
        let panel = CapturePanel()
        let hosting = NSHostingView(rootView: CaptureView(model: model, onSubmit: { [weak self] in self?.submit() }, onCancel: { [weak self] in self?.close() }))
        // The hidden title bar would otherwise push the content down, leaving a gap above the field.
        hosting.safeAreaRegions = []
        panel.contentView = hosting
        panel.delegate = self
        return panel
    }()
    private var detection: Task<Void, Never>?
    private var selection: Task<Void, Never>?
    /// The panel lost focus before Enter or Esc.
    private var interrupted = false
    /// Submitted before detection finished: it gets the context when detection lands.
    private var awaitingContext: Todo.ID?

    init(store: Store, detector: ContextDetector) {
        self.store = store
        self.detector = detector
    }

    func show() {
        // Recorded before the panel appears, while the user's app is still frontmost.
        let frontmost = NSWorkspace.shared.frontmostApplication
        model.reset(keepingTitle: interrupted)
        interrupted = false
        // shortcut: a capture reopened before the previous detection lands keeps no context; queue them if it happens.
        awaitingContext = nil
        detection?.cancel()
        selection?.cancel()
        if let pid = frontmost?.processIdentifier, frontmost?.bundleIdentifier != Bundle.main.bundleIdentifier {
            let clipboard = detector.clipboard
            let copied = ContextParsing.copiedSelection(clipboard.string, changedAt: clipboard.lastChange, now: Date())
            selection = Task { [model] in
                // Off the main actor: a hung app or a huge selection must not freeze typing in the panel.
                let title = await Task.detached {
                    ContextParsing.selectionTitle(Accessibility.selectedText(pid: pid)) ?? ContextParsing.selectionTitle(copied)
                }.value
                // A late reply belongs to a capture that is gone.
                guard !Task.isCancelled, let title else { return }
                model.prefill(title)
            }
        }
        detection = Task { [model, detector, store] in
            let context = if let frontmost, frontmost.bundleIdentifier != Bundle.main.bundleIdentifier {
                await detector.detect(frontmost: frontmost)
            } else {
                TaskContext?.none
            }
            guard !Task.isCancelled else { return }
            // The user may already have edited or removed the chip.
            if model.detecting { model.context = context }
            model.detecting = false
            if let id = self.awaitingContext, let context { store.attachDetected(context, to: id) }
            self.awaitingContext = nil
        }

        panel.setContentSize(panel.contentView!.fittingSize)
        position()
        panel.makeKeyAndOrderFront(nil)
    }

    private func position() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let frame = screen?.visibleFrame else { return panel.center() }
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.minY + frame.height * 2 / 3))
    }

    private func submit() {
        // The app may have run past 04:00 without sleeping.
        store.refreshToday()
        let (title, context) = ContextParsing.linkInTitle(model.title, context: model.context)
        let todo = store.add(title: title, context: context)
        // The task is in memory but not on disk: say so here, where the user just typed it.
        if todo != nil, let error = store.saveError {
            model.title = ""
            model.saveError = error
            return panel.setContentSize(panel.contentView!.fittingSize)
        }
        // A quick Return must not cost the context: detection keeps running and fills it in.
        if let todo, context == nil, model.detecting { awaitingContext = todo.id }
        if todo != nil { NotificationCenter.default.post(name: .taskCaptured, object: nil) }
        close()
    }

    private func close() {
        if awaitingContext == nil { detection?.cancel() }
        selection?.cancel()
        panel.orderOut(nil)
    }

    // Clicking elsewhere dismisses the capture, like Spotlight. The typed title is kept for the next
    // opening: the first capture from a browser triggers the Automation prompt, which steals focus.
    func windowDidResignKey(_ notification: Notification) {
        guard panel.isVisible else { return }
        interrupted = true
        close()
    }
}
