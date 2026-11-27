import AppKit
import DuckKit

/// The menubar item and its menu.
@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let stage: DuckStage
    private let prefs: Preferences
    private let openSettings: () -> Void

    private let visibilityItem = NSMenuItem(title: "Hide Duck", action: #selector(toggleVisibility), keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "Pause", action: #selector(togglePause), keyEquivalent: "")
    private let stayInPlaceItem = NSMenuItem(title: "Stay in Place (Don't Roam)", action: #selector(toggleStayInPlace), keyEquivalent: "")
    private let stayAwakeItem = NSMenuItem(title: "Keep Duck Awake (Don't Sleep)", action: #selector(toggleStayAwake), keyEquivalent: "")
    private let flingItem = NSMenuItem(title: "Fling Duck!", action: #selector(fling), keyEquivalent: "")
    private let wanderItem = NSMenuItem(title: "Let Duck Wander", action: #selector(wander), keyEquivalent: "")
    private let danceItem = NSMenuItem(title: "Make Duck Dance", action: #selector(dance), keyEquivalent: "")
    private let feedItem = NSMenuItem(title: "Drop a Snack", action: #selector(feed), keyEquivalent: "")
    private let sleepItem = NSMenuItem(title: "Make Duck Sleep", action: #selector(toggleSleep), keyEquivalent: "")
    private let duckStyleItem = NSMenuItem(title: "Duck Style", action: nil, keyEquivalent: "")
    private let duckSizeItem = NSMenuItem(title: "Duck Size", action: nil, keyEquivalent: "")
    private let positioningItem = NSMenuItem(title: "Screen Area", action: nil, keyEquivalent: "")
    private let personalityItem = NSMenuItem(title: "Personality", action: nil, keyEquivalent: "")

    init(stage: DuckStage, prefs: Preferences, openSettings: @escaping () -> Void) {
        self.stage = stage
        self.prefs = prefs
        self.openSettings = openSettings
        super.init()

        if let button = item.button {
            button.image = MenuBarIcon.make()
            button.imagePosition = .imageOnly
            button.setAccessibilityTitle("DuckBar")
            button.toolTip = "DuckBar"
        }

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        for entry in [visibilityItem, pauseItem, .separator(), stayInPlaceItem, stayAwakeItem,
                      .separator(), flingItem, wanderItem, danceItem, feedItem, sleepItem,
                      .separator(), duckStyleItem, duckSizeItem, positioningItem, personalityItem] {
            entry.target = self
            menu.addItem(entry)
        }

        let styleMenu = NSMenu()
        for style in DuckStyle.allCases {
            let option = NSMenuItem(title: "\(style.displayName) (\(style.badgeText))", action: #selector(chooseStyle(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = style.rawValue
            option.toolTip = style.tagline
            styleMenu.addItem(option)
        }
        duckStyleItem.submenu = styleMenu

        let sizeMenu = NSMenu()
        for preset in DuckSizePreset.allCases {
            let option = NSMenuItem(title: preset.menuTitle, action: #selector(chooseSize(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = preset.rawValue
            sizeMenu.addItem(option)
        }
        duckSizeItem.submenu = sizeMenu

        let positioningMenu = NSMenu()
        for mode in ScreenPositioning.allCases {
            let option = NSMenuItem(title: mode.title, action: #selector(choosePositioning(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = mode.rawValue
            positioningMenu.addItem(option)
        }
        positioningItem.submenu = positioningMenu

        let personalityMenu = NSMenu()
        for personality in DuckPersonality.allCases {
            let option = NSMenuItem(title: personality.displayName, action: #selector(choosePersonality(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = personality.rawValue
            option.image = NSImage(systemSymbolName: personality.symbolName, accessibilityDescription: nil)
            option.toolTip = personality.summary
            personalityMenu.addItem(option)
        }
        personalityItem.submenu = personalityMenu

        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Duck Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit DuckBar", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        item.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let visible = stage.isUserVisible
        visibilityItem.title = visible ? "Hide Duck" : "Show Duck"
        pauseItem.title = stage.isPaused ? "Resume" : "Pause"
        pauseItem.isEnabled = visible
        stayInPlaceItem.state = prefs.stayInPlace ? .on : .off
        stayAwakeItem.state = prefs.stayAwake ? .on : .off
        let canAct = visible && !stage.isPaused && !stage.isFullScreenHidden
        flingItem.isEnabled = canAct
        wanderItem.isEnabled = canAct && !prefs.stayInPlace
        danceItem.isEnabled = canAct
        feedItem.isHidden = prefs.duckStyle == .shubaGif
        feedItem.isEnabled = canAct && prefs.duckStyle != .shubaGif
        sleepItem.isEnabled = canAct && (stage.isAsleep || !prefs.stayAwake)
        sleepItem.title = stage.isAsleep ? "Wake Duck Up" : "Make Duck Sleep"
        for option in duckStyleItem.submenu?.items ?? [] {
            option.state = (option.representedObject as? String) == prefs.duckStyle.rawValue ? .on : .off
        }
        for option in duckSizeItem.submenu?.items ?? [] {
            let value = option.representedObject as? Double
            option.state = value.map { abs($0 - prefs.duckSize) < 0.5 } == true ? .on : .off
        }
        for option in positioningItem.submenu?.items ?? [] {
            option.state = (option.representedObject as? String) == prefs.positioning.rawValue ? .on : .off
        }
        for option in personalityItem.submenu?.items ?? [] {
            option.state = (option.representedObject as? String) == prefs.personality.rawValue ? .on : .off
        }
    }

    @objc private func toggleVisibility() {
        if stage.isUserVisible { stage.hide() } else { stage.show() }
    }

    @objc private func togglePause() { stage.setPaused(!stage.isPaused) }
    @objc private func toggleStayInPlace() { prefs.stayInPlace.toggle() }
    @objc private func toggleStayAwake() { prefs.stayAwake.toggle() }
    @objc private func fling() { stage.flingRandomly() }
    @objc private func wander() { stage.perform(.wander) }
    @objc private func dance() { stage.perform(.dance) }
    @objc private func feed() { stage.feedNearby() }
    @objc private func toggleSleep() { stage.perform(stage.isAsleep ? .wake : .sleep) }
    @objc private func showSettings() { openSettings() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func chooseStyle(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let style = DuckStyle(rawValue: raw) else { return }
        prefs.duckStyle = style
    }

    @objc private func chooseSize(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? Double else { return }
        prefs.duckSize = value
    }

    @objc private func choosePositioning(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = ScreenPositioning(rawValue: raw) else { return }
        prefs.positioning = mode
    }

    @objc private func choosePersonality(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let personality = DuckPersonality(rawValue: raw) else { return }
        prefs.personality = personality
    }
}

/// Draws the duck's silhouette as a template image so it adapts to light/dark menubars.
enum MenuBarIcon {
    static func make() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let renderer = DuckRenderer()
            let (path, eye) = renderer.iconSilhouette()
            let box = path.boundingBoxOfPath
            let scale = min((rect.width - 1) / box.width, (rect.height - 1) / box.height)
            ctx.translateBy(x: rect.midX - box.midX * scale, y: rect.midY - box.midY * scale)
            ctx.scaleBy(x: scale, y: scale)
            ctx.addPath(path)
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillPath()
            ctx.setBlendMode(.clear)
            let r: CGFloat = 3.6
            ctx.fillEllipse(in: CGRect(x: eye.x - r, y: eye.y - r, width: 2 * r, height: 2 * r))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "DuckBar"
        return image
    }
}
