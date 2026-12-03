import SwiftUI
import DockerCore

struct SettingsView: View {
    @ObservedObject var vm: DockerViewModel

    var body: some View {
        Form {
            Section("Dynamic Island (Notch)") {
                Toggle("Show Dynamic Island at Camera Notch", isOn: $vm.showDynamicIsland)

                Picker("Notch Placement", selection: $vm.notchPlacementRaw) {
                    ForEach(NotchPlacement.allCases, id: \.rawValue) { placement in
                        Text(placement.displayName).tag(placement.rawValue)
                    }
                }

                Toggle("Expand Island on Hover", isOn: $vm.expandIslandOnHover)
                Toggle("Also Show Icon in Menu Bar", isOn: $vm.showMenuBarWhenNotchActive)
                if vm.showMenuBarWhenNotchActive || !vm.showDynamicIsland {
                    Toggle("Menu Bar Icon Only", isOn: $vm.menuBarIconOnly)
                }
            }

            Section("Menu Bar and Polling") {
                Toggle("Show Total Container Count (e.g. 2/4)", isOn: $vm.showTotalCount)

                Stepper(
                    "Background Poll Interval: \(vm.pollIntervalSeconds)s",
                    value: $vm.pollIntervalSeconds,
                    in: 3...60
                )
                .onChange(of: vm.pollIntervalSeconds) { _, _ in
                    vm.restartBgTimer()
                }
            }

            Section("Terminal and LazyDocker") {
                Picker("Terminal Application", selection: $vm.terminalPreferenceRaw) {
                    ForEach(TerminalPreference.allCases, id: \.rawValue) { pref in
                        Text(pref.displayName).tag(pref.rawValue)
                    }
                }
                Text("Auto uses your macOS default terminal for .command scripts, or pick Ghostty, kitty, iTerm2, WezTerm, Terminal.app, or Custom.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if vm.terminalPreference == .custom {
                    TextField("Custom Terminal (.app or binary path)", text: $vm.customTerminalPath)
                }

                TextField("Custom lazydocker binary path (optional)", text: $vm.lazydockerBinaryPath)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 470)
    }
}
