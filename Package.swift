// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "zoom-blink",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        // The blink1 C library, vendored via the third_party/blink1-tool
        // submodule (which carries hidapi as its own submodule). We compile it
        // from source instead of linking Homebrew's libBlink1, so the binary has
        // no external runtime dependency beyond the OS frameworks.
        .target(
            name: "CBlink1",
            path: "Sources/CBlink1",
            publicHeadersPath: "include",
            cSettings: [
                // blink1-lib.h / *-lowlevel-hidapi.h live at the submodule root.
                .headerSearchPath("../../third_party/blink1-tool"),
                // hidapi.h lives under the nested hidapi submodule.
                .headerSearchPath("../../third_party/blink1-tool/hidapi/hidapi"),
                .define("USE_HIDAPI", to: "1"),
            ],
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation"),
            ]
        ),
        .executableTarget(
            name: "zoom-blink",
            dependencies: ["CBlink1"],
            path: "Sources/zoom-blink"
        ),
    ]
)
