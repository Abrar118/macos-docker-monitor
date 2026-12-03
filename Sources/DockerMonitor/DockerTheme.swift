import SwiftUI
import AppKit

enum DockerTheme {
    static let activeBlue = Color(red: 0.220, green: 0.741, blue: 0.973) // #38BDF8
    static let badgeBlue = Color(red: 0.576, green: 0.773, blue: 0.992)
    static let runningGreen = Color(red: 0.204, green: 0.827, blue: 0.600) // #34D399
    static let warnAmber = Color(red: 0.984, green: 0.749, blue: 0.141) // #FBBF24
    static let errorRed = Color(red: 0.973, green: 0.443, blue: 0.443) // #F87171
    static let mutedSlate = Color(red: 0.580, green: 0.639, blue: 0.722) // #94A3B8

    static let cardFill = Color.white.opacity(0.055)
    static let cardBorder = Color.white.opacity(0.10)
    static let chipFill = Color.white.opacity(0.07)

    static func dockerIconImage(tint: NSColor, size: CGFloat = 15) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            tint.setFill()
            let sx = rect.width / 16.0
            let sy = rect.height / 16.0

            let blocks: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
                (3.0, 5.0, 2.2, 2.0),
                (5.8, 5.0, 2.2, 2.0),
                (8.6, 5.0, 2.2, 2.0),
                (5.8, 2.4, 2.2, 2.0),
                (8.6, 2.4, 2.2, 2.0),
            ]
            for (x, y, w, h) in blocks {
                let r = NSRect(x: x * sx, y: y * sy, width: w * sx, height: h * sy)
                NSBezierPath(roundedRect: r, xRadius: 0.4 * sx, yRadius: 0.4 * sy).fill()
            }

            let hull = NSRect(x: 1.2 * sx, y: 8.0 * sy, width: 12.6 * sx, height: 4.8 * sy)
            NSBezierPath(roundedRect: hull, xRadius: 2.2 * sx, yRadius: 2.2 * sy).fill()

            let tail = NSRect(x: 13.0 * sx, y: 6.8 * sy, width: 2.0 * sx, height: 2.8 * sy)
            NSBezierPath(roundedRect: tail, xRadius: 0.9 * sx, yRadius: 0.9 * sy).fill()
            return true
        }
        img.isTemplate = false
        return img
    }
}
