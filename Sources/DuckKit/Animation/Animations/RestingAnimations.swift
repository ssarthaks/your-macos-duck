import CoreGraphics

/// Lowers its body, folds its legs, sits a while, then stands back up.
public final class SitAnimation: DuckAnimation {
    let duration: Double
    private enum Stage { case down, sitting, up, done }
    private var stage = Stage.down
    private var stageTime: Double = 0
    private var crouch: CGFloat = 0
    private var upFrom: CGFloat = 1
    private var head = HeadMotion()
    private var glanceTimer: Double = 2
    private var fluffTime: Double = -1
    private var nextFluff: Double = 6
    private var drowsy = Spring()
    private var drowsyRemaining: Double = 0
    private var nextDrowsy: Double = 5

    public init(duration: Double) {
        self.duration = duration
        super.init(name: "sit")
        head.smoothTime = 0.5
    }

    public override var isFinished: Bool { stage == .done }
    public override var allowsAttention: Bool { stage == .sitting }
    public override var frameRate: Float { stage == .sitting ? 15 : 30 }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        stageTime += dt
        var p = DuckPose.neutral
        switch stage {
        case .down:
            let tau = CGFloat(stageTime / 0.9)
            crouch = Ease.inOutSine(tau)
            p.bodyTilt = 0.09 * Ease.bump(tau)
            p.neck.y = -2 * Ease.bump(tau)
            p.wingAngle = 0.05 * Ease.bump(tau)
            if finishRequested { startUp() } else if tau >= 1 { stage = .sitting; stageTime = 0 }
        case .sitting:
            crouch = 1
            glanceTimer -= dt
            if glanceTimer <= 0 {
                glanceTimer = world.rng.double(in: 2...5)
                head.target = world.rng.chance(0.4) ? .forward : HeadMotion.randomGlance(&world.rng, amplitude: 0.7)
            }
            nextFluff -= dt
            if nextFluff <= 0 { nextFluff = world.rng.double(in: 7...14); fluffTime = 0 }
            if fluffTime >= 0 {
                fluffTime += dt
                let tau = CGFloat(fluffTime / 0.7)
                if tau >= 1 { fluffTime = -1 } else {
                    p.squash += 0.08 * Ease.bump(tau)
                    p.tailWag = sin(tau * .pi * 6) * 0.4 * (1 - tau)
                    p.wingAngle += 0.12 * Ease.bump(tau)
                }
            }
            nextDrowsy -= dt
            if nextDrowsy <= 0 {
                nextDrowsy = world.rng.double(in: 6...12)
                if world.rng.chance(0.35) { drowsyRemaining = world.rng.double(in: 2...4) }
            }
            drowsyRemaining -= dt
            if stageTime >= duration || finishRequested { startUp() }
        case .up:
            let tau = CGFloat(stageTime / 0.75)
            crouch = upFrom * (1 - Ease.inOutSine(tau))
            p.bodyTilt = 0.1 * Ease.bump(tau)
            p.wingAngle = 0.08 * Ease.bump(tau)
            if tau >= 1 { stage = .done }
        case .done:
            crouch = 0
        }
        if stage != .sitting { head.target = .forward }
        head.update(dt: dt)
        drowsy.update(toward: drowsyRemaining > 0 ? 1 : 0, dt: dt, smoothTime: 0.5)
        p.crouch = crouch
        p.nearLeg.x = 1.5 * crouch
        p.farLeg.x = 1.5 * crouch
        p.eyeOpen = 1 - 0.45 * drowsy.value
        head.apply(to: &p)
        return p
    }

    private func startUp() {
        guard stage != .up, stage != .done else { return }
        upFrom = crouch
        stage = .up
        stageTime = 0
        drowsyRemaining = 0
    }
}

/// Settles down, closes its eyes and sleeps, occasionally changing position. Wakes with a stretch.
public final class SleepAnimation: DuckAnimation {
    let duration: Double
    private enum Stage { case settle, sleeping, waking, done }
    private var stage = Stage.settle
    private var stageTime: Double = 0
    private var spring = PoseSpring()
    private var tucked = false
    private var nextShift: Double = 20
    private var shuffleTime: Double = -1
    private var wakeFrom = DuckPose.neutral
    private var lastPose = DuckPose.neutral

    static let chestPose = DuckPose.neutral.with {
        $0.crouch = 1; $0.neck = CGPoint(x: -3, y: -8); $0.headTilt = 0.4; $0.headYaw = 0.15
        $0.eyeOpen = 0; $0.sleepiness = 1; $0.breath = 1.7
        $0.nearLeg.x = 1.5; $0.farLeg.x = 1.5
    }
    static let tuckedPose = DuckPose.neutral.with {
        $0.crouch = 1; $0.neck = CGPoint(x: -14, y: -9); $0.headTilt = 0.3; $0.headYaw = 0.92
        $0.eyeOpen = 0; $0.wingAngle = 0.06; $0.sleepiness = 1; $0.breath = 1.7
        $0.nearLeg.x = 1.5; $0.farLeg.x = 1.5
    }

    public init(duration: Double) {
        self.duration = duration
        super.init(name: "sleep")
    }

    /// True while the duck is dozing (not yet waking up).
    public var isAsleep: Bool { stage == .settle || stage == .sleeping }
    public override var isFinished: Bool { stage == .done }
    public override var allowsBlink: Bool { false }
    public override var frameRate: Float { stage == .sleeping ? 10 : 30 }

    public override func begin(world: inout DuckWorld) {
        nextShift = world.rng.double(in: 15...35)
    }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        stageTime += dt
        let t = stageTime
        var p: DuckPose
        switch stage {
        case .settle:
            let h = Ease.smooth(progress(t, 0.5, 1.2))
            p = DuckPose.neutral.interpolated(to: Self.chestPose, h)
            p.crouch = Ease.inOutSine(progress(t, 0, 0.9))
            p.eyeOpen = keyframes(t, [(0, 1), (0.5, 0.45), (0.75, 0.7), (1.1, 0.15), (1.4, 0)])
            p.sleepiness = Ease.smooth(progress(t, 1.2, 0.6))
            p.breath = lerp(1, 1.7, h)
            if finishRequested { startWaking(from: p) } else if t >= 1.8 {
                stage = .sleeping
                stageTime = 0
                spring.reset(to: p)
            }
        case .sleeping:
            nextShift -= dt
            if nextShift <= 0 {
                tucked.toggle()
                nextShift = world.rng.double(in: 18...40)
                shuffleTime = 0
            }
            p = spring.update(toward: tucked ? Self.tuckedPose : Self.chestPose, dt: dt, smoothTime: 0.9)
            if shuffleTime >= 0 {
                shuffleTime += dt
                let tau = CGFloat(shuffleTime / 0.9)
                if tau >= 1 { shuffleTime = -1 } else {
                    p.squash += 0.06 * Ease.bump(tau)
                    p.tailWag += sin(tau * .pi * 5) * 0.3 * (1 - tau)
                }
            }
            if t >= duration || finishRequested { startWaking(from: p) }
        case .waking:
            let h = Ease.smooth(progress(t, 0.3, 0.8))
            p = wakeFrom.interpolated(to: DuckPose.neutral.with { $0.crouch = 1 }, h)
            p.eyeOpen = keyframes(t, [(0, 0), (0.3, 0.5), (0.45, 0.1), (0.8, 1)])
            p.sleepiness = wakeFrom.sleepiness * (1 - Ease.smooth(progress(t, 0, 0.6)))
            p.breath = lerp(1.7, 1, h)
            p.crouch = wakeFrom.crouch * (1 - Ease.inOutSine(progress(t, 0.9, 0.6)))
            // Big stretch and yawn.
            let s = Ease.bump(progress(t, 1.5, 0.9))
            p.neck.y += 5 * s
            p.headTilt -= 0.35 * s
            p.beakOpen = 0.9 * s
            p.wingAngle += 0.9 * s
            p.bodyTilt -= 0.1 * s
            p.squash -= 0.08 * s
            p.eyeOpen *= 1 - s
            // Little shake to finish.
            let k = progress(t, 2.4, 0.4)
            if k > 0, k < 1 {
                p.shiftX = sin(k * 40) * 1.0 * (1 - k)
                p.tailWag = sin(k * 50) * 0.4 * (1 - k)
            }
            if t >= 2.8 { stage = .done }
        case .done:
            p = .neutral
        }
        lastPose = p
        return p
    }

    private func startWaking(from pose: DuckPose) {
        wakeFrom = pose
        stage = .waking
        stageTime = 0
    }
}

/// Uses its beak to clean its feathers: the wing first, then the chest, then a little shake.
public final class PreenAnimation: DuckAnimation {
    private enum Stage: Int { case reach, back, move, chest, back2, shake, done }
    private var stage = Stage.reach
    private var stageTime: Double = 0
    private var durations: [Stage: Double] = [:]
    private var spring = PoseSpring()

    static let backPose = DuckPose.neutral.with {
        $0.neck = CGPoint(x: -11, y: -9); $0.headYaw = 0.88; $0.headTilt = 0.55; $0.wingAngle = 0.22; $0.bodyTilt = -0.04
    }
    static let chestPose = DuckPose.neutral.with {
        $0.neck = CGPoint(x: 3, y: -12); $0.headYaw = 0.25; $0.headTilt = 0.95; $0.bodyTilt = 0.06
    }

    public init() { super.init(name: "preen") }

    public override var isFinished: Bool { stage == .done }
    public override var frameRate: Float { 24 }

    public override func begin(world: inout DuckWorld) {
        durations = [
            .reach: 0.6, .back: world.rng.double(in: 1.8...2.6), .move: 0.5,
            .chest: world.rng.double(in: 1.0...1.6), .back2: 0.6, .shake: 0.55, .done: 0,
        ]
    }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        stageTime += dt
        if finishRequested, stage.rawValue < Stage.back2.rawValue { advance(to: .back2) }
        if stageTime >= durations[stage, default: 0], stage != .done {
            advance(to: Stage(rawValue: stage.rawValue + 1) ?? .done)
        }

        let target: DuckPose
        switch stage {
        case .reach, .back: target = Self.backPose
        case .move, .chest: target = Self.chestPose
        default: target = .neutral
        }
        var p = spring.update(toward: target, dt: dt, smoothTime: 0.2)
        let t = elapsed
        if stage == .back || stage == .chest {
            p.neck.x += sin(t * 16) * 1.0
            p.neck.y -= abs(sin(t * 8)) * 1.0
            p.beakOpen = 0.35 * max(0, sin(t * 16))
            if stage == .back { p.neck.x += sin(t * 1.6) * 2.5 }
        }
        if stage == .shake {
            let k = CGFloat(stageTime / durations[.shake, default: 0.55])
            p.shiftX = sin(k * 45) * 1.0 * (1 - k)
            p.squash += 0.05 * sin(k * 30) * (1 - k)
            p.wingAngle += 0.25 * Ease.bump(k)
            p.tailWag = sin(k * 50) * 0.4 * (1 - k)
        }
        return p
    }

    private func advance(to next: Stage) {
        stage = next
        stageTime = 0
    }
}
