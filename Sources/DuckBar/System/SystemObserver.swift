import AppKit

/// Listens (without polling) for system events that affect the duck: sleep/wake, screen lock,
/// screen saver, fast user switching, display changes, and app/space switches.
@MainActor
final class SystemObserver: NSObject {
    /// Called when the Mac becomes inactive (asleep, locked, screen saver…) or active again.
    var onInactiveChanged: ((Bool) -> Void)?
    /// Called when the frontmost app or Space may have changed (re-check full screen).
    var onEnvironmentChanged: (() -> Void)?
    /// Called after display configuration changes or wake from sleep.
    var onScreensChanged: (() -> Void)?

    private var reasons = Set<String>()
    var isInactive: Bool { !reasons.isEmpty }

    func start() {
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
        ws.addObserver(self, selector: #selector(screensDidSleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(screensDidWake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        ws.addObserver(self, selector: #selector(sessionResigned), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        ws.addObserver(self, selector: #selector(sessionActivated), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        ws.addObserver(self, selector: #selector(environmentChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        ws.addObserver(self, selector: #selector(environmentChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)

        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(self, selector: #selector(screenLocked), name: .init("com.apple.screenIsLocked"), object: nil)
        dnc.addObserver(self, selector: #selector(screenUnlocked), name: .init("com.apple.screenIsUnlocked"), object: nil)
        dnc.addObserver(self, selector: #selector(screenSaverStarted), name: .init("com.apple.screensaver.didstart"), object: nil)
        dnc.addObserver(self, selector: #selector(screenSaverStopped), name: .init("com.apple.screensaver.didstop"), object: nil)

        NotificationCenter.default.addObserver(self, selector: #selector(screenParametersChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    private func set(_ reason: String, _ active: Bool) {
        let was = isInactive
        if active { reasons.insert(reason) } else { reasons.remove(reason) }
        if was != isInactive { onInactiveChanged?(isInactive) }
    }

    @objc private func willSleep() { set("sleep", true) }
    @objc private func didWake() {
        set("sleep", false)
        onScreensChanged?()
        environmentChanged()
    }
    @objc private func screensDidSleep() { set("displays", true) }
    @objc private func screensDidWake() { set("displays", false) }
    @objc private func sessionResigned() { set("session", true) }
    @objc private func sessionActivated() { set("session", false) }
    @objc private func screenLocked() { set("locked", true) }
    @objc private func screenUnlocked() { set("locked", false) }
    @objc private func screenSaverStarted() { set("screensaver", true) }
    @objc private func screenSaverStopped() { set("screensaver", false) }

    @objc private func screenParametersChanged() {
        onScreensChanged?()
        environmentChanged()
    }

    @objc private func environmentChanged() {
        onEnvironmentChanged?()
        // Windows settle a moment after a Space/app switch; check once more shortly after.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            MainActor.assumeIsolated { self?.onEnvironmentChanged?() }
        }
    }
}

/// Detects a full-screen app or presentation on a given display.
enum FullScreenDetector {
    static func isFullScreenActive(on screen: NSScreen) -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let primary = NSScreen.screens.first else { return false }
        // CGWindowList uses top-left-origin coordinates relative to the primary display.
        let f = screen.frame
        let target = CGRect(x: f.minX, y: primary.frame.maxY - f.maxY, width: f.width, height: f.height)
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else { return false }
        for window in windows {
            guard let pid = window[kCGWindowOwnerPID as String] as? Int32, pid == front.processIdentifier,
                  let layer = window[kCGWindowLayer as String] as? Int, layer >= 0, layer < 1000,
                  let boundsDict = window[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            if let alpha = window[kCGWindowAlpha as String] as? Double, alpha < 0.1 { continue }
            if bounds.insetBy(dx: -1, dy: -1).contains(target) { return true }
        }
        return false
    }
}
