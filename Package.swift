// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Wacrawl",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Wacrawl",
            path: "Sources/Wacrawl"
        )
    ]
)
