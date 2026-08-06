import CBlink1
import Foundation

/// A colour we can ask the blink(1) to display.
enum BlinkColor: Equatable {
    case off
    case rgb(Int, Int, Int)
}

/// Drives a blink(1) device through the blink1 C library, compiled into the
/// binary from the vendored `third_party/blink1-tool` sources.
///
/// The device handle is opened lazily and kept open across polls; if a write
/// fails (e.g. the light was unplugged) the handle is dropped so the next call
/// re-enumerates and reopens. Calls are serialised with a lock because polling
/// and the termination handler run on different queues.
enum Blink {
    /// Matches `blink1-tool`'s default fade time so transitions look the same.
    private static let fadeMillis: UInt16 = 300

    private static let lock = NSLock()
    private static var device: OpaquePointer?

    /// All device-state messages share a dedupe key, so losing and regaining
    /// the light always logs (each message differs from the previous one) while
    /// an unplugged light doesn't repeat on every poll.
    private static let deviceLogKey = "device"

    static func set(_ color: BlinkColor) {
        lock.lock()
        defer { lock.unlock() }

        guard let dev = openedDevice() else {
            Log.deduped(deviceLogKey, .error, "No blink(1) device found.")
            return
        }

        let rc: Int32
        switch color {
        case .off:
            rc = blink1_fadeToRGB(dev, fadeMillis, 0, 0, 0)
        case let .rgb(r, g, b):
            rc = blink1_fadeToRGB(dev, fadeMillis, clamp(r), clamp(g), clamp(b))
        }

        if rc < 0 {
            Log.deduped(deviceLogKey, .error, "blink(1) write failed (rc=\(rc)); closing device.")
            close()
        }
    }

    // MARK: - Device lifecycle

    private static func openedDevice() -> OpaquePointer? {
        if let dev = device { return dev }
        guard blink1_enumerate() > 0, let dev = blink1_open() else { return nil }
        device = dev
        Log.deduped(deviceLogKey, .info, "Opened blink(1) device.")
        return dev
    }

    private static func close() {
        if let dev = device {
            blink1_close_internal(dev)
        }
        device = nil
    }

    private static func clamp(_ value: Int) -> UInt8 {
        UInt8(min(255, max(0, value)))
    }
}
