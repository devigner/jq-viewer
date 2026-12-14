// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "JQPlayground",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "JQPlayground",
            path: "Sources/JQPlayground"
        )
    ]
)
