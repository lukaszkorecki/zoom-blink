import Foundation

private let pollInterval: TimeInterval = 2
private let errorPollInterval: TimeInterval = 5

private let pollQueue = DispatchQueue(label: "com.user.zoomblink.poll")
private var signalSources: [DispatchSourceSignal] = []

/// Maps a Zoom snapshot to a blink(1) colour. Same logic as the Bash script:
///   - not running              -> off
///   - running, no meeting       -> dim grey
///   - meeting, video on, live   -> bright green
///   - meeting, video on, muted  -> green
///   - meeting, video off        -> bright yellow
private func color(for status: ZoomStatus) -> BlinkColor {
    guard status.running else { return .off }
    guard status.inMeeting else { return .rgb(20, 20, 20) }
    if status.videoOn && !status.micMuted { return .rgb(128, 255, 128) }
    if status.videoOn { return .rgb(0, 255, 0) }
    return .rgb(255, 255, 0)
}

private func poll() {
    let nextInterval: TimeInterval
    switch getZoomStatus() {
    case let .error(message):
        Log.deduped("zoom", .error, message)
        Blink.set(.rgb(255, 0, 0))
        nextInterval = errorPollInterval
    case let .status(status):
        Log.deduped(
            "zoom", .info,
            "running=\(status.running) in_meeting=\(status.inMeeting) "
                + "video=\(status.videoOn) mic_muted=\(status.micMuted)")
        Blink.set(color(for: status))
        nextInterval = pollInterval
    }
    pollQueue.asyncAfter(deadline: .now() + nextInterval) { poll() }
}

private func installSignalHandlers() {
    let handler = {
        Log.info("Received termination signal; turning light off.")
        Blink.set(.off)
        exit(0)
    }
    for sig in [SIGINT, SIGTERM] {
        signal(sig, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
        source.setEventHandler(handler: handler)
        source.resume()
        signalSources.append(source)
    }
}

Log.info("Starting zoom-blink")
requestAccessibilityIfNeeded()
installSignalHandlers()
pollQueue.async { poll() }
dispatchMain()
