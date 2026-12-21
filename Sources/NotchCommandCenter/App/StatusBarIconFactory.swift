import AppKit

enum StatusBarIconFactory {
    /// The app icon reduced to a menu bar template: a screen outline with the
    /// notch hanging from its top edge like an eave.
    static func appIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: true) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()

            // The tile's outline.
            let tile = NSBezierPath(
                roundedRect: NSRect(x: 2.3, y: 2.3, width: 17.4, height: 13.4),
                xRadius: 4.2,
                yRadius: 4.2
            )
            tile.lineWidth = 1.6
            tile.stroke()

            // The notch, hanging from the top edge like an eave.
            let notch = NSBezierPath(
                roundedRect: NSRect(x: 7, y: 2.3, width: 8, height: 4.8),
                xRadius: 2.2,
                yRadius: 2.2
            )
            notch.fill()
            NSBezierPath(rect: NSRect(x: 7, y: 2.3, width: 8, height: 2.4)).fill()

            return true
        }
        image.isTemplate = true
        return image
    }
}
