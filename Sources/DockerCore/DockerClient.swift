import Foundation

public actor DockerClient {
    public init() {}

    public func dockerBinary() throws -> String {
        guard let bin = ProcessRunner.resolveExecutable(candidates: ["docker"]) else {
            throw ProcessRunnerError.binaryNotFound("docker CLI not found in ~/.orbstack/bin, /opt/homebrew/bin, or /usr/local/bin")
        }
        return bin
    }

    public func detectRuntimeLabel() async -> String? {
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
        if FileManager.default.fileExists(atPath: "/Applications/OrbStack.app") && ctx == "default" {
            let sock = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".orbstack/run/docker.sock").path
            if FileManager.default.fileExists(atPath: sock) {
                return "OrbStack"
            }
        }
        return nil
    }

    public func fetchContainersAndStats(includeStats: Bool = false) async throws -> ContainersSnapshot {
        let docker = try dockerBinary()
        let psRes = try await ProcessRunner.run(
            executable: docker,
            arguments: ["ps", "-a", "--format", "json"],
            timeoutSeconds: 15
        )
        let base = try parseContainers(psStdout: psRes.stdoutString)
        if !includeStats || base.runningCount == 0 {
            return base
        }

        if let statsRes = try? await ProcessRunner.run(
            executable: docker,
            arguments: ["stats", "--no-stream", "--format", "json"],
            timeoutSeconds: 10
        ) {
            return try parseContainers(psStdout: psRes.stdoutString, statsStdout: statsRes.stdoutString)
        }
        return base
    }

    public func fetchImages() async throws -> [DockerImage] {
        let docker = try dockerBinary()
        let res = try await ProcessRunner.run(
            executable: docker,
            arguments: ["images", "--format", "json"],
            timeoutSeconds: 15
        )
        return try parseImages(res.stdoutString)
    }

    public func fetchVolumes() async throws -> [DockerVolume] {
        let docker = try dockerBinary()
        if let dfRes = try? await ProcessRunner.run(
            executable: docker,
            arguments: ["system", "df", "-v", "--format", "{{json .Volumes}}"],
            timeoutSeconds: 20
        ) {
            return try parseVolumes(dfVolumesJson: dfRes.stdoutString)
        }
        let lsRes = try await ProcessRunner.run(
            executable: docker,
            arguments: ["volume", "ls", "--format", "json"],
            timeoutSeconds: 15
        )
        return try parseVolumes(dfVolumesJson: "", volumeLsStdout: lsRes.stdoutString)
    }

    public func fetchDiskSummary() async throws -> DiskSummary {
        let docker = try dockerBinary()
        let res = try await ProcessRunner.run(
            executable: docker,
            arguments: ["system", "df", "--format", "json"],
            timeoutSeconds: 15
        )
        return try parseDiskSummary(res.stdoutString)
    }

    public func containerAction(_ action: ContainerAction, containerId: String) async throws {
        guard !containerId.isEmpty else {
            throw ProcessRunnerError.failed(1, "Missing container ID")
        }
        let docker = try dockerBinary()
        _ = try await ProcessRunner.run(
            executable: docker,
            arguments: [action.rawValue, containerId],
            timeoutSeconds: 30
        )
    }
}
