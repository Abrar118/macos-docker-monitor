import SwiftUI
import AppKit
import DockerCore

struct MenuBarLabelView: View {
    @ObservedObject var vm: DockerViewModel

    private var iconTint: NSColor {
        if vm.isDaemonStopped {
            return NSColor.white.withAlphaComponent(0.55)
        }
        if vm.error != nil && vm.totalCount == 0 {
            return NSColor(red: 0.973, green: 0.443, blue: 0.443, alpha: 1.0)
        }
        if vm.runningCount > 0 {
            return NSColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 1.0)
        }
        return NSColor.white.withAlphaComponent(0.68)
    }

    var body: some View {
        Group {
            if vm.menuBarIconOnly {
                Image(nsImage: DockerTheme.dockerIconImage(tint: iconTint, size: 16))
                    .help("Docker Monitor")
            } else {
                HStack(spacing: 5) {
                    Image(nsImage: DockerTheme.dockerIconImage(tint: iconTint, size: 15))

                    let text: String = {
                        if vm.isDaemonStopped { return "Off" }
                        if vm.error != nil && vm.totalCount == 0 { return "!" }
                        if vm.loading { return "…" }
                        return vm.showTotalCount ? "\(vm.runningCount)/\(vm.totalCount)" : "\(vm.runningCount)"
                    }()

                    Text(text)
                        .font(.system(size: 11.5, weight: .bold))
                        .monospacedDigit()
                }
            }
        }
    }
}

struct PopoverView: View {
    @ObservedObject var vm: DockerViewModel
    var embeddedInIsland: Bool = false
    var onClose: (() -> Void)? = nil

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 10) {
            headerBar
            diskStrip
            tabsBar
            tabContent
        }
        .padding(14)
        .frame(width: 444)
        .preferredColorScheme(.dark)

        if embeddedInIsland {
            content
        } else {
            content
                .background(.ultraThinMaterial)
                .onAppear { vm.onPopoverOpenChanged(true) }
                .onDisappear { vm.onPopoverOpenChanged(false) }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(headerDotColor)
                        .frame(width: 7, height: 7)
                    Text("Docker")
                        .font(.system(size: 14, weight: .bold))
                    if let rt = vm.runtimeLabel {
                        BadgePill(
                            text: rt,
                            foreground: DockerTheme.badgeBlue,
                            background: DockerTheme.activeBlue.opacity(0.16),
                            border: DockerTheme.activeBlue.opacity(0.30)
                        )
                    }
                }
                Text(vm.isDaemonStopped
                    ? "\(vm.installedRuntimeApp?.name ?? "Docker") stopped"
                    : (vm.error != nil && vm.totalCount == 0
                        ? "Daemon unreachable"
                        : "\(vm.runningCount) running · \(vm.totalCount) total"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Spacer()

            Button {
                vm.openLazydocker()
            } label: {
                Text("LazyDocker")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DockerTheme.badgeBlue)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(DockerTheme.activeBlue.opacity(0.15), in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(DockerTheme.activeBlue.opacity(0.30), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                Task { await vm.refreshOpenDetails() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .background(DockerTheme.chipFill, in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(DockerTheme.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Refresh now")

            if embeddedInIsland {
                Button {
                    onClose?()
                    vm.openSettings()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .background(DockerTheme.chipFill, in: RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(DockerTheme.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Settings")
            } else {
                SettingsLink {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .background(DockerTheme.chipFill, in: RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(DockerTheme.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .simultaneousGesture(TapGesture().onEnded {
                    NSApp.activate(ignoringOtherApps: true)
                })
                .help("Settings")
            }

            if embeddedInIsland, let onClose {
                Button {
                    onClose()
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .background(DockerTheme.chipFill, in: RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(DockerTheme.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Collapse")
            }

            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .background(DockerTheme.chipFill, in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(DockerTheme.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Quit")
        }
    }

    private var headerDotColor: Color {
        if vm.isDaemonStopped { return DockerTheme.mutedSlate }
        if vm.error != nil && vm.totalCount == 0 { return DockerTheme.errorRed }
        return vm.runningCount > 0 ? DockerTheme.runningGreen : DockerTheme.mutedSlate
    }

    private var diskStrip: some View {
        HStack(spacing: 6) {
            DiskChip(label: "Images", value: vm.diskSummary?.images?.size ?? "—")
            DiskChip(label: "Containers", value: vm.diskSummary?.containers?.size ?? "—")
            DiskChip(label: "Volumes", value: vm.diskSummary?.volumes?.size ?? "—")
            DiskChip(label: "Cache", value: vm.diskSummary?.buildCache?.size ?? "—")
        }
    }

    private var tabsBar: some View {
        HStack(spacing: 4) {
            TabButton(
                title: "Containers (\(vm.totalCount))",
                isActive: vm.activeTab == .containers
            ) { vm.activeTab = .containers }

            TabButton(
                title: "Images (\(vm.images.count))",
                isActive: vm.activeTab == .images
            ) { vm.activeTab = .images }

            TabButton(
                title: "Volumes (\(vm.volumes.count))",
                isActive: vm.activeTab == .volumes
            ) { vm.activeTab = .volumes }
        }
        .padding(3)
        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(DockerTheme.cardBorder, lineWidth: 1))
    }

    private var tabContent: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 7) {
                switch vm.activeTab {
                case .containers:
                    containersList
                case .images:
                    imagesList
                case .volumes:
                    volumesList
                }
            }
            .padding(.trailing, 2)
        }
        .frame(maxHeight: 390)
    }

    @ViewBuilder
    private var containersList: some View {
        if vm.isDaemonStopped {
            ItemCard {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(vm.installedRuntimeApp?.name ?? "Docker") is not running")
                            .font(.system(size: 12.5, weight: .bold))
                        Text("Start the runtime daemon to manage containers, images, and volumes.")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let runtime = vm.installedRuntimeApp {
                        Button {
                            vm.startDockerRuntime()
                        } label: {
                            Text(vm.isStartingRuntime ? "Starting…" : "Start \(runtime.name)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(DockerTheme.activeBlue.opacity(0.28), in: RoundedRectangle(cornerRadius: 7))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(DockerTheme.activeBlue.opacity(0.45), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(vm.isStartingRuntime)
                    }
                }
            }
        } else {
            if let err = vm.error {
                Text(err)
                    .font(.system(size: 11))
                    .foregroundStyle(Color(red: 0.988, green: 0.647, blue: 0.647))
                    .padding(9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(DockerTheme.errorRed.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(DockerTheme.errorRed.opacity(0.25), lineWidth: 1))
            }

            if vm.loading && vm.containers.isEmpty {
                EmptyStateLabel(text: "Loading Docker containers…")
            } else if vm.containers.isEmpty {
                EmptyStateLabel(text: "No containers found.")
            } else {
                ForEach(vm.containers) { c in
                    ContainerRowCard(
                        container: c,
                        isBusy: vm.busyIds.contains(c.id),
                        onAction: { action in
                            Task { await vm.runAction(action, on: c) }
                        },
                        onLogs: { vm.openLogs(for: c) }
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var imagesList: some View {
        if vm.images.isEmpty {
            EmptyStateLabel(text: "No Docker images found.")
        } else {
            ForEach(vm.images) { img in
                ItemCard {
                    HStack(spacing: 7) {
                        Text(img.displayName)
                            .font(.system(size: 12.5, weight: .bold))
                            .lineLimit(1)
                        Spacer()
                        BadgePill(
                            text: img.size,
                            foreground: .primary.opacity(0.88),
                            background: Color.white.opacity(0.08),
                            border: Color.white.opacity(0.14)
                        )
                        BadgePill(
                            text: img.isUnused ? "Unused" : "\(img.containersCount) in use",
                            foreground: img.isUnused ? DockerTheme.warnAmber : DockerTheme.runningGreen,
                            background: (img.isUnused ? DockerTheme.warnAmber : DockerTheme.runningGreen).opacity(0.14),
                            border: (img.isUnused ? DockerTheme.warnAmber : DockerTheme.runningGreen).opacity(0.28)
                        )
                    }
                    Text("ID \(String(img.id.prefix(12))) · Built \(img.createdSince)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    @ViewBuilder
    private var volumesList: some View {
        if vm.volumes.isEmpty {
            EmptyStateLabel(text: "No Docker volumes found.")
        } else {
            ForEach(vm.volumes) { vol in
                ItemCard {
                    HStack(spacing: 7) {
                        Text(vol.name)
                            .font(.system(size: 12.5, weight: .bold))
                            .lineLimit(1)
                        Spacer()
                        if let size = vol.size {
                            BadgePill(
                                text: size,
                                foreground: .primary.opacity(0.88),
                                background: Color.white.opacity(0.08),
                                border: Color.white.opacity(0.14)
                            )
                        }
                        BadgePill(
                            text: vol.isUnused ? "Unused" : "\(vol.linksCount) link\(vol.linksCount == 1 ? "" : "s")",
                            foreground: vol.isUnused ? DockerTheme.warnAmber : DockerTheme.runningGreen,
                            background: (vol.isUnused ? DockerTheme.warnAmber : DockerTheme.runningGreen).opacity(0.14),
                            border: (vol.isUnused ? DockerTheme.warnAmber : DockerTheme.runningGreen).opacity(0.28)
                        )
                    }
                    let parts = [
                        "Driver: \(vol.driver)",
                        vol.composeProject.map { "Project: \($0)" },
                    ].compactMap { $0 }
                    Text(parts.joined(separator: " · "))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }
}

private struct ContainerRowCard: View {
    let container: DockerContainer
    let isBusy: Bool
    let onAction: (ContainerAction) -> Void
    let onLogs: () -> Void

    private var dotColor: Color {
        if container.isRunning {
            return container.health == "unhealthy" ? DockerTheme.warnAmber : DockerTheme.runningGreen
        }
        if container.state == "restarting" || container.state == "paused" {
            return DockerTheme.warnAmber
        }
        return DockerTheme.mutedSlate
    }

    var body: some View {
        ItemCard {
            HStack(spacing: 7) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 7, height: 7)
                Text(container.name)
                    .font(.system(size: 12.5, weight: .bold))
                    .lineLimit(1)
                Spacer()
                if let project = container.composeProject {
                    BadgePill(
                        text: project,
                        foreground: DockerTheme.badgeBlue,
                        background: DockerTheme.activeBlue.opacity(0.14),
                        border: DockerTheme.activeBlue.opacity(0.26)
                    )
                }

                HStack(spacing: 5) {
                    if container.isRunning {
                        ActionIconButton(
                            systemName: "stop.fill",
                            hoverColor: DockerTheme.errorRed,
                            disabled: isBusy
                        ) { onAction(.stop) }
                        ActionIconButton(
                            systemName: "arrow.clockwise",
                            hoverColor: DockerTheme.warnAmber,
                            disabled: isBusy
                        ) { onAction(.restart) }
                    } else {
                        ActionIconButton(
                            systemName: "play.fill",
                            hoverColor: DockerTheme.runningGreen,
                            disabled: isBusy
                        ) { onAction(.start) }
                    }

                    ActionIconButton(
                        systemName: "terminal",
                        hoverColor: DockerTheme.activeBlue,
                        disabled: false,
                        action: onLogs
                    )
                }
            }

            let metaParts = [
                container.image,
                isBusy ? "Updating…" : container.status,
                container.ports,
            ].compactMap { $0 }
            Text(metaParts.joined(separator: " · "))
                .font(.system(size: 11, weight: isBusy ? .semibold : .regular))
                .foregroundStyle(isBusy ? DockerTheme.activeBlue : .secondary)
                .monospacedDigit()
                .lineLimit(1)

            if container.isRunning, let stats = container.stats {
                HStack(spacing: 8) {
                    StatChip(text: "CPU \(stats.cpuPerc)")
                    StatChip(text: "MEM \(stats.memUsage)")
                    StatChip(text: "NET \(stats.netIO)")
                }
                .padding(.top, 2)
            }
        }
    }
}

private struct ActionIconButton: View {
    let systemName: String
    let hoverColor: Color
    let disabled: Bool
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(hovering && !disabled ? hoverColor : .primary.opacity(0.86))
                .frame(width: 24, height: 22)
                .background(
                    hovering && !disabled ? hoverColor.opacity(0.16) : DockerTheme.chipFill,
                    in: RoundedRectangle(cornerRadius: 6)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(hovering && !disabled ? hoverColor.opacity(0.35) : DockerTheme.cardBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1.0)
        .onHover { hovering = $0 }
    }
}

private struct DiskChip: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 11, weight: .bold))
                .monospacedDigit()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(DockerTheme.cardBorder, lineWidth: 1))
    }
}

private struct TabButton: View {
    let title: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(isActive ? .primary : .secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    isActive ? DockerTheme.activeBlue.opacity(0.18) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 7)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(isActive ? DockerTheme.activeBlue.opacity(0.32) : Color.clear, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct ItemCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            content
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DockerTheme.cardFill, in: RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(DockerTheme.cardBorder, lineWidth: 1))
    }
}

private struct BadgePill: View {
    let text: String
    let foreground: Color
    let background: Color
    let border: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(background, in: Capsule())
            .overlay(Capsule().stroke(border, lineWidth: 1))
            .lineLimit(1)
    }
}

private struct StatChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(.primary.opacity(0.82))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
            .lineLimit(1)
    }
}

private struct EmptyStateLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}
