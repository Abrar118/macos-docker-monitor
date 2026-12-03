import SwiftUI

@main
struct DockerMonitorApp: App {
    @StateObject private var vm: DockerViewModel
    @StateObject private var islandController: NotchIslandController

    init() {
        let viewModel = DockerViewModel()
        _vm = StateObject(wrappedValue: viewModel)
        _islandController = StateObject(wrappedValue: NotchIslandController(vm: viewModel))
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView(vm: vm)
        } label: {
            MenuBarLabelView(vm: vm)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(vm: vm)
        }
    }
}
