import Foundation

public struct ContainerStats: Equatable, Sendable {
    public let cpuPerc: String
    public let memUsage: String
    public let memPerc: String
    public let netIO: String
    public let blockIO: String
}

public struct DockerContainer: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let image: String
    public let state: String
    public let status: String
    public let health: String?
    public let composeProject: String?
    public let ports: String?
    public let isRunning: Bool
    public let stats: ContainerStats?
}

public struct ContainersSnapshot: Equatable, Sendable {
    public let containers: [DockerContainer]
    public let runningCount: Int
    public let totalCount: Int
}

public struct DockerImage: Identifiable, Equatable, Sendable {
    public let id: String
    public let repository: String
    public let tag: String
    public let displayName: String
    public let size: String
    public let createdSince: String
    public let containersCount: Int
    public let isDangling: Bool
    public let isUnused: Bool
}

public struct DockerVolume: Identifiable, Equatable, Sendable {
    public var id: String { name }
    public let name: String
    public let driver: String
    public let size: String?
    public let linksCount: Int
    public let composeProject: String?
    public let isUnused: Bool
}

public struct DiskCategory: Equatable, Sendable {
    public let size: String
    public let totalCount: Int
    public let active: Int
    public let reclaimable: String
}

public struct DiskSummary: Equatable, Sendable {
    public let images: DiskCategory?
    public let containers: DiskCategory?
    public let volumes: DiskCategory?
    public let buildCache: DiskCategory?
}

public enum ContainerAction: String, Sendable {
    case start
    case stop
    case restart
}

public func parseNdjson(_ text: String) throws -> [[String: Any]] {
    var out: [[String: Any]] = []
    for rawLine in text.components(separatedBy: .newlines) {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        if line.isEmpty { continue }
        guard let data = line.data(using: .utf8),
              let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            continue
        }
        out.append(obj)
    }
    return out
}

public func extractComposeProject(_ labelsStr: String?) -> String? {
    guard let labelsStr, !labelsStr.isEmpty else { return nil }
    let pattern = "(?:^|,)com\\.docker\\.compose\\.project=([^,]+)"
    guard let regex = try? NSRegularExpression(pattern: pattern),
          let match = regex.firstMatch(in: labelsStr, range: NSRange(labelsStr.startIndex..., in: labelsStr)),
          let range = Range(match.range(at: 1), in: labelsStr) else {
        return nil
    }
    let value = String(labelsStr[range]).trimmingCharacters(in: .whitespacesAndNewlines)
    return value.isEmpty ? nil : value
}

public func formatPorts(_ portsStr: String?) -> String? {
    guard let portsStr, !portsStr.isEmpty else { return nil }
    var seen = Set<String>()
    var list: [String] = []

    let mappedRegex = try? NSRegularExpression(pattern: "(?:[\\d.:\\[\\]]+:)?(\\d+)->(\\d+)(?:/\\w+)?")
    let exposedRegex = try? NSRegularExpression(pattern: "^(\\d+)(?:/\\w+)?$")

    for rawPart in portsStr.components(separatedBy: ",") {
        let token = rawPart.trimmingCharacters(in: .whitespacesAndNewlines)
        if token.isEmpty { continue }

        let nsRange = NSRange(token.startIndex..., in: token)
        let label: String
        if let m = mappedRegex?.firstMatch(in: token, range: nsRange),
           let r1 = Range(m.range(at: 1), in: token),
           let r2 = Range(m.range(at: 2), in: token) {
            let p1 = String(token[r1])
            let p2 = String(token[r2])
            label = p1 == p2 ? p1 : "\(p1)→\(p2)"
        } else if let m = exposedRegex?.firstMatch(in: token, range: nsRange),
                  let r1 = Range(m.range(at: 1), in: token) {
            label = String(token[r1])
        } else {
            label = token
        }

        if !seen.contains(label) {
            seen.insert(label)
            list.append(label)
        }
    }

    if list.isEmpty { return nil }
    if list.count <= 2 { return list.joined(separator: ", ") }
    return "\(list.prefix(2).joined(separator: ", ")) +\(list.count - 2)"
}

private func stateRank(_ state: String) -> Int {
    switch state {
    case "running": return 0
    case "restarting": return 1
    case "paused": return 2
    default: return 3
    }
}

public func parseContainers(psStdout: String, statsStdout: String = "") throws -> ContainersSnapshot {
    let rawContainers = try parseNdjson(psStdout)
    let rawStats = try parseNdjson(statsStdout)

    func findStats(id: String, name: String) -> [String: Any]? {
        guard !rawStats.isEmpty else { return nil }
        return rawStats.first { stat in
            let sid = (stat["ID"] as? String) ?? ""
            if !sid.isEmpty && !id.isEmpty && (sid.hasPrefix(id) || id.hasPrefix(sid)) {
                return true
            }
            if let sName = stat["Name"] as? String, !name.isEmpty, sName == name {
                return true
            }
            return false
        }
    }

    var containers: [DockerContainer] = rawContainers.map { row in
        let id = (row["ID"] as? String) ?? ""
        let rawName = (row["Names"] as? String) ?? id
        let name = rawName.hasPrefix("/") ? String(rawName.dropFirst()) : rawName
        let state = ((row["State"] as? String) ?? "unknown").lowercased()
        let isRunning = state == "running"
        let rawStat = isRunning ? findStats(id: id, name: name) : nil
        let rawHealth = (row["HealthStatus"] as? String) ?? ""
        let health = (!rawHealth.isEmpty && rawHealth != "none") ? rawHealth.lowercased() : nil

        let stats = rawStat.map {
            ContainerStats(
                cpuPerc: ($0["CPUPerc"] as? String) ?? "0.00%",
                memUsage: ($0["MemUsage"] as? String) ?? "0B / 0B",
                memPerc: ($0["MemPerc"] as? String) ?? "0.00%",
                netIO: ($0["NetIO"] as? String) ?? "0B / 0B",
                blockIO: ($0["BlockIO"] as? String) ?? "0B / 0B"
            )
        }

        return DockerContainer(
            id: id,
            name: name,
            image: (row["Image"] as? String) ?? "",
            state: state,
            status: (row["Status"] as? String) ?? state,
            health: health,
            composeProject: extractComposeProject(row["Labels"] as? String),
            ports: formatPorts(row["Ports"] as? String),
            isRunning: isRunning,
            stats: stats
        )
    }

    containers.sort { a, b in
        let rDiff = stateRank(a.state) - stateRank(b.state)
        if rDiff != 0 { return rDiff < 0 }
        return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
    }

    let runningCount = containers.filter(\.isRunning).count
    return ContainersSnapshot(
        containers: containers,
        runningCount: runningCount,
        totalCount: containers.count
    )
}

public func parseImages(_ imagesStdout: String) throws -> [DockerImage] {
    let rows = try parseNdjson(imagesStdout)
    var images: [DockerImage] = rows.map { row in
        let id = (row["ID"] as? String) ?? ""
        let repo = (row["Repository"] as? String) ?? "<none>"
        let tag = (row["Tag"] as? String) ?? "<none>"
        let isDangling = repo == "<none>" || tag == "<none>"
        let countStr = (row["Containers"] as? String) ?? "0"
        let containersCount = Int(countStr) ?? (row["Containers"] as? NSNumber)?.intValue ?? 0
        let displayName = isDangling ? "<dangling> (\(String(id.prefix(12))))" : "\(repo):\(tag)"

        return DockerImage(
            id: id,
            repository: repo,
            tag: tag,
            displayName: displayName,
            size: (row["Size"] as? String) ?? "0B",
            createdSince: (row["CreatedSince"] as? String) ?? "",
            containersCount: containersCount,
            isDangling: isDangling,
            isUnused: containersCount == 0
        )
    }

    images.sort { a, b in
        if a.isDangling != b.isDangling { return !a.isDangling && b.isDangling }
        return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
    }

    return images
}

public func parseVolumes(dfVolumesJson: String, volumeLsStdout: String = "") throws -> [DockerVolume] {
    var rows: [[String: Any]] = []
    let trimmed = dfVolumesJson.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmed.isEmpty,
       let data = trimmed.data(using: .utf8),
       let parsed = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
        rows = parsed
    }
    if rows.isEmpty && !volumeLsStdout.isEmpty {
        rows = try parseNdjson(volumeLsStdout)
    }

    var volumes: [DockerVolume] = rows.map { row in
        let name = (row["Name"] as? String) ?? ""
        let linksStr = (row["Links"] as? String) ?? ""
        let linksCount = Int(linksStr) ?? (row["Links"] as? NSNumber)?.intValue ?? 0
        let rawSize = row["Size"] as? String
        let size = (rawSize != nil && rawSize != "N/A") ? rawSize : nil

        return DockerVolume(
            name: name,
            driver: (row["Driver"] as? String) ?? "local",
            size: size,
            linksCount: linksCount,
            composeProject: extractComposeProject(row["Labels"] as? String),
            isUnused: linksCount == 0
        )
    }

    volumes.sort { a, b in
        if a.isUnused != b.isUnused { return !a.isUnused && b.isUnused }
        return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
    }

    return volumes
}

public func parseDiskSummary(_ dfStdout: String) throws -> DiskSummary {
    let rows = try parseNdjson(dfStdout)
    var images: DiskCategory?
    var containers: DiskCategory?
    var volumes: DiskCategory?
    var buildCache: DiskCategory?

    for row in rows {
        let total = Int((row["TotalCount"] as? String) ?? "") ?? (row["TotalCount"] as? NSNumber)?.intValue ?? 0
        let active = Int((row["Active"] as? String) ?? "") ?? (row["Active"] as? NSNumber)?.intValue ?? 0
        let cat = DiskCategory(
            size: (row["Size"] as? String) ?? "0B",
            totalCount: total,
            active: active,
            reclaimable: (row["Reclaimable"] as? String) ?? "0B"
        )

        switch row["Type"] as? String {
        case "Images": images = cat
        case "Containers": containers = cat
        case "Local Volumes": volumes = cat
        case "Build Cache": buildCache = cat
        default: break
        }
    }

    return DiskSummary(images: images, containers: containers, volumes: volumes, buildCache: buildCache)
}
