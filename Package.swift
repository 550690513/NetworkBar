// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "NetworkBar",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "NetworkBar",
            path: "Sources/NetworkBar"
        )
    ]
)
