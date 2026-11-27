import CoreGraphics
import Foundation

/// Things the user (or the app) can ask the duck to do. Requests are queued and start only when
/// the current animation can wind down gracefully — never by cutting it off.
public enum DuckRequest: Equatable {
    case react
    case special
    case wander
    case dance
    case sleep
    case wake
    case flee(fromX: CGFloat)
    case fling(velocity: CGVector)
    /// Walk to a spot and peck at it.
    case feed(atX: CGFloat)
    /// Walk anywhere on screen to a 2D spot and peck at it.
    case feedAt(CGPoint)
}

public struct DuckConfig: Equatable {
    public var autonomous = true
    /// 0.3 (calm) … 2 (lively).
    public var activityFrequency = 1.0
    /// 0 (never) … 2 (often).
    public var walkingFrequency = 1.0
    public var animationSpeed = 1.0
    public var cursorReactions = true
    public var personality: DuckPersonality = .standard
    /// When true, the duck only keeps walking or falls asleep (no eating, sitting, or idle standing).
    public var walkOrSleepOnly = false
    /// When false, the duck stays at its current spot and will not walk or roam around the screen.
    public var allowRoaming = true
    /// When false, the duck never falls asleep on its own or via sleep requests.
    public var allowSleep = true

    public init() {}
}

/// The duck's brain: owns its world state, the animator and the behavior engine, and turns
/// time, user input and cursor movement into animation.
public final class DuckController {
    public private(set) var world: DuckWorld
    public let animator: Animator
    public private(set) var engine: BehaviorEngine
    public var config: DuckConfig {
        didSet {
            if oldValue.personality != config.personality { engine.personality = config.personality.profile }
            if oldValue.allowRoaming && !config.allowRoaming { stopRoaming() }
            if oldValue.allowSleep && !config.allowSleep { stopSleeping() }
        }
    }
    public var onEvent: ((DuckEvent) -> Void)?
    /// Seconds since the user last touched the keyboard or mouse (supplied by the host).
    public var userIdleSeconds: () -> Double = { 0 }
    public var currentHour: () -> Int = { Calendar.current.component(.hour, from: Date()) }

    public private(set) var clock: Double = 0
    public private(set) var isPaused = false
    public private(set) var isDragging = false

    private var queue: [DuckRequest] = []
    /// True while the duck is in a scheduler pause (RestAnimation) rather than doing something.
    private var resting = true
    private var fleeing = false
    private var rng: SplitMix64

    private var cursor: CGPoint?
    private var cursorMovedAt: Double = -100
    private var hovering = false
    private var attentionUntil: Double = 0
    private var nextAttentionRoll: Double = 0
    private var nextFleeAllowed: Double = 0
    private var pokeStreak = 0
    private var lastPokeAt: Double = -100

    public init(position: CGPoint, minX: CGFloat, maxX: CGFloat, minY: CGFloat = 0, maxY: CGFloat = 10_000,
                groundY: CGFloat?, pointsPerUnit: CGFloat, config: DuckConfig = DuckConfig(), seed: UInt64? = nil) {
        var root = seed.map { SplitMix64(seed: $0) } ?? SplitMix64()
        self.config = config
        self.rng = SplitMix64(seed: root.next())
        self.world = DuckWorld(position: position, minX: minX, maxX: maxX, minY: minY, maxY: maxY, groundY: groundY,
                               pointsPerUnit: pointsPerUnit, rng: SplitMix64(seed: root.next()))
        self.animator = Animator(initial: RestAnimation(duration: 1.5), rng: SplitMix64(seed: root.next()))
        self.engine = BehaviorEngine(personality: config.personality.profile, rng: SplitMix64(seed: root.next()))
    }

    // MARK: - State

    public var isAsleep: Bool { (animator.current as? SleepAnimation)?.isAsleep ?? false }
    public var isThrown: Bool { animator.current is ThrowAnimation }
    public var currentAnimationName: String { animator.current.name }
    public var pendingRequests: [DuckRequest] { queue }

    /// Nothing is moving and nothing will until something changes: the host can stop rendering.
    public var isSettled: Bool { isPaused && !isDragging && !isThrown && animator.isSettled }

    public var preferredFrameRate: Float {
        if isDragging || isThrown { return 60 }
        let base = animator.current.frameRate
        // Head turns, cross-fades and turning around need a smoother rate than a calm pose.
        if animator.attentionTarget != nil || animator.isBlending || world.isTurning { return max(base, 30) }
        return base
    }

    public var renderState: DuckRenderState {
        DuckRenderState(pose: animator.pose, facing: world.facingScale, time: clock, animationName: currentAnimationName)
    }

    // MARK: - Frame update

    @discardableResult
    public func tick(dt rawDT: Double) -> DuckPose {
        let dt = clamp(rawDT, 0, 0.1)
        clock += dt
        let adt = dt * clamp(config.animationSpeed, 0.25, 3)
        world.advanceTurn(dt: adt)
        serviceQueue()
        updateCursorBehavior()
        let pose = animator.update(dt: adt, world: &world)
        for event in world.drainEvents() { onEvent?(event) }
        if animator.current.isFinished { advance() }
        return pose
    }

    // MARK: - Commands

    public func perform(_ request: DuckRequest) {
        guard !isDragging else { return }
        switch request {
        case .react:
            if clock - lastPokeAt < 1.2 {
                pokeStreak += 1
            } else {
                pokeStreak = 1
            }
            lastPokeAt = clock
            if pokeStreak >= 5 {
                pokeStreak = 0
                queue.removeAll()
                fleeing = false
                resting = false
                let vx = (rng.chance(0.5) ? 1.0 : -1.0) * rng.cg(in: 750...1300)
                let vy = rng.cg(in: 750...1200)
                play(ThrowAnimation(initialVelocity: CGVector(dx: vx, dy: vy)), resting: false, blend: 0.1)
                return
            }
            if animator.current is ReactAnimation {
                queue.removeAll()
                play(ReactAnimation(intensity: pokeStreak), resting: false, blend: 0.08)
                return
            }
        case .wander:
            guard config.allowRoaming else { return }
        case .sleep:
            guard config.allowSleep else { return }
        case .wake:
            guard isAsleep else { return }
        case .feed, .feedAt:
            guard !config.walkOrSleepOnly else { return }
        case .flee:
            guard config.allowRoaming else { return }
            queue.removeAll { if case .flee = $0 { return true } else { return false } }
            queue.insert(request, at: 0)
            return
        case .fling:
            queue.removeAll()
            fleeing = false
            resting = false
            start(request)
            return
        default:
            break
        }
        guard queue.count < 2, queue.last != request else { return }
        queue.append(request)
    }

    public func setPaused(_ paused: Bool) {
        guard paused != isPaused else { return }
        isPaused = paused
        queue.removeAll()
        if paused {
            animator.attentionTarget = nil
            animator.current.requestFinish()
        } else if !isDragging {
            play(RestAnimation(duration: 1.2), resting: true, blend: 0.3)
        }
    }

    // MARK: - Dragging & Throwing

    public func beginDrag() {
        guard !isDragging else { return }
        isDragging = true
        queue.removeAll()
        fleeing = false
        resting = false
        world.dragVelocity = .zero
        animator.play(HeldAnimation(), blendDuration: 0.15, world: &world)
    }

    public func drag(to position: CGPoint, velocity: CGVector) {
        guard isDragging else { return }
        world.position = position
        world.dragVelocity = velocity
    }

    public func endDrag(velocity: CGVector? = nil) {
        guard isDragging else { return }
        isDragging = false
        let throwVelocity = velocity ?? world.dragVelocity
        world.dragVelocity = .zero
        let throwThreshold: CGFloat = 140 * max(world.pointsPerUnit, 0.5)
        if hypot(throwVelocity.dx, throwVelocity.dy) >= throwThreshold {
            animator.play(ThrowAnimation(initialVelocity: throwVelocity), blendDuration: 0.08, world: &world)
        } else {
            animator.play(FallAnimation(), blendDuration: 0.12, world: &world)
        }
    }

    // MARK: - Environment

    public func setBounds(minX: CGFloat, maxX: CGFloat, minY: CGFloat = 0, maxY: CGFloat = 10_000, groundY: CGFloat?) {
        world.minX = minX
        world.maxX = max(minX, maxX)
        world.minY = minY
        world.maxY = max(minY, maxY)
        world.groundY = groundY
        if !isDragging {
            world.position.x = clamp(world.position.x, world.minX, world.maxX)
            if groundY == nil {
                world.position.y = clamp(world.position.y, world.minY, world.maxY)
            }
        }
    }

    /// Flutters down to the ground line (used when switching to "bottom of screen").
    public func fallToGround() {
        guard !isDragging, let ground = world.groundY, world.position.y > ground + 0.5 else { return }
        queue.removeAll()
        play(FallAnimation(), resting: false, blend: 0.2)
    }

    public func setPointsPerUnit(_ value: CGFloat) { world.pointsPerUnit = max(0.1, value) }

    public func place(at position: CGPoint) { world.position = position }

    public func setFacing(_ facing: CGFloat) { world.snapFacing(facing) }

    /// Latest cursor location in global points (`nil` when unknown).
    public func updateCursor(_ point: CGPoint?) {
        if let point, let old = cursor, hypot(point.x - old.x, point.y - old.y) < 0.5 { return }
        cursor = point
        cursorMovedAt = clock
    }

    public func setHovering(_ value: Bool) { hovering = value }

    // MARK: - Internals

    private func serviceQueue() {
        guard !isDragging, let next = queue.first else { return }
        let current = animator.current
        if resting || current.isFinished {
            queue.removeFirst()
            start(next)
        } else if current.isInterruptible, !current.finishRequested {
            current.requestFinish()
        }
    }

    private func advance() {
        guard !isDragging else { return }
        fleeing = false
        if !queue.isEmpty {
            start(queue.removeFirst())
        } else if isPaused {
            play(RestAnimation(duration: nil, still: true), resting: true, blend: 0.4)
        } else if config.autonomous {
            if config.walkOrSleepOnly {
                let ctx = behaviorContext()
                let lastWasSleep = currentAnimationName == "sleep"
                let wantsSleep = config.allowSleep && !lastWasSleep && (ctx.userIdleSeconds > 180 ? rng.chance(0.45) : rng.chance(0.10))
                if wantsSleep {
                    startActivity(.sleep)
                } else if !ctx.canWalk || config.walkingFrequency <= 0.01 {
                    play(IdleAnimation(duration: rng.double(in: 6...14)), resting: false, blend: 0.25)
                } else {
                    startActivity(.walk)
                }
            } else if resting {
                startActivity(engine.chooseNext(now: clock, context: behaviorContext()))
            } else {
                play(RestAnimation(duration: engine.restInterval(activityFrequency: config.activityFrequency)), resting: true)
            }
        } else {
            play(RestAnimation(duration: 8), resting: true)
        }
    }

    private func behaviorContext() -> BehaviorContext {
        BehaviorContext(
            userIdleSeconds: userIdleSeconds(),
            hour: currentHour(),
            canWalk: config.allowRoaming && world.maxX - world.minX > 40 * world.pointsPerUnit,
            canSleep: config.allowSleep,
            walkingFrequency: config.allowRoaming ? config.walkingFrequency : 0
        )
    }

    private func stopRoaming() {
        queue.removeAll {
            switch $0 {
            case .wander, .flee: return true
            default: return false
            }
        }
        fleeing = false
        if !isDragging, animator.current is WalkAnimation || currentAnimationName == "feed" {
            let fallback: DuckAnimation = config.walkOrSleepOnly
                ? IdleAnimation(duration: rng.double(in: 6...14))
                : RestAnimation(duration: 1.0)
            play(fallback, resting: !config.walkOrSleepOnly, blend: 0.25)
            world.emit(.positionCommitted)
        }
    }

    private func stopSleeping() {
        queue.removeAll { $0 == .sleep }
        if !isDragging, animator.current is SleepAnimation {
            animator.current.requestFinish()
        }
    }

    private func play(_ animation: DuckAnimation, resting: Bool, blend: Double = 0.3) {
        self.resting = resting
        animator.play(animation, blendDuration: blend, world: &world)
    }

    private func start(_ request: DuckRequest) {
        switch request {
        case .react:
            play(ReactAnimation(intensity: max(1, pokeStreak)), resting: false, blend: 0.15)
        case .special, .dance:
            engine.record(.excited, now: clock)
            play(ExcitedAnimation(special: true), resting: false, blend: 0.2)
        case .wander:
            guard config.allowRoaming else { return }
            engine.record(.walk, now: clock)
            play(makeWalk(far: true) ?? LookAroundAnimation(), resting: false)
        case .sleep:
            guard config.allowSleep else { return }
            engine.record(.sleep, now: clock)
            let scale = engine.personality.restfulDurationScale
            play(SleepAnimation(duration: rng.double(in: 120...300) * scale), resting: false, blend: 0.4)
        case .wake:
            play(RestAnimation(duration: 1.5), resting: true)
        case .flee(let fromX):
            startFlee(fromX: fromX)
        case .fling(let velocity):
            play(ThrowAnimation(initialVelocity: velocity), resting: false, blend: 0.08)
        case .feed(let x):
            engine.record(.peck, now: clock)
            guard config.allowRoaming else {
                play(PeckAnimation(count: rng.int(in: 3...5)), resting: false)
                return
            }
            let target = clamp(x, world.minX, world.maxX)
            play(SequenceAnimation(name: "feed", steps: [
                WalkAnimation(targetX: target, speedMultiplier: engine.personality.walkSpeed * 1.3),
                PeckAnimation(count: rng.int(in: 3...5)),
            ]), resting: false)
        case .feedAt(let point):
            engine.record(.peck, now: clock)
            guard config.allowRoaming else {
                play(PeckAnimation(count: rng.int(in: 3...5)), resting: false)
                return
            }
            let tx = clamp(point.x, world.minX, world.maxX)
            let ty: CGFloat? = world.groundY == nil ? clamp(point.y, world.minY, world.maxY) : nil
            play(SequenceAnimation(name: "feed", steps: [
                WalkAnimation(targetX: tx, targetY: ty, speedMultiplier: engine.personality.walkSpeed * 1.3),
                PeckAnimation(count: rng.int(in: 3...5)),
            ]), resting: false)
        }
    }

    private func startActivity(_ activity: DuckActivity) {
        let profile = engine.personality
        let animation: DuckAnimation
        switch activity {
        case .idle: animation = IdleAnimation(duration: rng.double(in: 3...7))
        case .walk: animation = makeWalk(far: false) ?? LookAroundAnimation()
        case .lookAround: animation = LookAroundAnimation()
        case .peck: animation = PeckAnimation(count: rng.int(in: 2...4))
        case .sit: animation = SitAnimation(duration: rng.double(in: 10...35) * profile.restfulDurationScale)
        case .preen: animation = PreenAnimation()
        case .jump: animation = JumpAnimation()
        case .excited: animation = ExcitedAnimation()
        case .sleep:
            animation = config.allowSleep
                ? SleepAnimation(duration: rng.double(in: 40...140) * profile.restfulDurationScale)
                : IdleAnimation(duration: rng.double(in: 3...7))
        }
        play(animation, resting: false, blend: activity == .sleep || activity == .sit ? 0.4 : 0.3)
    }

    private func room(toward dir: CGFloat) -> CGFloat {
        dir > 0 ? world.maxX - world.position.x : world.position.x - world.minX
    }

    func makeWalk(far: Bool) -> WalkAnimation? {
        guard config.allowRoaming else { return nil }
        let span = world.maxX - world.minX
        let ppu = world.pointsPerUnit
        guard span > 30 * ppu else { return nil }
        let profile = engine.personality
        let minDistance = min(span * 0.45, 80 * ppu)
        let maxDistance = far ? span : min(span, max(240 * ppu, span * 0.55) * profile.walkDistanceScale)
        var dir: CGFloat = rng.chance(0.6) ? world.facing : -world.facing
        if room(toward: dir) < minDistance { dir = -dir }
        let upper = max(minDistance, min(maxDistance, room(toward: dir)))
        let distance = far ? upper : rng.cg(in: minDistance...upper)
        let targetX = clamp(world.position.x + dir * distance, world.minX, world.maxX)

        var targetY: CGFloat? = nil
        if world.groundY == nil, world.maxY - world.minY > 40 * ppu {
            let vSpan = world.maxY - world.minY
            if far {
                targetY = rng.cg(in: world.minY...world.maxY)
            } else {
                let maxDY = min(vSpan, max(180 * ppu, vSpan * 0.55) * profile.walkDistanceScale)
                let dy = rng.cg(in: -maxDY...maxDY)
                targetY = clamp(world.position.y + dy, world.minY, world.maxY)
            }
        }

        let moveDist = hypot(targetX - world.position.x, (targetY ?? world.position.y) - world.position.y)
        guard moveDist > 10 * ppu else { return nil }

        let midFrac: CGFloat? = (!far && !config.walkOrSleepOnly && rng.chance(0.1)) ? rng.cg(in: 0.35...0.65) : nil
        let midStopX = midFrac.map { world.position.x + (targetX - world.position.x) * $0 }
        let midStopY = midFrac.flatMap { frac in targetY.map { world.position.y + ($0 - world.position.y) * frac } }
        return WalkAnimation(targetX: targetX, targetY: targetY, midStopX: midStopX, midStopY: midStopY,
                             continueAfterStop: rng.chance(0.7), speedMultiplier: profile.walkSpeed)
    }

    private func startFlee(fromX: CGFloat) {
        guard config.allowRoaming else {
            play(ReactAnimation(intensity: 1), resting: false, blend: 0.15)
            return
        }
        let ppu = world.pointsPerUnit
        let away: CGFloat = fromX <= world.position.x ? 1 : -1
        var dir = away
        if room(toward: away) < 60 * ppu { dir = -away }
        let distance = rng.cg(in: 140...280) * max(ppu, 0.7)
        let targetX = clamp(world.position.x + dir * distance, world.minX, world.maxX)
        let targetY: CGFloat? = world.groundY == nil && world.maxY - world.minY > 30
            ? clamp(world.position.y + rng.cg(in: -140...140) * max(ppu, 0.7), world.minY, world.maxY)
            : nil
        guard hypot(targetX - world.position.x, (targetY ?? world.position.y) - world.position.y) > 8 else {
            play(SitAnimation(duration: 3), resting: false, blend: 0.2)
            return
        }
        fleeing = true
        world.emit(.quack(pitch: 1.4))
        play(WalkAnimation(targetX: targetX, targetY: targetY, speedMultiplier: 2.6), resting: false, blend: 0.15)
    }

    private func updateCursorBehavior() {
        guard config.cursorReactions, !isPaused, !isDragging, !isThrown, let cursor else {
            animator.attentionTarget = nil
            return
        }
        let profile = engine.personality
        let ppu = world.pointsPerUnit
        let recentlyMoved = clock - cursorMovedAt < 0.6

        if profile.fleesFromCursor {
            let body = CGPoint(x: world.position.x, y: world.position.y + 35 * ppu)
            let distance = hypot(cursor.x - body.x, cursor.y - body.y)
            if distance < 150 * max(ppu, 0.7) + 40, recentlyMoved || hovering, clock >= nextFleeAllowed, !fleeing {
                nextFleeAllowed = clock + 2.5
                perform(.flee(fromX: cursor.x))
            }
        }

        if hovering, !profile.fleesFromCursor {
            animator.attentionTarget = (yaw: 0.5, tilt: 0.28, lift: 1.5)
            return
        }

        let head = CGPoint(x: world.position.x + world.facing * 14 * ppu, y: world.position.y + 63 * ppu)
        let dx = cursor.x - head.x
        let dy = cursor.y - head.y
        let near = hypot(dx, dy) < 380 * max(ppu, 0.6)
        if near, recentlyMoved, clock >= nextAttentionRoll {
            if rng.chance(profile.attentionChance) {
                attentionUntil = clock + rng.double(in: 1.5...3.5)
                nextAttentionRoll = attentionUntil + rng.double(in: 4...10)
            } else {
                nextAttentionRoll = clock + rng.double(in: 2...5)
            }
        }
        if near, clock < attentionUntil {
            let forward = dx * world.facing
            let elevation = atan2(dy, max(abs(dx), 1))
            let tilt = clamp(-elevation * 0.55, -0.5, 0.45)
            let yaw: CGFloat = forward >= 0 ? 0.1 + 0.25 * clamp01(1 - abs(dx) / (200 * ppu)) : 0.82
            animator.attentionTarget = (yaw: yaw, tilt: tilt, lift: 1)
        } else {
            animator.attentionTarget = nil
        }
    }
}
