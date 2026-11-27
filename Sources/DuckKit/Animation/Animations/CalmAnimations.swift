import CoreGraphics

/// Quiet standing between activities: breathing, blinking, the occasional slow glance.
/// With `still: true` it holds a perfectly neutral pose so the host can stop rendering.
public final class RestAnimation: DuckAnimation {
    let duration: Double?
    let still: Bool
    private var head = HeadMotion()
    private var glanceTimer = 2.5

    public init(duration: Double?, still: Bool = false) {
        self.duration = duration
        self.still = still
        super.init(name: still ? "still" : "rest")
        head.smoothTime = 0.45
    }

    public override var isFinished: Bool { finishRequested || (duration.map { elapsed >= $0 } ?? false) }
    public override var allowsAttention: Bool { !still }
    public override var allowsBlink: Bool { !still }
    public override var frameRate: Float { 15 }
    public override var isStill: Bool { still }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        if still { return DuckPose.neutral.with { $0.breath = 0 } }
        glanceTimer -= dt
        if glanceTimer <= 0 {
            glanceTimer = world.rng.double(in: 2.5...6)
            head.target = world.rng.chance(0.45) ? .forward : HeadMotion.randomGlance(&world.rng, amplitude: 0.6)
        }
        if let d = duration, elapsed > d - 0.6 { head.target = .forward }
        head.update(dt: dt)
        var p = DuckPose.neutral
        p.shiftX = sin(elapsed * 0.5) * 0.3
        head.apply(to: &p)
        return p
    }
}

/// Standing around: looking left and right, shifting weight, a tail wiggle, a tiny shuffle.
public final class IdleAnimation: DuckAnimation {
    let duration: Double
    private var head = HeadMotion()
    private var glanceTimer = 0.4
    private var nextFidget = 1.5
    private var wagTime: Double = -1
    private var shuffleTime: Double = -1
    private var shuffleNear = true

    public init(duration: Double) {
        self.duration = duration
        super.init(name: "idle")
        head.smoothTime = 0.2
    }

    public override var isFinished: Bool { finishRequested || elapsed >= duration }
    public override var allowsAttention: Bool { true }
    public override var frameRate: Float { 24 }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        let env = envelope(elapsed, duration: duration, fadeIn: 0.4, fadeOut: 0.6)
        glanceTimer -= dt
        if glanceTimer <= 0 {
            glanceTimer = world.rng.double(in: 0.8...2.2)
            head.target = elapsed > duration - 0.9 ? .forward : HeadMotion.randomGlance(&world.rng)
        }
        head.update(dt: dt)

        nextFidget -= dt
        if nextFidget <= 0, elapsed < duration - 0.8 {
            nextFidget = world.rng.double(in: 1.2...3)
            if world.rng.chance(0.5) {
                wagTime = 0
            } else {
                shuffleTime = 0
                shuffleNear = world.rng.chance(0.5)
            }
        }

        var p = DuckPose.neutral
        p.shiftX = sin(elapsed * 0.9) * 0.6 * env
        p.bodyTilt = sin(elapsed * 0.7) * 0.02 * env
        // Glances fade in and out with the animation so it always starts and ends facing forward.
        head.apply(to: &p, weight: env)

        if wagTime >= 0 {
            wagTime += dt
            let k = 1 - wagTime / 0.6
            if k <= 0 { wagTime = -1 } else { p.tailWag = sin(wagTime * 28) * 0.45 * k }
        }
        if shuffleTime >= 0 {
            shuffleTime += dt
            let tau = shuffleTime / 0.45
            if tau >= 1 {
                shuffleTime = -1
            } else {
                let b = Ease.bump(tau)
                let leg = LegPose(x: b * 1.2, lift: b * 2.4, toeAngle: -b * 0.25)
                if shuffleNear { p.nearLeg = leg } else { p.farLeg = leg }
                p.bob += b * 0.4
            }
        }
        return p
    }
}

/// Turns its head to look in different directions, sometimes with a curious tilt.
public final class LookAroundAnimation: DuckAnimation {
    private var head = HeadMotion()
    private var gazes: [(HeadMotion.Gaze, Double)] = []
    private var index = -1
    private var holdRemaining: Double = 0.15
    private var turnAt: Int?
    private var settleTime: Double = 0

    public init() {
        super.init(name: "lookAround")
        head.smoothTime = 0.18
    }

    public override var isFinished: Bool { index >= gazes.count && settleTime > 0.5 }
    public override var frameRate: Float { 24 }

    public override func begin(world: inout DuckWorld) {
        let options: [HeadMotion.Gaze] = [
            .init(yaw: 0.5, tilt: 0.32, neck: CGPoint(x: 0, y: 1.5)),     // curious tilt at the viewer
            .init(yaw: 0.5, tilt: -0.28, neck: CGPoint(x: 0, y: 1.5)),    // tilt the other way
            .init(yaw: 0.86, tilt: 0, neck: CGPoint(x: -1, y: 1)),        // look behind
            .init(yaw: 0.08, tilt: -0.3, neck: CGPoint(x: 0, y: 2.5)),    // look up
            .init(yaw: 0.0, tilt: 0.2, neck: CGPoint(x: 1, y: -1)),       // look down ahead
            .init(yaw: 0.3, tilt: 0, neck: CGPoint(x: 0, y: 1)),          // over the shoulder
            .init(yaw: 0.0, tilt: -0.05, neck: CGPoint(x: 0, y: 3)),      // alert stretch
        ]
        let count = world.rng.int(in: 3...5)
        var last = -1
        for _ in 0..<count {
            var i = world.rng.int(in: 0...(options.count - 1))
            if i == last { i = (i + 1) % options.count }
            last = i
            gazes.append((options[i], world.rng.double(in: 0.6...1.4)))
        }
        if world.rng.chance(0.2) { turnAt = world.rng.int(in: 1...(count - 1)) }
    }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        if index < gazes.count {
            holdRemaining -= dt
            if holdRemaining <= 0 || finishRequested {
                index = finishRequested ? gazes.count : index + 1
                if index < gazes.count {
                    head.target = gazes[index].0
                    holdRemaining = gazes[index].1
                    if index == turnAt { world.facing = -world.facing }
                } else {
                    head.target = .forward
                }
            }
        } else {
            settleTime += dt
        }
        head.update(dt: dt)
        var p = DuckPose.neutral
        head.apply(to: &p)
        return p
    }
}
