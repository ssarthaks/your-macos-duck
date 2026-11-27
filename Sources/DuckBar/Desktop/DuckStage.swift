import AppKit
import Combine
import DuckKit
import QuartzCore

/// Owns the desktop panel, drives the duck with a display link, maps mouse input to the duck,
/// and keeps it on screen across display changes.
@MainActor
final class DuckStage: NSObject {
    let prefs: Preferences
    let controller: DuckController
    var onDuckEvent: ((DuckEvent) -> Void)?
    var onOpenSettings: (() -> Void)?

    private let panel: DuckPanel
    private let view: DuckView
    private var displayLink: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private var currentFrameRate: Float = 0
    /// Set DUCKBAR_DEBUG=1 to log the effective frame rate.
    private let debugFrames = ProcessInfo.processInfo.environment["DUCKBAR_DEBUG"] != nil
    private var debugFrameCount = 0
    private var debugWindowStart: CFTimeInterval = 0
    private var cancellables = Set<AnyCancellable>()
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var appliedSnapshot: Snapshot?

    // Visibility state.
    private(set) var isUserVisible = true
    private(set) var isFullScreenHidden = false
    private var isSystemInactive = false
    private var isOccluded = false

    // Mouse state.
    private var isMouseDown = false
    private var didDrag = false
    private var dragStartMouse = CGPoint.zero
    private var dragStartPosition = CGPoint.zero
    private var lastDragSample: (point: CGPoint, time: TimeInterval) = (.zero, 0)
    private var dragVelocity = CGVector.zero
    private var hovering = false

    private struct CanvasMetrics {
        let canvasUnits: CGSize
        let groundAnchor: CGPoint
        let halfWidthUnits: CGFloat
        let heightUnits: CGFloat
    }

    private var metrics: CanvasMetrics { Self.metrics(for: prefs.duckStyle) }

    private static func metrics(for style: DuckStyle) -> CanvasMetrics {
        switch style {
        case .shubaGif:
            CanvasMetrics(
                canvasUnits: GifDuckRenderer.canvasUnits,
                groundAnchor: GifDuckRenderer.groundAnchor,
                halfWidthUnits: GifDuckRenderer.halfWidthUnits,
                heightUnits: GifDuckRenderer.heightUnits
            )
        case .classicVector:
            CanvasMetrics(
                canvasUnits: DuckRenderer.canvasUnits,
                groundAnchor: DuckRenderer.groundAnchor,
                halfWidthUnits: DuckRenderer.halfWidthUnits,
                heightUnits: DuckRenderer.heightUnits
            )
        case .white3D:
            CanvasMetrics(
                canvasUnits: Duck3DScene.canvasUnits,
                groundAnchor: Duck3DScene.groundAnchor,
                halfWidthUnits: Duck3DScene.halfWidthUnits,
                heightUnits: Duck3DScene.heightUnits
            )
        }
    }

    private static func verticalBounds(for vf: CGRect, positioning: ScreenPositioning, ppu: CGFloat,
                                       metrics m: CanvasMetrics) -> (minY: CGFloat, maxY: CGFloat, groundY: CGFloat?) {
        let topY = max(vf.minY, vf.maxY - m.heightUnits * ppu)
        switch positioning {
        case .free:
            return (vf.minY, topY, nil)
        case .top:
            return (topY, topY, topY)
        case .bottom:
            return (vf.minY, topY, vf.minY)
        }
    }

    /// Preferences that require work when they change.
    private struct Snapshot: Equatable {
        var duckStyle: DuckStyle
        var duckSize: Double
        var positioning: ScreenPositioning
        var display: DisplayPreference
        var alwaysOnTop: Bool
        var hideInFullScreen: Bool
        var monitorsNeeded: Bool
        var config: DuckConfig
    }

    init(prefs: Preferences) {
        self.prefs = prefs
        let ppu = prefs.pointsPerUnit
        let start = Self.initialPosition(prefs: prefs)
        controller = DuckController(position: start.point, minX: start.point.x, maxX: start.point.x,
                                    groundY: nil, pointsPerUnit: ppu, config: prefs.duckConfig)
        controller.setFacing(start.facing)
        panel = DuckPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        view = DuckView(frame: .zero)
        super.init()

        controller.userIdleSeconds = {
            let anyInput = CGEventType(rawValue: UInt32.max) ?? .mouseMoved
            return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        }
        controller.onEvent = { [weak self] event in self?.handle(event) }

        configurePanel()
        view.stage = self
        view.duckStyle = prefs.duckStyle
        panel.contentView = view
        refreshBounds(snap: true)
        view.renderState = controller.renderState
        appliedSnapshot = snapshot()
        applyMonitors()

        NotificationCenter.default.addObserver(self, selector: #selector(occlusionChanged),
                                               name: NSWindow.didChangeOcclusionStateNotification, object: panel)
        prefs.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.applyPreferences() }
            .store(in: &cancellables)
    }

    // MARK: - Public controls

    var isPaused: Bool { controller.isPaused }
    var isAsleep: Bool { controller.isAsleep }

    func show() {
        isUserVisible = true
        updateVisibility()
    }

    func hide() {
        isUserVisible = false
        updateVisibility()
    }

    func setPaused(_ paused: Bool) {
        controller.setPaused(paused)
        startTickingIfNeeded()
    }

    func perform(_ request: DuckRequest) {
        controller.perform(request)
        startTickingIfNeeded()
    }

    /// Launches the duck across the screen with a playful velocity.
    func flingRandomly() {
        let sign: CGFloat = Bool.random() ? 1 : -1
        let vx = sign * CGFloat.random(in: 700...1450)
        let vy = CGFloat.random(in: 550...1150)
        perform(.fling(velocity: CGVector(dx: vx, dy: vy)))
    }

    /// Walks to a nearby point on the current screen and pecks at a virtual snack.
    func feedNearby() {
        if prefs.stayInPlace {
            perform(.feed(atX: controller.world.position.x))
            return
        }
        guard let vf = screenForDuck()?.visibleFrame else {
            perform(.wander)
            return
        }
        let ppu = prefs.pointsPerUnit
        let margin = metrics.halfWidthUnits * ppu
        let tx = clamp(CGFloat.random(in: (vf.minX + margin)...max(vf.minX + margin, vf.maxX - margin)),
                       vf.minX + margin, max(vf.minX + margin, vf.maxX - margin))
        let ty = clamp(CGFloat.random(in: vf.minY...max(vf.minY, vf.maxY - metrics.heightUnits * ppu)),
                       vf.minY, max(vf.minY, vf.maxY - metrics.heightUnits * ppu))
        perform(.feedAt(CGPoint(x: tx, y: ty)))
    }

    func resetPosition() {
        let screen = NSScreen.screens.first ?? NSScreen.main
        guard let vf = screen?.visibleFrame else { return }
        let ppu = prefs.pointsPerUnit
        let m = metrics
        let y: CGFloat
        switch prefs.positioning {
        case .free: y = vf.minY + min(vf.height * 0.25, 180)
        case .top: y = max(vf.minY, vf.maxY - m.heightUnits * ppu)
        case .bottom: y = vf.minY
        }
        controller.place(at: CGPoint(x: vf.maxX - 160 * ppu, y: y))
        controller.setFacing(-1)
        refreshBounds(snap: true)
        savePosition()
        startTickingIfNeeded()
    }

    func savePosition() {
        let w = controller.world
        prefs.savedPosition = SavedPosition(x: w.position.x, y: w.position.y, facing: w.facing)
    }

    func setSystemInactive(_ inactive: Bool) {
        guard inactive != isSystemInactive else { return }
        isSystemInactive = inactive
        if inactive { stopTicking() } else { startTickingIfNeeded() }
    }

    func setFullScreenHidden(_ hidden: Bool) {
        guard hidden != isFullScreenHidden else { return }
        isFullScreenHidden = hidden
        updateVisibility()
    }

    /// The display the duck currently lives on.
    var screen: NSScreen? { screenForDuck() }

    /// Re-validates position after display configuration changes or wake from sleep.
    func screensChanged() {
        refreshBounds(snap: true)
        startTickingIfNeeded()
    }

    // MARK: - Panel

    private func configurePanel() {
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovable = false
        panel.animationBehavior = .none
        panel.ignoresMouseEvents = true
        panel.acceptsMouseMovedEvents = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.isExcludedFromWindowsMenu = true
        panel.title = "DuckBar"
        applyLevel()
    }

    private func applyLevel() {
        panel.level = prefs.alwaysOnTop
            ? .floating
            : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        var behavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        if !prefs.hideInFullScreen { behavior.insert(.fullScreenAuxiliary) }
        panel.collectionBehavior = behavior
    }

    private func updateVisibility() {
        if isUserVisible && !isFullScreenHidden {
            syncWindowFrame()
            panel.orderFrontRegardless()
            startTickingIfNeeded()
        } else {
            stopTicking()
            panel.orderOut(nil)
        }
    }

    // MARK: - Geometry

    private static func initialPosition(prefs: Preferences) -> (point: CGPoint, facing: CGFloat) {
        if let saved = prefs.savedPosition {
            let p = CGPoint(x: saved.x, y: saved.y)
            if NSScreen.screens.contains(where: { $0.frame.insetBy(dx: -1, dy: -1).contains(CGPoint(x: p.x, y: p.y + 1)) }) {
                return (p, saved.facing < 0 ? -1 : 1)
            }
        }
        let vf = (NSScreen.screens.first ?? NSScreen.main)?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let m = metrics(for: prefs.duckStyle)
        let y: CGFloat
        switch prefs.positioning {
        case .free: y = vf.minY + min(vf.height * 0.25, 160)
        case .top: y = max(vf.minY, vf.maxY - m.heightUnits * prefs.pointsPerUnit)
        case .bottom: y = vf.minY
        }
        return (CGPoint(x: vf.maxX - 160 * prefs.pointsPerUnit, y: y), -1)
    }

    private var allowedScreens: [NSScreen] {
        let screens = NSScreen.screens
        if prefs.display == .main, let first = screens.first { return [first] }
        return screens
    }

    private func screenForDuck() -> NSScreen? {
        let p = controller.world.position
        let probe = CGPoint(x: p.x, y: p.y + 1)
        let screens = allowedScreens
        if let hit = screens.first(where: { $0.frame.contains(probe) }) { return hit }
        return screens.min { distance(from: probe, to: $0.frame) < distance(from: probe, to: $1.frame) }
    }

    private func distance(from p: CGPoint, to rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - p.x, 0, p.x - rect.maxX)
        let dy = max(rect.minY - p.y, 0, p.y - rect.maxY)
        return hypot(dx, dy)
    }

    /// Updates walking bounds for the duck's display; with `snap`, moves the duck back on screen.
    private func refreshBounds(snap: Bool) {
        guard let screen = screenForDuck() else { return }
        let vf = screen.visibleFrame
        let ppu = prefs.pointsPerUnit
        let m = metrics
        let margin = m.halfWidthUnits * ppu
        let minX = vf.minX + margin
        let maxX = max(minX, vf.maxX - margin)
        let vb = Self.verticalBounds(for: vf, positioning: prefs.positioning, ppu: ppu, metrics: m)
        controller.setBounds(minX: minX, maxX: maxX, minY: vb.minY, maxY: vb.maxY, groundY: vb.groundY)
        if snap, !controller.isDragging {
            var p = controller.world.position
            p.x = clamp(p.x, minX, maxX)
            p.y = clamp(p.y, vb.minY, vb.maxY)
            controller.place(at: p)
            if prefs.positioning == .bottom { controller.fallToGround() }
        }
        syncWindowFrame()
    }

    private func syncWindowFrame() {
        let ppu = prefs.pointsPerUnit
        let m = metrics
        let size = CGSize(width: m.canvasUnits.width * ppu, height: m.canvasUnits.height * ppu)
        let p = controller.world.position
        let depthScale: CGFloat
        if prefs.positioning == .free {
            let vSpan = max(controller.world.maxY - controller.world.minY, 1)
            let yNorm = clamp01((p.y - controller.world.minY) / vSpan)
            depthScale = lerp(1.12, 0.76, yNorm)
        } else {
            depthScale = 1.0
        }
        let backing = panel.backingScaleFactor > 0 ? panel.backingScaleFactor : 2
        let origin = CGPoint(
            x: ((p.x - m.groundAnchor.x * ppu) * backing).rounded() / backing,
            y: ((p.y - m.groundAnchor.y * ppu) * backing).rounded() / backing
        )
        let frame = CGRect(origin: origin, size: size)
        view.scale = ppu
        view.depthScale = depthScale
        view.duckStyle = prefs.duckStyle
        if panel.frame.size != size {
            panel.setFrame(frame, display: false)
            view.frame = CGRect(origin: .zero, size: size)
            view.needsDisplay = true
        } else if panel.frame.origin != origin {
            panel.setFrameOrigin(origin)
        }
    }

    // MARK: - Ticking

    private var canTick: Bool { isUserVisible && !isFullScreenHidden && !isSystemInactive && !isOccluded }

    private var desiredFrameRate: Float {
        if prefs.duckStyle == .shubaGif, !controller.isSettled {
            return controller.currentAnimationName == "sleep" ? 15 : 60
        }
        return controller.preferredFrameRate
    }

    private func startTickingIfNeeded() {
        guard canTick else { return }
        if displayLink == nil {
            let link = view.displayLink(target: self, selector: #selector(step(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
        if displayLink?.isPaused == true || lastTimestamp == nil {
            lastTimestamp = nil
            displayLink?.isPaused = false
        }
    }

    private func stopTicking() {
        displayLink?.isPaused = true
        lastTimestamp = nil
    }

    @objc private func step(_ link: CADisplayLink) {
        let now = link.timestamp
        let targetFPS = desiredFrameRate
        if targetFPS < 55 {
            // The display link treats the preferred rate as a hint; skip early vsyncs so calm
            // states really run at their lower frame rate.
            let budget = 1.0 / Double(max(targetFPS, 1))
            if let last = lastTimestamp, now - last < budget * 0.9 { return }
        }
        let dt = lastTimestamp.map { now - $0 } ?? 1.0 / 60
        lastTimestamp = now
        if debugFrames {
            debugFrameCount += 1
            if now - debugWindowStart >= 5 {
                let line = String(format: "DuckBar: %.1f fps (requested %.0f) %@\n", Double(debugFrameCount) / (now - debugWindowStart),
                                  currentFrameRate, controller.currentAnimationName)
                FileHandle.standardError.write(Data(line.utf8))
                debugFrameCount = 0
                debugWindowStart = now
            }
        }

        controller.tick(dt: dt)
        if prefs.duckStyle == .shubaGif {
            let rate = GifDuckRenderer.playbackRate(for: controller.currentAnimationName)
            view.gifPhase += min(dt, 0.1) * rate * prefs.animationSpeed
        }
        syncWindowFrame()
        view.renderState = controller.renderState
        view.applyFrame()
        if !isMouseDown { updateHover(at: NSEvent.mouseLocation) }

        let fps = desiredFrameRate
        if fps != currentFrameRate {
            currentFrameRate = fps
            let minFPS: Float = fps >= 55 ? 60 : min(fps, 15)
            link.preferredFrameRateRange = CAFrameRateRange(minimum: minFPS, maximum: fps, preferred: fps)
        }
        if controller.isSettled { stopTicking() }
    }

    @objc private func occlusionChanged(_ note: Notification) {
        let occluded = !panel.occlusionState.contains(.visible)
        guard occluded != isOccluded else { return }
        isOccluded = occluded
        if occluded { stopTicking() } else { startTickingIfNeeded() }
    }

    // MARK: - Events from the duck

    private func handle(_ event: DuckEvent) {
        switch event {
        case .positionCommitted:
            savePosition()
        default:
            onDuckEvent?(event)
        }
    }

    // MARK: - Mouse

    private func applyMonitors() {
        let needed = prefs.mouseInteraction || prefs.cursorReactions
        if needed, globalMonitor == nil {
            globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
                MainActor.assumeIsolated { self?.cursorMoved() }
            }
            localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in
                MainActor.assumeIsolated { self?.cursorMoved() }
                return event
            }
        } else if !needed {
            if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
            if let localMonitor { NSEvent.removeMonitor(localMonitor) }
            globalMonitor = nil
            localMonitor = nil
            panel.ignoresMouseEvents = true
            if hovering { hovering = false; controller.setHovering(false) }
            controller.updateCursor(nil)
        }
    }

    private func cursorMoved() {
        let p = NSEvent.mouseLocation
        if prefs.cursorReactions { controller.updateCursor(p) }
        updateHover(at: p)
        if prefs.cursorReactions, !controller.isPaused { startTickingIfNeeded() }
    }

    private func updateHover(at global: CGPoint) {
        let local = CGPoint(x: global.x - panel.frame.minX, y: global.y - panel.frame.minY)
        let inside = panel.isVisible && view.containsDuck(local)
        let interactive = prefs.mouseInteraction && (inside || isMouseDown)
        if panel.ignoresMouseEvents == interactive { panel.ignoresMouseEvents = !interactive }
        let hover = inside && prefs.cursorReactions
        if hover != hovering {
            hovering = hover
            controller.setHovering(hover)
        }
    }

    func mouseDown(_ event: NSEvent) {
        guard prefs.mouseInteraction else { return }
        isMouseDown = true
        didDrag = false
        dragStartMouse = NSEvent.mouseLocation
        dragStartPosition = controller.world.position
        lastDragSample = (dragStartMouse, event.timestamp)
        dragVelocity = .zero
    }

    func mouseDragged(_ event: NSEvent) {
        guard isMouseDown else { return }
        let m = NSEvent.mouseLocation
        if !didDrag {
            guard hypot(m.x - dragStartMouse.x, m.y - dragStartMouse.y) > 3 else { return }
            didDrag = true
            controller.beginDrag()
            startTickingIfNeeded()
        }
        let dt = max(event.timestamp - lastDragSample.time, 1.0 / 240)
        let instant = CGVector(dx: (m.x - lastDragSample.point.x) / dt, dy: (m.y - lastDragSample.point.y) / dt)
        dragVelocity = CGVector(dx: dragVelocity.dx * 0.55 + instant.dx * 0.45, dy: dragVelocity.dy * 0.55 + instant.dy * 0.45)
        lastDragSample = (m, event.timestamp)

        let target = CGPoint(x: dragStartPosition.x + m.x - dragStartMouse.x, y: dragStartPosition.y + m.y - dragStartMouse.y)
        controller.drag(to: clampToScreens(target), velocity: dragVelocity)
        syncWindowFrame()
    }

    func mouseUp(_ event: NSEvent) {
        guard isMouseDown else { return }
        isMouseDown = false
        if didDrag {
            didDrag = false
            // If the user held the duck still before releasing, drop gently instead of throwing.
            let stale = (event.timestamp - lastDragSample.time) > 0.09
            let releaseVelocity = stale ? CGVector.zero : dragVelocity
            prepareDrop()
            controller.endDrag(velocity: releaseVelocity)
            startTickingIfNeeded()
        } else if !controller.isPaused {
            controller.perform(event.clickCount >= 2 ? .special : .react)
            startTickingIfNeeded()
        }
    }

    func rightMouseDown(_ event: NSEvent, in sourceView: NSView) {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let canAct = !controller.isPaused
        let fling = NSMenuItem(title: "Fling Duck!", action: #selector(contextFling), keyEquivalent: "")
        let dance = NSMenuItem(title: "Make Duck Dance", action: #selector(contextDance), keyEquivalent: "")
        let wander = NSMenuItem(title: "Let Duck Wander", action: #selector(contextWander), keyEquivalent: "")
        let sleep = NSMenuItem(title: isAsleep ? "Wake Duck Up" : "Make Duck Sleep", action: #selector(contextSleep), keyEquivalent: "")

        let actions: [(NSMenuItem, Bool)] = [
            (fling, canAct),
            (dance, canAct),
            (wander, canAct && !prefs.stayInPlace),
        ]
        var actionEntries = actions
        if prefs.duckStyle != .shubaGif {
            let feed = NSMenuItem(title: "Drop a Snack", action: #selector(contextFeed), keyEquivalent: "")
            actionEntries.append((feed, canAct))
        }
        actionEntries.append((sleep, canAct && (isAsleep || !prefs.stayAwake)))

        for (item, enabled) in actionEntries {
            item.target = self
            item.isEnabled = enabled
            menu.addItem(item)
        }

        menu.addItem(.separator())
        let stayInPlace = NSMenuItem(title: "Stay in Place (Don't Roam)", action: #selector(contextToggleStayInPlace), keyEquivalent: "")
        stayInPlace.target = self
        stayInPlace.state = prefs.stayInPlace ? .on : .off
        menu.addItem(stayInPlace)

        let stayAwake = NSMenuItem(title: "Keep Duck Awake (Don't Sleep)", action: #selector(contextToggleStayAwake), keyEquivalent: "")
        stayAwake.target = self
        stayAwake.state = prefs.stayAwake ? .on : .off
        menu.addItem(stayAwake)

        menu.addItem(.separator())
        let switchDuck = NSMenuItem(title: "Switch Duck", action: nil, keyEquivalent: "")
        let switchMenu = NSMenu()
        for style in DuckStyle.allCases {
            let option = NSMenuItem(title: "\(style.displayName) (\(style.badgeText))", action: #selector(contextChooseStyle(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = style.rawValue
            option.state = style == prefs.duckStyle ? .on : .off
            switchMenu.addItem(option)
        }
        switchDuck.submenu = switchMenu
        menu.addItem(switchDuck)

        let sizeMenuItem = NSMenuItem(title: "Duck Size", action: nil, keyEquivalent: "")
        let sizeMenu = NSMenu()
        for preset in DuckSizePreset.allCases {
            let option = NSMenuItem(title: preset.menuTitle, action: #selector(contextChooseSize(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = preset.rawValue
            option.state = abs(preset.rawValue - prefs.duckSize) < 0.5 ? .on : .off
            sizeMenu.addItem(option)
        }
        sizeMenuItem.submenu = sizeMenu
        menu.addItem(sizeMenuItem)

        let screenArea = NSMenuItem(title: "Screen Area", action: nil, keyEquivalent: "")
        let areaMenu = NSMenu()
        for mode in ScreenPositioning.allCases {
            let option = NSMenuItem(title: mode.title, action: #selector(contextChoosePositioning(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = mode.rawValue
            option.state = mode == prefs.positioning ? .on : .off
            areaMenu.addItem(option)
        }
        screenArea.submenu = areaMenu
        menu.addItem(screenArea)

        let settings = NSMenuItem(title: "Duck Settings…", action: #selector(contextSettings), keyEquivalent: "")
        settings.target = self
        menu.addItem(settings)

        let hideItem = NSMenuItem(title: "Hide Duck", action: #selector(contextHide), keyEquivalent: "")
        hideItem.target = self
        menu.addItem(hideItem)

        NSMenu.popUpContextMenu(menu, with: event, for: sourceView)
    }

    @objc private func contextFling() { flingRandomly() }
    @objc private func contextDance() { perform(.dance) }
    @objc private func contextWander() { perform(.wander) }
    @objc private func contextFeed() { feedNearby() }
    @objc private func contextSleep() { perform(isAsleep ? .wake : .sleep) }
    @objc private func contextToggleStayInPlace() { prefs.stayInPlace.toggle() }
    @objc private func contextToggleStayAwake() { prefs.stayAwake.toggle() }
    @objc private func contextChooseStyle(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let style = DuckStyle(rawValue: raw) else { return }
        prefs.duckStyle = style
    }
    @objc private func contextChooseSize(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? Double else { return }
        prefs.duckSize = value
    }
    @objc private func contextChoosePositioning(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = ScreenPositioning(rawValue: raw) else { return }
        prefs.positioning = mode
    }
    @objc private func contextSettings() { onOpenSettings?() }
    @objc private func contextHide() { hide() }

    /// Keeps a dragged duck on one of the allowed displays.
    private func clampToScreens(_ p: CGPoint) -> CGPoint {
        let screens = allowedScreens
        let probe = CGPoint(x: p.x, y: p.y + 1)
        if screens.contains(where: { $0.frame.contains(probe) }) { return p }
        guard let nearest = screens.min(by: { distance(from: probe, to: $0.frame) < distance(from: probe, to: $1.frame) }) else { return p }
        let f = nearest.frame
        return CGPoint(x: clamp(p.x, f.minX, f.maxX - 1), y: clamp(p.y, f.minY, f.maxY - 2))
    }

    /// Before landing/throwing: pick the display under the duck, clamp inside usable area,
    /// and update bounds while preserving dragVelocity for throwing.
    private func prepareDrop() {
        guard let screen = screenForDuck() else { return }
        let vf = screen.visibleFrame
        let ppu = prefs.pointsPerUnit
        let m = metrics
        let margin = m.halfWidthUnits * ppu
        let minX = vf.minX + margin
        let maxX = max(minX, vf.maxX - margin)
        let vb = Self.verticalBounds(for: vf, positioning: prefs.positioning, ppu: ppu, metrics: m)
        var p = controller.world.position
        p.x = clamp(p.x, minX, maxX)
        p.y = clamp(p.y, vb.minY, vb.maxY)
        controller.drag(to: p, velocity: dragVelocity)
        controller.setBounds(minX: minX, maxX: maxX, minY: vb.minY, maxY: vb.maxY, groundY: vb.groundY)
        syncWindowFrame()
    }

    // MARK: - Preferences

    private func snapshot() -> Snapshot {
        Snapshot(duckStyle: prefs.duckStyle, duckSize: prefs.duckSize, positioning: prefs.positioning,
                 display: prefs.display, alwaysOnTop: prefs.alwaysOnTop, hideInFullScreen: prefs.hideInFullScreen,
                 monitorsNeeded: prefs.mouseInteraction || prefs.cursorReactions, config: prefs.duckConfig)
    }

    private func applyPreferences() {
        let new = snapshot()
        guard let old = appliedSnapshot, old != new else { return }
        appliedSnapshot = new

        if old.config != new.config { controller.config = new.config }
        if old.alwaysOnTop != new.alwaysOnTop || old.hideInFullScreen != new.hideInFullScreen { applyLevel() }
        if old.monitorsNeeded != new.monitorsNeeded || !prefs.cursorReactions { applyMonitors() }
        if !prefs.cursorReactions { controller.updateCursor(nil); controller.setHovering(false); hovering = false }
        if old.duckSize != new.duckSize {
            controller.setPointsPerUnit(prefs.pointsPerUnit)
            refreshBounds(snap: true)
        } else if old.duckStyle != new.duckStyle || old.positioning != new.positioning || old.display != new.display {
            view.duckStyle = new.duckStyle
            refreshBounds(snap: true)
        }
        view.renderState = controller.renderState
        view.applyFrame()
        startTickingIfNeeded()
    }
}
