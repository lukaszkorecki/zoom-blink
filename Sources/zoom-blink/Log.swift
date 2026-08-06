import Foundation
import os

/// Logging that goes to both the unified logging system (visible via
/// `log stream --predicate 'subsystem == "com.user.zoomblink"'`) and stderr
/// (captured by launchd into ~/Library/Logs/zoom-blink.error.log).
///
/// launchd opens the stderr file itself and holds it in append mode for the
/// life of the process, so the file can't be rotated by renaming it — we'd keep
/// writing to the old inode. Instead it's capped in place: once it outgrows
/// `maxStderrBytes` we truncate back to zero and carry on.
enum Log {
    enum Level: String {
        case info = "INFO"
        case error = "ERROR"
    }

    /// The unified log keeps the long history; the stderr file is only a recent
    /// tail, so it doesn't need to be large.
    private static let maxStderrBytes: off_t = 4 * 1024 * 1024

    /// How long a deduplicated message stays suppressed before being logged
    /// again, so an unchanging state still shows the service is alive.
    private static let heartbeat: TimeInterval = 15 * 60

    private static let logger = Logger(subsystem: "com.user.zoomblink", category: "main")
    private static let lock = NSLock()
    private static var lastDeduped: [String: (message: String, at: Date)] = [:]

    /// Local time, so lines line up with what `log show` and `launchctl` print
    /// when tracing a start-up problem.
    private static let timestampFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = .current
        return formatter
    }()

    static func info(_ message: String) {
        emit(.info, message)
    }

    static func error(_ message: String) {
        emit(.error, message)
    }

    /// Emits only when `message` differs from the last one logged under `key`,
    /// or when the heartbeat interval has elapsed. Polling runs every couple of
    /// seconds and almost always produces an identical line; logging every one
    /// of them grew the stderr file to tens of megabytes.
    ///
    /// Messages describing the same thing should share a key — alternating
    /// between them then always logs, because each one differs from the last.
    static func deduped(_ key: String, _ level: Level, _ message: String) {
        let now = Date()
        lock.lock()
        if let previous = lastDeduped[key],
            previous.message == message,
            now.timeIntervalSince(previous.at) < heartbeat
        {
            lock.unlock()
            return
        }
        lastDeduped[key] = (message, now)
        lock.unlock()

        emit(level, message)
    }

    private static func emit(_ level: Level, _ message: String) {
        switch level {
        case .info: logger.info("\(message, privacy: .public)")
        case .error: logger.error("\(message, privacy: .public)")
        }

        let line = "\(timestampFormatter.string(from: Date())) [zoom-blink] \(level.rawValue): "
            + "\(message)\n"
        lock.lock()
        defer { lock.unlock() }
        capStderrIfNeeded()
        FileHandle.standardError.write(Data(line.utf8))
    }

    /// Truncates the launchd-captured stderr file once it outgrows the cap.
    /// Only regular files are touched, so a foreground `mise run run` with
    /// stderr on a terminal or a pipe is left alone.
    ///
    /// Caller must hold `lock`.
    private static func capStderrIfNeeded() {
        var info = stat()
        guard fstat(STDERR_FILENO, &info) == 0,
            info.st_mode & S_IFMT == S_IFREG,
            info.st_size > maxStderrBytes,
            ftruncate(STDERR_FILENO, 0) == 0
        else { return }

        let marker = "\(timestampFormatter.string(from: Date())) [zoom-blink] INFO: "
            + "truncated log at \(info.st_size) bytes\n"
        FileHandle.standardError.write(Data(marker.utf8))
    }
}
