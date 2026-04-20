// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "JoyConMac",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "JoyConMac",
            path: "Sources/JoyConMac"
        )
    ]
)
