// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DockerMonitor",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(name: "DockerCore", targets: ["DockerCore"]),
        .executable(name: "DockerMonitor", targets: ["DockerMonitor"]),
    ],
    targets: [
        .target(
            name: "DockerCore",
            path: "Sources/DockerCore"
        ),
        .executableTarget(
            name: "DockerMonitor",
            dependencies: ["DockerCore"],
            path: "Sources/DockerMonitor"
        ),
        .testTarget(
            name: "DockerCoreTests",
            dependencies: ["DockerCore"],
            path: "Tests/DockerCoreTests"
        ),
    ]
)
