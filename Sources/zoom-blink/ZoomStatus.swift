import AppKit
import ApplicationServices

/// Snapshot of Zoom's state, mirroring the original AppleScript's JSON output.
struct ZoomStatus {
    var running: Bool
    var inMeeting: Bool
    var micMuted: Bool
    var videoOn: Bool
}

enum ZoomQueryResult {
    case status(ZoomStatus)
    /// A problem that should surface as the error colour (e.g. missing
    /// Accessibility permission), rather than a normal "not in a meeting" state.
    case error(String)
}

private let zoomBundleID = "us.zoom.xos"

/// How long Zoom's menu bar may stay unreadable before it counts as a fault
/// rather than a transient start-up state. Only touched from the poll queue.
private let menuBarGrace: TimeInterval = 30
private var menuBarUnreadableSince: Date?

/// Inspects the running Zoom app via the Accessibility API, reading the same
/// menu-bar items the AppleScript version relied on.
func getZoomStatus() -> ZoomQueryResult {
    guard AXIsProcessTrusted() else {
        return .error(
            "Accessibility permission not granted. Add zoom-blink in "
                + "System Settings > Privacy & Security > Accessibility.")
    }

    guard let zoom = zoomApplication() else {
        menuBarUnreadableSince = nil
        return .status(ZoomStatus(running: false, inMeeting: false, micMuted: false, videoOn: false))
    }

    var status = ZoomStatus(running: true, inMeeting: false, micMuted: false, videoOn: false)

    let app = AXUIElementCreateApplication(zoom.processIdentifier)
    guard let menuBar = copyElement(app, kAXMenuBarAttribute) else {
        // Not readable yet is normal for a moment while Zoom starts up, so
        // report idle at first rather than flashing red. Past the grace period
        // it's a real fault: reporting idle indefinitely is indistinguishable
        // from "not in a meeting", which is how a stale pid went unnoticed for
        // days.
        let since = menuBarUnreadableSince ?? Date()
        menuBarUnreadableSince = since
        guard Date().timeIntervalSince(since) > menuBarGrace else {
            return .status(status)
        }
        return .error(
            "Zoom is running but its menu bar has been unreadable for over "
                + "\(Int(menuBarGrace))s; meeting state can't be determined.")
    }
    menuBarUnreadableSince = nil

    // "Meeting" only appears in the menu bar while in a meeting.
    guard let meetingItem = children(menuBar).first(where: { title(of: $0) == "Meeting" }) else {
        return .status(status)
    }
    status.inMeeting = true

    // The menu-bar item has a single child: the menu itself.
    guard let meetingMenu = children(meetingItem).first else {
        return .status(status)
    }

    // Zoom's menu titles use sentence case ("Mute audio", "Stop video"), so we
    // match case-insensitively to stay resilient to capitalisation tweaks. The
    // menu offers the *opposite* action of the current state: "Mute audio"
    // means the mic is currently live, "Stop video" means video is currently on.
    for item in children(meetingMenu) {
        switch title(of: item)?.lowercased() {
        case "mute audio": status.micMuted = false
        case "unmute audio": status.micMuted = true
        case "start video": status.videoOn = false
        case "stop video": status.videoOn = true
        default: break
        }
    }

    return .status(status)
}

/// Prompts for Accessibility permission if it hasn't been granted yet.
@discardableResult
func requestAccessibilityIfNeeded() -> Bool {
    let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    let trusted = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    if !trusted {
        Log.error(
            "Accessibility permission required. Approve zoom-blink in "
                + "System Settings > Privacy & Security > Accessibility.")
    }
    return trusted
}

// MARK: - Helpers

/// Looks Zoom up fresh on every call.
///
/// `NSWorkspace.shared.runningApplications` is only refreshed while the main
/// run loop runs in a common mode, and this process never runs it — it hands
/// control to `dispatchMain()` and polls on a background queue. That list is
/// therefore frozen at whatever it held on first access, so once Zoom restarts
/// we keep querying a dead pid and silently report "no meeting" forever.
private func zoomApplication() -> NSRunningApplication? {
    NSRunningApplication.runningApplications(withBundleIdentifier: zoomBundleID)
        .first { !$0.isTerminated }
}

private func copyAttribute(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
        return nil
    }
    return value
}

private func copyElement(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
    guard let value = copyAttribute(element, attribute),
        CFGetTypeID(value) == AXUIElementGetTypeID()
    else { return nil }
    return (value as! AXUIElement)
}

private func children(_ element: AXUIElement) -> [AXUIElement] {
    (copyAttribute(element, kAXChildrenAttribute) as? [AXUIElement]) ?? []
}

private func title(of element: AXUIElement) -> String? {
    copyAttribute(element, kAXTitleAttribute) as? String
}
