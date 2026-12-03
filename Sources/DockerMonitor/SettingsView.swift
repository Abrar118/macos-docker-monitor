import SwiftUI
import DockerCore

struct SettingsView: View {
    @ObservedObject var vm: DockerViewModel

    var body: some View {
        Form {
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
        .frame(width: 460, height: 340)
    }
}
