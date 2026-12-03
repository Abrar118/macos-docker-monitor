import Foundation
import AppKit
import SwiftUI
import DockerCore

enum DockerTab: String, CaseIterable {
    case containers
    case images
    case volumes
}

@MainActor
final class DockerViewModel: ObservableObject {
    @AppStorage("pollInterval") var pollIntervalSeconds: Int = 8
    @AppStorage("showTotalCount") var showTotalCount: Bool = true
    @AppStorage("terminalPreference") var terminalPreferenceRaw: String = TerminalPreference.auto.rawValue
    @AppStorage("customTerminalPath") var customTerminalPath: String = ""
    @AppStorage("lazydockerBinaryPath") var lazydockerBinaryPath: String = ""

    @AppStorage("showDynamicIsland") var showDynamicIsland: Bool = true
    @AppStorage("notchPlacement") var notchPlacementRaw: String = NotchPlacement.auto.rawValue
    @AppStorage("expandIslandOnHover") var expandIslandOnHover: Bool = false
    @AppStorage("menuBarIconOnly") var menuBarIconOnly: Bool = true
    @AppStorage("showMenuBarWhenNotchActive") var showMenuBarWhenNotchActive: Bool = false

    @Published var activeTab: DockerTab = .containers
    @Published var loading: Bool = true
    @Published var containers: [DockerContainer] = []
    @Published var runningCount: Int = 0
    @Published var totalCount: Int = 0
    @Published var images: [DockerImage] = []
    @Published var volumes: [DockerVolume] = []
    @Published var diskSummary: DiskSummary?
    @Published var runtimeLabel: String?
    @Published var error: String?
    @Published var isDaemonStopped: Bool = false
    @Published var isStartingRuntime: Bool = false
    @Published var busyIds: Set<String> = []
    @Published var isRefreshingOpen: Bool = false
    @Published var isPopoverOpen: Bool = false
    @Published var isIslandExpanded: Bool = false

    let installedRuntimeApp: DockerRuntimeApp? = DockerClient.detectInstalledRuntimeApp()
    var openSettingsAction: (() -> Void)?

    private let client = DockerClient()
    private var bgTimer: Timer?
    private var openTimer: Timer?
    private var pollInFlight: Bool = false

    var terminalPreference: TerminalPreference {
        get { TerminalPreference(rawValue: terminalPreferenceRaw) ?? .auto }
        set { terminalPreferenceRaw = newValue.rawValue }
    }

    var notchPlacement: NotchPlacement {
        get { NotchPlacement(rawValue: notchPlacementRaw) ?? .auto }
        set { notchPlacementRaw = newValue.rawValue }
    }

    var isDetailVisible: Bool {
        isPopoverOpen || isIslandExpanded
    }

    init() {
        startBgTimer()
        Task {
            runtimeLabel = await client.detectRuntimeLabel()
            await pollContainers(includeStats: false)
        }
    }

    func onPopoverOpenChanged(_ open: Bool) {
        isPopoverOpen = open
        handleDetailVisibilityChanged(opened: open)
    }

    func onIslandExpandedChanged(_ open: Bool) {
        isIslandExpanded = open
        handleDetailVisibilityChanged(opened: open)
    }

    private func handleDetailVisibilityChanged(opened: Bool) {
        if isDetailVisible {
            startOpenTimer()
            if opened {
                Task {
                    await refreshOpenDetails()
                }
            }
        } else {
            stopOpenTimer()
        }
    }

    func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        if let openSettingsAction {
            openSettingsAction()
        } else {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        }
    }

    func restartBgTimer() {
        startBgTimer()
    }

    private func startBgTimer() {
        bgTimer?.invalidate()
        let secs = max(3, pollIntervalSeconds)
        bgTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(secs), repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.isDetailVisible else { return }
                await self.pollContainers(includeStats: false)
            }
        }
    }

    private func startOpenTimer() {
        stopOpenTimer()
        openTimer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isDetailVisible else { return }
                await self.pollContainers(includeStats: true)
            }
        }
    }

    private func stopOpenTimer() {
        openTimer?.invalidate()
        openTimer = nil
    }

    func pollContainers(includeStats: Bool) async {
        guard !pollInFlight else { return }
        pollInFlight = true
        defer { pollInFlight = false }

        do {
            let snapshot = try await client.fetchContainersAndStats(includeStats: includeStats)
            containers = snapshot.containers
            runningCount = snapshot.runningCount
            totalCount = snapshot.totalCount
            isDaemonStopped = false
            isStartingRuntime = false
            error = nil
            if runtimeLabel == nil {
                runtimeLabel = await client.detectRuntimeLabel()
            }
        } catch let daemonErr as DockerClientError {
            isDaemonStopped = true
            containers = []
            runningCount = 0
            totalCount = 0
            error = daemonErr.localizedDescription
        } catch {
            isDaemonStopped = false
            self.error = error.localizedDescription
        }
        loading = false
    }

    func refreshOpenDetails() async {
        guard !isRefreshingOpen else { return }
        isRefreshingOpen = true
        defer { isRefreshingOpen = false }

        async let cTask: ContainersSnapshot = client.fetchContainersAndStats(includeStats: true)
        async let iTask: [DockerImage] = client.fetchImages()
        async let vTask: [DockerVolume] = client.fetchVolumes()
        async let dTask: DiskSummary = client.fetchDiskSummary()
        async let rTask: String? = client.detectRuntimeLabel()

        do {
            let snap = try await cTask
            containers = snap.containers
            runningCount = snap.runningCount
            totalCount = snap.totalCount
            isDaemonStopped = false
            isStartingRuntime = false
            error = nil
        } catch let daemonErr as DockerClientError {
            isDaemonStopped = true
            containers = []
            runningCount = 0
            totalCount = 0
            images = []
            volumes = []
            diskSummary = nil
            error = daemonErr.localizedDescription
        } catch {
            isDaemonStopped = false
            self.error = error.localizedDescription
        }
        loading = false

        if !isDaemonStopped {
            if let imgs = try? await iTask { images = imgs }
            if let vols = try? await vTask { volumes = vols }
            if let df = try? await dTask { diskSummary = df }
        }
        runtimeLabel = await rTask
    }

    func startDockerRuntime() {
        guard let runtime = installedRuntimeApp else { return }
        isStartingRuntime = true
        let url = URL(fileURLWithPath: runtime.appPath)
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.openApplication(at: url, configuration: config) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                await self?.refreshOpenDetails()
                if self?.isDaemonStopped == true {
                    try? await Task.sleep(nanoseconds: 2_500_000_000)
                    await self?.refreshOpenDetails()
                }
                self?.isStartingRuntime = false
            }
        }
    }

    func runAction(_ action: ContainerAction, on container: DockerContainer) async {
        guard !busyIds.contains(container.id) else { return }
        busyIds.insert(container.id)
        defer { busyIds.remove(container.id) }

        do {
            try await client.containerAction(action, containerId: container.id)
            error = nil
        } catch {
            self.error = "\(action.rawValue) \(container.name): \(error.localizedDescription)"
        }
        await refreshOpenDetails()
    }

    func openLazydocker() {
        do {
            try TerminalLauncher.openLazydocker(
                customLazydockerPath: lazydockerBinaryPath,
                terminalPreference: terminalPreference,
                customTerminalPath: customTerminalPath
            )
        } catch {
            self.error = error.localizedDescription
        }
    }

    func openLogs(for container: DockerContainer) {
        do {
            try TerminalLauncher.openContainerLogs(
                containerId: container.id,
                terminalPreference: terminalPreference,
                customTerminalPath: customTerminalPath
            )
        } catch {
            self.error = error.localizedDescription
        }
    }
}
