import SwiftUI
import AppKit
import DockerCore

struct NotchIslandShape: Shape {
    var tl: CGFloat
    var tr: CGFloat
    var bl: CGFloat
    var br: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(AnimatablePair(tl, tr), AnimatablePair(bl, br)) }
        set {
            tl = newValue.first.first
            tr = newValue.first.second
            bl = newValue.second.first
            br = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let maxR = min(w / 2, h / 2)
        let ctl = min(tl, maxR)
        let ctr = min(tr, maxR)
        let cbl = min(bl, maxR)
        let cbr = min(br, maxR)

        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        if ctl > 0 {
            path.addQuadCurve(to: CGPoint(x: ctl, y: ctl), control: CGPoint(x: ctl, y: 0))
        }
        path.addLine(to: CGPoint(x: ctl, y: h - cbl))
        if cbl > 0 {
            path.addQuadCurve(to: CGPoint(x: ctl + cbl, y: h), control: CGPoint(x: ctl, y: h))
        }
        path.addLine(to: CGPoint(x: w - ctr - cbr, y: h))
        if cbr > 0 {
            path.addQuadCurve(to: CGPoint(x: w - ctr, y: h - cbr), control: CGPoint(x: w - ctr, y: h))
        }
        path.addLine(to: CGPoint(x: w - ctr, y: ctr))
        if ctr > 0 {
            path.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - ctr, y: 0))
        }
        path.closeSubpath()
        return path
    }
}

struct LeftWingWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct RightWingWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct ExpandedContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct NotchIslandView: View {
    @ObservedObject var vm: DockerViewModel
    @ObservedObject var controller: NotchIslandController

    static let concaveShoulder: CGFloat = 8
    static let seamOverlap: CGFloat = 14
    static let expandedContentWidth: CGFloat = 464
    static let shadowMargin: CGFloat = 16

    private var whaleTint: NSColor {
        if vm.isDaemonStopped {
            return NSColor.white.withAlphaComponent(0.55)
        }
        if vm.error != nil && vm.totalCount == 0 {
            return NSColor(red: 0.973, green: 0.443, blue: 0.443, alpha: 1.0)
        }
        if vm.runningCount > 0 {
            return NSColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 1.0)
        }
        return NSColor.white.withAlphaComponent(0.72)
    }

    private var countLabel: String {
        if vm.isDaemonStopped { return "Off" }
        if vm.error != nil && vm.totalCount == 0 { return "!" }
        if vm.loading { return "…" }
        return vm.showTotalCount ? "\(vm.runningCount)/\(vm.totalCount)" : "\(vm.runningCount)"
    }

    private var statusDotColor: Color {
        if vm.isDaemonStopped { return DockerTheme.mutedSlate }
        if vm.error != nil && vm.totalCount == 0 { return DockerTheme.errorRed }
        return vm.runningCount > 0 ? DockerTheme.runningGreen : DockerTheme.mutedSlate
    }

    var body: some View {
        ZStack(alignment: .top) {
            if controller.isExpanded {
                expandedView
                    .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .top)))
            } else {
                collapsedView
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var collapsedView: some View {
        let placement = controller.effectivePlacement
        let hovered = controller.isHovered
        let h = max(28, controller.notchHeight) + (hovered ? 4 : 0)
        let outerPad = Self.concaveShoulder + (hovered ? 5 : 0)
        let bottomRadius: CGFloat = hovered ? 14 : 11

        let fillGradient = LinearGradient(
            stops: [
                .init(color: .black, location: 0.0),
                .init(color: .black, location: 0.45),
                .init(color: hovered ? Color(red: 0.075, green: 0.105, blue: 0.145) : .black, location: 1.0),
            ],
            startPoint: .top,
            endPoint: .bottom
        )

        let hoverStroke = LinearGradient(
            colors: [
                DockerTheme.activeBlue.opacity(0.88),
                DockerTheme.runningGreen.opacity(0.88),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )

        Group {
            switch placement {
            case .left:
                let shape = NotchIslandShape(tl: Self.concaveShoulder, tr: 0, bl: bottomRadius, br: 0)
                HStack(spacing: 0) {
                    Spacer().frame(width: outerPad)
                    pairedWingContent
                        .scaleEffect(hovered ? 1.05 : 1.0)
                        .background(widthReader(key: LeftWingWidthKey.self))
                    Spacer().frame(width: Self.seamOverlap)
                }
                .frame(height: h)
                .background(shape.fill(fillGradient))
                .overlay(
                    shape.stroke(
                        hovered ? AnyShapeStyle(hoverStroke) : AnyShapeStyle(Color.white.opacity(0.08)),
                        lineWidth: hovered ? 1.25 : 0.75
                    )
                )
                .shadow(color: hovered ? DockerTheme.activeBlue.opacity(0.30) : .clear, radius: 6, x: 0, y: 2)

            case .right:
                let shape = NotchIslandShape(tl: 0, tr: Self.concaveShoulder, bl: 0, br: bottomRadius)
                HStack(spacing: 0) {
                    Spacer().frame(width: Self.seamOverlap)
                    pairedWingContent
                        .scaleEffect(hovered ? 1.05 : 1.0)
                        .background(widthReader(key: RightWingWidthKey.self))
                    Spacer().frame(width: outerPad)
                }
                .frame(height: h)
                .background(shape.fill(fillGradient))
                .overlay(
                    shape.stroke(
                        hovered ? AnyShapeStyle(hoverStroke) : AnyShapeStyle(Color.white.opacity(0.08)),
                        lineWidth: hovered ? 1.25 : 0.75
                    )
                )
                .shadow(color: hovered ? DockerTheme.activeBlue.opacity(0.30) : .clear, radius: 6, x: 0, y: 2)

            case .wrap, .auto:
                let shape = NotchIslandShape(tl: Self.concaveShoulder, tr: Self.concaveShoulder, bl: bottomRadius, br: bottomRadius)
                HStack(spacing: 0) {
                    Spacer().frame(width: outerPad)
                    wrapLeftWing
                        .frame(minWidth: 44)
                        .scaleEffect(hovered ? 1.05 : 1.0)
                        .background(widthReader(key: LeftWingWidthKey.self))
                    Spacer().frame(width: controller.notchWidth)
                    wrapRightWing
                        .frame(minWidth: 44)
                        .scaleEffect(hovered ? 1.05 : 1.0)
                        .background(widthReader(key: RightWingWidthKey.self))
                    Spacer().frame(width: outerPad)
                }
                .frame(height: h)
                .background(shape.fill(fillGradient))
                .overlay(
                    shape.stroke(
                        hovered ? AnyShapeStyle(hoverStroke) : AnyShapeStyle(Color.white.opacity(0.08)),
                        lineWidth: hovered ? 1.25 : 0.75
                    )
                )
                .shadow(color: hovered ? DockerTheme.activeBlue.opacity(0.30) : .clear, radius: 6, x: 0, y: 2)
            }
        }
        .animation(.spring(response: 0.24, dampingFraction: 0.72), value: hovered)
        .contentShape(Rectangle())
        .onTapGesture {
            controller.toggle()
        }
    }

    private var pairedWingContent: some View {
        HStack(spacing: 5) {
            Image(nsImage: DockerTheme.dockerIconImage(tint: whaleTint, size: 14))
            Text(countLabel)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(vm.isDaemonStopped ? Color.secondary : Color.white.opacity(0.92))
                .monospacedDigit()
            if !vm.isDaemonStopped && vm.runningCount > 0 {
                Circle()
                    .fill(DockerTheme.runningGreen)
                    .frame(width: 5.5, height: 5.5)
            }
        }
        .padding(.horizontal, 8)
    }

    private var wrapLeftWing: some View {
        HStack(spacing: 5) {
            Image(nsImage: DockerTheme.dockerIconImage(tint: whaleTint, size: 14))
            Circle()
                .fill(statusDotColor)
                .frame(width: 6, height: 6)
        }
        .padding(.horizontal, 8)
    }

    private var wrapRightWing: some View {
        HStack(spacing: 4) {
            Text(countLabel)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(vm.isDaemonStopped ? Color.secondary : Color.white.opacity(0.92))
                .monospacedDigit()
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.white.opacity(0.08), in: Capsule())
        }
        .padding(.horizontal, 8)
    }

    private var expandedView: some View {
        let shape = NotchIslandShape(tl: 10, tr: 10, bl: 22, br: 22)
        let notchH = max(28, controller.notchHeight)

        return VStack(spacing: 0) {
            Color.clear
                .frame(height: notchH)

            PopoverView(vm: vm, embeddedInIsland: true) {
                controller.collapse()
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 6)
            .background(
                GeometryReader { geo in
                    Color.clear.preference(key: ExpandedContentHeightKey.self, value: geo.size.height)
                }
            )
        }
        .frame(width: Self.expandedContentWidth)
        .background(
            shape.fill(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.0),
                        .init(color: .black, location: 0.14),
                        .init(color: Color(red: 0.039, green: 0.043, blue: 0.059), location: 0.30),
                        .init(color: Color(red: 0.039, green: 0.043, blue: 0.059), location: 1.0),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        )
        .overlay(
            shape.stroke(Color.white.opacity(0.11), lineWidth: 1)
        )
        .clipShape(shape)
        .shadow(color: .black.opacity(0.55), radius: 14, x: 0, y: 6)
        .padding(.horizontal, Self.shadowMargin)
        .padding(.bottom, Self.shadowMargin)
    }

    private func widthReader<K: PreferenceKey>(key: K.Type) -> some View where K.Value == CGFloat {
        GeometryReader { geo in
            Color.clear.preference(key: key, value: geo.size.width)
        }
    }
}
