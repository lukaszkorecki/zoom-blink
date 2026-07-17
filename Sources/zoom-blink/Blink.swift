import Foundation

/// A colour we can ask the blink(1) to display.
enum BlinkColor: Equatable {
    case off
    case rgb(Int, Int, Int)
}

/// Drives a blink(1) device by shelling out to `blink1-tool`.
///
/// This mirrors what the original Bash script did. A future iteration can talk
/// to the blink(1) C library directly instead of spawning a process.
enum Blink {
    static let toolPath = "/opt/homebrew/bin/blink1-tool"

    static func set(_ color: BlinkColor) {
        switch color {
        case .off:
            run(["--off"])
        case let .rgb(r, g, b):
            run(["--rgb", "\(r),\(g),\(b)"])
        }
    }

    private static func run(_ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: toolPath)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            Log.error("Failed to run \(toolPath): \(error.localizedDescription)")
        }
    }
}
