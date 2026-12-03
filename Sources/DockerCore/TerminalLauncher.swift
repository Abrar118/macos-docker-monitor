import AppKit
import Foundation

public enum TerminalPreference: String, CaseIterable, Sendable {
    case auto
    case ghostty
    case kitty
    case iterm
    case wezterm
    case alacritty
    case warp
    case terminal
    case custom

    public var displayName: String {
        switch self {
        case .auto: return "Auto (System Default)"
        case .ghostty: return "Ghostty"
        case .kitty: return "kitty"
        case .iterm: return "iTerm2"
        case .wezterm: return "WezTerm"
        case .alacritty: return "Alacritty"
        case .warp: return "Warp"
        case .terminal: return "Terminal.app"
        case .custom: return "Custom Path"
        }
    }
}

public enum TerminalLauncherError: LocalizedError {
    case binaryNotFound(String)
    case launchFailed(String)

    public var errorDescription: String? {
        switch self {
        case .binaryNotFound(let msg): return msg
        case .launchFailed(let msg): return msg
        }
    }
}

public enum TerminalLauncher {
    public static func openLazydocker(
        customLazydockerPath: String = "",
        terminalPreference: TerminalPreference = .auto,
        customTerminalPath: String = ""
    ) throws {
        guard let lazyBin = ProcessRunner.resolveExecutable(customPath: customLazydockerPath, candidates: ["lazydocker"]) else {
            throw TerminalLauncherError.binaryNotFound("lazydocker not found in /opt/homebrew/bin, /usr/local/bin, or ~/.local/bin")
        }
        try launchCommand([lazyBin], preference: terminalPreference, customTerminalPath: customTerminalPath)
    }

    public static func openContainerLogs(
        containerId: String,
        terminalPreference: TerminalPreference = .auto,
        customTerminalPath: String = ""
    ) throws {
        guard !containerId.isEmpty else {
            throw TerminalLauncherError.launchFailed("Missing container ID")
        }
        guard let dockerBin = ProcessRunner.resolveExecutable(candidates: ["docker"]) else {
            throw TerminalLauncherError.binaryNotFound("docker CLI not found")
        }
        try launchCommand(
            [dockerBin, "logs", "-f", "--tail", "200", containerId],
            preference: terminalPreference,
            customTerminalPath: customTerminalPath
        )
    }

    public static func launchCommand(
        _ commandArgs: [String],
        preference: TerminalPreference,
        customTerminalPath: String = ""
    ) throws {
        let scriptURL = try writeWrapperScript(commandArgs: commandArgs)

        if preference == .custom {
            let trimmed = customTerminalPath.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                throw TerminalLauncherError.binaryNotFound("Custom terminal path is empty")
            }
            let targetURL = URL(fileURLWithPath: trimmed)
            try openScript(scriptURL, withTarget: targetURL)
            return
        }

        if preference == .auto {
            if let defaultApp = NSWorkspace.shared.urlForApplication(toOpen: scriptURL) {
                try openScript(scriptURL, withTarget: defaultApp)
                return
            }
            if !NSWorkspace.shared.open(scriptURL) {
                throw TerminalLauncherError.launchFailed("macOS could not open terminal launcher script")
            }
            return
        }

        if let appOrBin = resolvePreferredTerminal(preference) {
            try openScript(scriptURL, withTarget: appOrBin)
            return
        }

        throw TerminalLauncherError.binaryNotFound("\(preference.displayName) was not found in /Applications or PATH")
    }

    private static func writeWrapperScript(commandArgs: [String]) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("docker-monitor-launch", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let scriptURL = dir.appendingPathComponent("run-\(UUID().uuidString).command")
        let quotedCmd = commandArgs.map(shellQuote).joined(separator: " ")
        let content = """
        #!/usr/bin/env bash
        export PATH="$HOME/.orbstack/bin:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$PATH"
        \(quotedCmd)
        status=$?
        if [ "$status" -ne 0 ]; then
          echo ""
          echo "Command exited with status $status"
          read -r -p "Press Enter to close..."
        fi
        """
        try content.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: scriptURL.path)
        return scriptURL
    }

    private static func shellQuote(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "'", with: "'\\''")
        return "'\(escaped)'"
    }

    private static func resolvePreferredTerminal(_ preference: TerminalPreference) -> URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let appNames: [String]
        let cliNames: [String]

        switch preference {
        case .ghostty:
            appNames = ["Ghostty.app"]
            cliNames = ["ghostty"]
        case .kitty:
            appNames = ["kitty.app"]
            cliNames = ["kitty"]
        case .iterm:
            appNames = ["iTerm.app"]
            cliNames = []
        case .wezterm:
            appNames = ["WezTerm.app"]
            cliNames = ["wezterm"]
        case .alacritty:
            appNames = ["Alacritty.app"]
            cliNames = ["alacritty"]
        case .warp:
            appNames = ["Warp.app"]
            cliNames = []
        case .terminal:
            appNames = ["Terminal.app"]
            cliNames = []
        case .auto, .custom:
            return nil
        }

        let appRoots = [
            "/Applications",
            "\(home)/Applications",
            "/System/Applications/Utilities",
        ]
        for appName in appNames {
            for root in appRoots {
                let candidate = "\(root)/\(appName)"
                if FileManager.default.fileExists(atPath: candidate) {
                    return URL(fileURLWithPath: candidate)
                }
            }
        }

        if let bin = ProcessRunner.resolveExecutable(candidates: cliNames) {
            return URL(fileURLWithPath: bin)
        }
        return nil
    }

    private static func openScript(_ scriptURL: URL, withTarget targetURL: URL) throws {
        let name = targetURL.lastPathComponent.lowercased()
        let isBundle = targetURL.pathExtension.lowercased() == "app"

        if !isBundle {
            let proc = Process()
            proc.executableURL = targetURL
            proc.environment = ProcessRunner.enrichedEnvironment()
            if name.contains("wezterm") {
                proc.arguments = ["start", "--", scriptURL.path]
            } else if name.contains("kitty") {
                proc.arguments = [scriptURL.path]
            } else {
                proc.arguments = ["-e", scriptURL.path]
            }
            try proc.run()
            return
        }

        if name.contains("ghostty") || name.contains("alacritty") {
            try runOpenTool(arguments: ["-na", targetURL.path, "--args", "-e", scriptURL.path])
            return
        }
        if name.contains("kitty") {
            try runOpenTool(arguments: ["-na", targetURL.path, "--args", scriptURL.path])
            return
        }
        if name.contains("wezterm") {
            try runOpenTool(arguments: ["-na", targetURL.path, "--args", "start", "--", scriptURL.path])
            return
        }

        let config = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([scriptURL], withApplicationAt: targetURL, configuration: config) { _, error in
            if let error {
                NSLog("DockerMonitor TerminalLauncher error: %@", error.localizedDescription)
            }
        }
    }

    private static func runOpenTool(arguments: [String]) throws {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        proc.arguments = arguments
        try proc.run()
    }
}
