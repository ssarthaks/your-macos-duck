import CoreGraphics

/// A small hop: anticipation squash, airborne tuck, soft landing.
public final class JumpAnimation: DuckAnimation {
    public init() { super.init(name: "jump") }

    public override var isFinished: Bool { elapsed >= 1.05 }
    public override var isInterruptible: Bool { false }
    public override var frameRate: Float { 60 }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        let t = elapsed
        var p = DuckPose.neutral
        if t < 0.18 {
            let a = Ease.smooth(CGFloat(t / 0.18))
            p.squash = 0.3 * a
            p.crouch = 0.2 * a
            p.neck.y = -1.5 * a
        } else if t < 0.64 {
            let tau = CGFloat((t - 0.18) / 0.46)
            p.lift = 96 * tau * (1 - tau)
            let stretch = tau < 0.5 ? lerp(-0.2, 0, tau * 2) : lerp(0, -0.08, (tau - 0.5) * 2)
            p.squash = tau < 0.12 ? lerp(0.3, -0.2, Ease.smooth(tau / 0.12)) : stretch
            p.crouch = 0.2 * (1 - Ease.smooth(tau / 0.15))
            let b = Ease.bump(tau)
            p.nearLeg = LegPose(x: -1.5 * b, lift: 4 * b, toeAngle: -0.4 * b)
            p.farLeg = LegPose(x: -1.0 * b, lift: 3.5 * b, toeAngle: -0.4 * b)
            p.wingAngle = 0.75 * b
            p.neck.y = 1.5 * b
            p.beakOpen = 0.3 * b
            p.headTilt = -0.1 * b
        } else if t < 0.9 {
            let k = Ease.smooth(CGFloat((t - 0.64) / 0.26))
            p.squash = 0.32 * (1 - k)
            p.crouch = 0.2 * (1 - k)
            p.wingAngle = 0.1 * (1 - k)
        }
        return p
    }
}

/// Flaps its wings, bounces and does a tiny happy dance. The special version adds a spin.
public final class ExcitedAnimation: DuckAnimation {
    let special: Bool
    let duration: Double
    private var flips = 0
    private var finalQuack = false

    public init(special: Bool = false) {
        self.special = special
        self.duration = special ? 3.6 : 2.8
        super.init(name: special ? "special" : "excited")
    }

    public override var isFinished: Bool { elapsed >= duration }
    public override var isInterruptible: Bool { false }
    public override var frameRate: Float { 60 }

    public override func begin(world: inout DuckWorld) {
        world.emit(.quack(pitch: 1.1))
    }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        let t = elapsed
        let env = envelope(t, duration: duration, fadeIn: 0.25, fadeOut: 0.4)
        let bounceRate = 2.4
        let b = CGFloat(abs(sin(.pi * bounceRate * t)))
        let beat = Int(bounceRate * t)

        if special {
            if flips == 0, t >= 1.3 { world.facing = -world.facing; flips = 1 }
            if flips == 1, t >= 1.9 { world.facing = -world.facing; flips = 2 }
            if !finalQuack, t >= 2.55 { finalQuack = true; world.emit(.quack(pitch: 1.25)) }
        }

        var p = DuckPose.neutral
        p.lift = b * 5 * env
        if special, t > 2.5, t < 3.05 { p.lift += 12 * Ease.bump(CGFloat((t - 2.5) / 0.55)) * env }
        p.squash = (b < 0.25 ? (0.25 - b) * 0.9 : -0.05 * b) * env
        p.wingAngle = (0.6 + 0.5 * CGFloat(sin(2 * .pi * 7 * t))) * env
        p.happyEyes = Ease.smooth(CGFloat(t / 0.2)) * (1 - Ease.smooth(progress(t, duration - 0.3, 0.3)))
        let quackA = pulse(progress(t, 0.15, 0.35))
        let quackB = pulse(progress(t, 1.4, 0.35))
        p.beakOpen = max(quackA, quackB) * 0.9 + 0.25 * env
        p.shiftX = CGFloat(sin(2 * .pi * 0.8 * t)) * 2.5 * env
        p.bodyTilt = CGFloat(sin(2 * .pi * 1.6 * t)) * 0.08 * env
        let step = LegPose(x: 1.2 * b, lift: 3 * b, toeAngle: -0.3 * b)
        if beat % 2 == 0 { p.nearLeg = step } else { p.farLeg = step }
        p.neck.y = b * 1.5 * env
        p.headTilt = -0.12 * env
        p.headYaw = 0.3 * env
        p.tailWag = CGFloat(sin(2 * .pi * 5 * t)) * 0.5 * env
        return p
    }
}

/// Leans down and pecks at the ground a few times, then a little chew.
public final class PeckAnimation: DuckAnimation {
    let count: Int
    private var peckStarts: [Double] = []
    private var chewStart: Double = 0
    private var riseStart: Double = 0

    static let downPose = DuckPose.neutral.with {
        $0.bodyTilt = 0.28; $0.neck = CGPoint(x: 12, y: -22); $0.headTilt = 0.75; $0.tailWag = 0.25; $0.wingAngle = 0.05
    }

    public init(count: Int) {
        self.count = max(1, count)
        super.init(name: "peck")
    }

    public override var isFinished: Bool { elapsed >= riseStart + 0.55 }
    public override var frameRate: Float { 30 }

    public override func begin(world: inout DuckWorld) {
        var t = 0.5
        for _ in 0..<count {
            peckStarts.append(t)
            t += 0.3 + (world.rng.chance(0.3) ? world.rng.double(in: 0.3...0.7) : world.rng.double(in: 0.05...0.15))
        }
        chewStart = t
        riseStart = t + 0.45
    }

    public override func requestFinish() {
        super.requestFinish()
        riseStart = min(riseStart, max(elapsed, 0.5))
    }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        let t = elapsed
        let lean = Ease.smooth(progress(t, 0, 0.5)) * (1 - Ease.smooth(progress(t, riseStart, 0.55)))
        var p = DuckPose.neutral.interpolated(to: Self.downPose, lean)
        for start in peckStarts where start < riseStart {
            let d = pulse(progress(t, start, 0.3))
            guard d > 0 else { continue }
            p.neck.x += 1.5 * d
            p.neck.y -= 3.5 * d
            p.headTilt += 0.1 * d
            p.beakOpen = max(p.beakOpen, 0.25 * d)
        }
        p.headYaw += 0.12 * CGFloat(sin(t * 2.3)) * lean
        let chew = progress(t, chewStart, 0.4)
        if chew > 0, chew < 1, chewStart < riseStart { p.beakOpen += 0.35 * abs(sin(chew * 2 * .pi * 2)) }
        return p
    }
}
