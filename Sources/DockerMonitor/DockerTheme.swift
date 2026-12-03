import SwiftUI
import AppKit

enum DockerTheme {
    static let activeBlue = Color(red: 0.220, green: 0.741, blue: 0.973) // #38BDF8
    static let runningGreen = Color(red: 0.204, green: 0.827, blue: 0.600) // #34D399
    static let warnAmber = Color(red: 0.984, green: 0.749, blue: 0.141) // #FBBF24
    static let errorRed = Color(red: 0.973, green: 0.443, blue: 0.443) // #F87171
    static let mutedSlate = Color(red: 0.580, green: 0.639, blue: 0.722) // #94A3B8

    static func activeBlue(for scheme: ColorScheme) -> Color {
        scheme == .dark ? activeBlue : Color(red: 0.008, green: 0.518, blue: 0.780)
    }

    static func badgeBlue(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.576, green: 0.773, blue: 0.992) : Color(red: 0.012, green: 0.412, blue: 0.631)
    }

    static func runningGreen(for scheme: ColorScheme) -> Color {
        scheme == .dark ? runningGreen : Color(red: 0.020, green: 0.588, blue: 0.412)
    }

    static func warnAmber(for scheme: ColorScheme) -> Color {
        scheme == .dark ? warnAmber : Color(red: 0.851, green: 0.467, blue: 0.024)
    }

    static func errorRed(for scheme: ColorScheme) -> Color {
        scheme == .dark ? errorRed : Color(red: 0.863, green: 0.149, blue: 0.149)
    }

    static func mutedSlate(for scheme: ColorScheme) -> Color {
        scheme == .dark ? mutedSlate : Color(red: 0.392, green: 0.455, blue: 0.545)
    }

    static func errorText(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.988, green: 0.647, blue: 0.647) : Color(red: 0.720, green: 0.140, blue: 0.140)
    }

    static func cardFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.065) : Color.white.opacity(0.58)
    }

    static func cardBorder(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.09)
    }

    static func cardHighlight(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.22) : Color.white.opacity(0.88)
    }

    static func chipFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.085) : Color.black.opacity(0.055)
    }

    static func chipHoverFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.10)
    }

    static func tabTrackFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.055) : Color.black.opacity(0.05)
    }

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

struct GlassBlurView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

struct VorssaintButtonStyle: ButtonStyle {
    var hoverScale: CGFloat = 1.022
    var cornerRadius: CGFloat = 7
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.primary.opacity(hovering ? 0.07 : 0.0))
                    .allowsHitTesting(false)
            )
            .scaleEffect(configuration.isPressed ? 0.965 : (hovering ? hoverScale : 1.0))
            .opacity(configuration.isPressed ? 0.84 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.70), value: hovering)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onHover { hovering = $0 }
    }
}
