import Foundation

public enum DockerClientError: LocalizedError, Equatable {
    case daemonNotRunning(runtimeName: String)

    public var errorDescription: String? {
        switch self {
        case .daemonNotRunning(let runtimeName):
            return "\(runtimeName) is not running"
        }
    }
}

public struct DockerRuntimeApp: Sendable, Equatable {
    public let name: String
    public let appPath: String

    public init(name: String, appPath: String) {
        self.name = name
        self.appPath = appPath
    }
}

public actor DockerClient {
    private var resolvedDockerHost: String?

    public init() {}

    public func dockerBinary() throws -> String {
        guard let bin = ProcessRunner.resolveExecutable(candidates: ["docker"]) else {
            throw ProcessRunnerError.binaryNotFound("docker CLI not found in ~/.orbstack/bin, /opt/homebrew/bin, or /usr/local/bin")
        }
        return bin
    }

    public static func detectInstalledRuntimeApp() -> DockerRuntimeApp? {
        let fm = FileManager.default
        if fm.fileExists(atPath: "/Applications/OrbStack.app") {
            return DockerRuntimeApp(name: "OrbStack", appPath: "/Applications/OrbStack.app")
        }
        if fm.fileExists(atPath: "/Applications/Docker.app") {
            return DockerRuntimeApp(name: "Docker Desktop", appPath: "/Applications/Docker.app")
        }
        return nil
    }

    private static func candidateSocketPaths() -> [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return [
            "\(home)/.orbstack/run/docker.sock",
            "\(home)/.docker/run/docker.sock",
            "/var/run/docker.sock",
            "\(home)/.colima/default/docker.sock",
            "\(home)/.rd/docker.sock",
        ]
    }

    private static func isDaemonConnectionError(_ message: String) -> Bool {
        let lower = message.lowercased()
        return lower.contains("no such file or directory")
            || lower.contains("connection refused")
            || lower.contains("failed to connect to the docker api")
            || lower.contains("cannot connect to the docker daemon")
            || lower.contains("is the docker daemon running")
    }

    private func runDocker(arguments: [String], timeoutSeconds: TimeInterval) async throws -> ProcessResult {
        let docker = try dockerBinary()
        let initialEnv = resolvedDockerHost.map { ["DOCKER_HOST": $0] } ?? [:]

        do {
            return try await ProcessRunner.run(
                executable: docker,
                arguments: arguments,
                timeoutSeconds: timeoutSeconds,
                extraEnvironment: initialEnv
            )
        } catch let ProcessRunnerError.failed(_, message) where Self.isDaemonConnectionError(message) {
            resolvedDockerHost = nil
            let fm = FileManager.default
            for sock in Self.candidateSocketPaths() where fm.fileExists(atPath: sock) {
                let host = "unix://\(sock)"
                if let res = try? await ProcessRunner.run(
                    executable: docker,
                    arguments: arguments,
                    timeoutSeconds: timeoutSeconds,
                    extraEnvironment: ["DOCKER_HOST": host]
                ) {
                    resolvedDockerHost = host
                    return res
                }
            }
            let runtimeName = Self.detectInstalledRuntimeApp()?.name ?? "Docker"
            throw DockerClientError.daemonNotRunning(runtimeName: runtimeName)
        }
    }

    public func detectRuntimeLabel() async -> String? {
        if let host = resolvedDockerHost?.lowercased() {
            if host.contains("orbstack") { return "OrbStack" }
            if host.contains(".docker/") { return "Docker Desktop" }
            if host.contains("colima") { return "Colima" }
        }

        guard let bin = try? dockerBinary() else { return nil }
        guard let res = try? await ProcessRunner.run(
            executable: bin,
            arguments: ["context", "show"],
            timeoutSeconds: 3
        ) else {
            return nil
        }
        let ctx = res.stdoutString.trimmingCharacters(in: .whitespacesAndNewlines)
        if ctx.lowercased().contains("orbstack") {
            return "OrbStack"
        }
        if ctx.lowercased().contains("desktop") {
            return "Docker Desktop"
        }
        if FileManager.default.fileExists(atPath: "/Applications/OrbStack.app") && ctx == "default" {
            let sock = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".orbstack/run/docker.sock").path
            if FileManager.default.fileExists(atPath: sock) {
                return "OrbStack"
            }
        }
        return nil
    }

    public func fetchContainersAndStats(includeStats: Bool = false) async throws -> ContainersSnapshot {
        let psRes = try await runDocker(
            arguments: ["ps", "-a", "--format", "json"],
            timeoutSeconds: 15
        )
        let base = try parseContainers(psStdout: psRes.stdoutString)
        if !includeStats || base.runningCount == 0 {
            return base
        }

        if let statsRes = try? await runDocker(
            arguments: ["stats", "--no-stream", "--format", "json"],
            timeoutSeconds: 10
        ) {
            return try parseContainers(psStdout: psRes.stdoutString, statsStdout: statsRes.stdoutString)
        }
        return base
    }

    public func fetchImages() async throws -> [DockerImage] {
        let res = try await runDocker(
            arguments: ["images", "--format", "json"],
            timeoutSeconds: 15
        )
        return try parseImages(res.stdoutString)
    }

    public func fetchVolumes() async throws -> [DockerVolume] {
        if let dfRes = try? await runDocker(
            arguments: ["system", "df", "-v", "--format", "{{json .Volumes}}"],
            timeoutSeconds: 20
        ) {
            return try parseVolumes(dfVolumesJson: dfRes.stdoutString)
        }
        let lsRes = try await runDocker(
            arguments: ["volume", "ls", "--format", "json"],
            timeoutSeconds: 15
        )
        return try parseVolumes(dfVolumesJson: "", volumeLsStdout: lsRes.stdoutString)
    }

    public func fetchDiskSummary() async throws -> DiskSummary {
        let res = try await runDocker(
            arguments: ["system", "df", "--format", "json"],
            timeoutSeconds: 15
        )
        return try parseDiskSummary(res.stdoutString)
    }

    public func containerAction(_ action: ContainerAction, containerId: String) async throws {
        guard !containerId.isEmpty else {
            throw ProcessRunnerError.failed(1, "Missing container ID")
        }
        _ = try await runDocker(
            arguments: [action.rawValue, containerId],
            timeoutSeconds: 30
        )
    }
}
