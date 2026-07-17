// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "zoom-blink",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "zoom-blink",
            path: "Sources/zoom-blink"
        )
    ]
)
