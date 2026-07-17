import Foundation
import os

/// Logging that goes to both the unified logging system (visible via
/// `log stream --predicate 'subsystem == "com.user.zoomblink"'`) and stderr
/// (captured by launchd into ~/Library/Logs/zoom-blink.error.log).
enum Log {
    private static let logger = Logger(subsystem: "com.user.zoomblink", category: "main")

    static func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
        emit("INFO", message)
    }

    static func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
        emit("ERROR", message)
    }

    private static func emit(_ level: String, _ message: String) {
        let line = "[zoom-blink] \(level): \(message)\n"
        FileHandle.standardError.write(Data(line.utf8))
    }
}
