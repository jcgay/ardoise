import AppKit

/// Menu bar icon drawn on the pixel grid: SF Symbols' thin strokes fall between pixels on 1x
/// (non-Retina) displays and look washed out. 1 pt strokes sit on half points and fills on whole
/// points, so edges are sharp at both 1x and 2x.
enum MenuBarIcon {
    static let image = draw(attention: false)
    /// With a dot in the top right corner: tasks from past days wait to be sorted.
    static let attention = draw(attention: true)

    private static func draw(attention: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 16), flipped: true) { _ in
            NSColor.black.set()
            // The slate's frame.
            let frame = NSBezierPath(roundedRect: NSRect(x: 0.5, y: 0.5, width: 17, height: 15), xRadius: 3, yRadius: 3)
            frame.lineWidth = 1
            frame.stroke()
            // Three chalk rows: a bullet and a line each, the last line shorter.
            for (row, length) in [(4, 7), (7, 7), (10, 5)] {
                NSRect(x: 4, y: row, width: 2, height: 2).fill()
                NSRect(x: 8, y: row, width: length, height: 2).fill()
            }
            if attention {
                // A gap around the dot keeps it apart from the frame it overlaps.
                NSRect(x: 12, y: 0, width: 6, height: 6).fill(using: .clear)
                NSBezierPath(ovalIn: NSRect(x: 13, y: 0, width: 5, height: 5)).fill()
            }
            return true
        }
        // Template images follow the menu bar's light or dark appearance.
        image.isTemplate = true
        return image
    }
}
