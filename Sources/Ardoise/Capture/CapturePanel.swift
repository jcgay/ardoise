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
    /// The panel lost focus before Enter or Esc.
    private var interrupted = false

    init(store: Store, detector: ContextDetector) {
        self.store = store
        self.detector = detector
    }

    func show() {
        // Recorded before the panel appears, while the user's app is still frontmost.
        let frontmost = NSWorkspace.shared.frontmostApplication
        model.reset(keepingTitle: interrupted)
        interrupted = false
        detection?.cancel()
        detection = Task { [model, detector] in
            let context = if let frontmost, frontmost.bundleIdentifier != Bundle.main.bundleIdentifier {
                await detector.detect(frontmost: frontmost)
            } else {
                TaskContext?.none
            }
            guard !Task.isCancelled else { return }
            // The user may already have edited or removed the chip.
            if model.detecting { model.context = context }
            model.detecting = false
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
        store.add(title: title, context: context)
        close()
    }

    private func close() {
        detection?.cancel()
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
