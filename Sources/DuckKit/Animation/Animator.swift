import CoreGraphics

/// Plays one animation at a time, cross-fading between them, and layers secondary motion
/// (breathing, blinking, glancing at the cursor) on top.
public final class Animator {
    public private(set) var current: DuckAnimation
    /// Final pose of the last frame, including overlays.
    public private(set) var pose: DuckPose = .neutral

    /// Where the duck should look (head yaw/tilt), or `nil` for no special attention.
    public var attentionTarget: (yaw: CGFloat, tilt: CGFloat, lift: CGFloat)?

    private var basePose: DuckPose = .neutral
    private var fromPose: DuckPose = .neutral
    private var blend: Double = 1
    private var blendDuration: Double = 0.3

    private var rng: SplitMix64
    private var breathPhase: Double = 0
    private var breathAmount = Spring(1)
    private var blinkTimer: Double
    private var blinkProgress: Double = -1
    private var pendingDoubleBlink = false
    private var attention = Spring()
    private var attentionYaw = Spring()
    private var attentionTilt = Spring()
    private var attentionLift = Spring()

    public init(initial: DuckAnimation, rng: SplitMix64 = SplitMix64()) {
        self.current = initial
        self.rng = rng
        self.blinkTimer = 2
    }

    public var isBlending: Bool { blend < 1 }

    /// Switches to `animation`, cross-fading from the current pose over `blendDuration` seconds.
    public func play(_ animation: DuckAnimation, blendDuration: Double = 0.3, world: inout DuckWorld) {
        fromPose = basePose
        blend = blendDuration > 0 ? 0 : 1
        self.blendDuration = max(blendDuration, 0.001)
        current = animation
        animation.begin(world: &world)
    }

    public func update(dt: Double, world: inout DuckWorld) -> DuckPose {
        let target = current.step(dt: dt, world: &world)
        if blend < 1 {
            blend = min(1, blend + dt / blendDuration)
            basePose = fromPose.interpolated(to: target, Ease.smoother(CGFloat(blend)))
        } else {
            basePose = target
        }

        var p = basePose
        applyBreathing(&p, dt: dt)
        applyBlink(&p, dt: dt)
        applyAttention(&p, dt: dt)
        applyTurn(&p, world: world)
        pose = p
        return p
    }

    /// True when nothing is moving: lets the host stop its display link.
    public var isSettled: Bool {
        current.isStill && blend >= 1 && blinkProgress < 0 && attention.value < 0.001 && breathAmount.value < 0.001
    }

    // MARK: Overlays

    private func applyBreathing(_ p: inout DuckPose, dt: Double) {
        breathAmount.update(toward: p.breath, dt: dt, smoothTime: 0.4)
        let amount = breathAmount.value
        guard amount > 0.001 else { return }
        // Deeper breaths are slower (sleeping).
        let rate = amount > 1.2 ? 0.2 : 0.3
        breathPhase += dt * 2 * .pi * rate
        if breathPhase > 2 * .pi { breathPhase -= 2 * .pi }
        let s = CGFloat(sin(breathPhase))
        p.bob += s * 0.45 * amount
        p.neck.y += s * 0.25 * amount
        p.squash -= s * 0.012 * amount
    }

    private func applyBlink(_ p: inout DuckPose, dt: Double) {
        if blinkProgress >= 0 {
            blinkProgress += dt / 0.17
            if blinkProgress >= 1 {
                blinkProgress = -1
                if pendingDoubleBlink {
                    pendingDoubleBlink = false
                    blinkTimer = 0.12
                }
            } else {
                p.eyeOpen *= 1 - CGFloat(sin(.pi * blinkProgress))
            }
            return
        }
        guard current.allowsBlink, p.eyeOpen > 0.5, p.happyEyes < 0.5 else { return }
        blinkTimer -= dt
        if blinkTimer <= 0 {
            blinkProgress = 0
            pendingDoubleBlink = rng.chance(0.18)
            blinkTimer = rng.double(in: 2.2...6.5)
        }
    }

    private func applyAttention(_ p: inout DuckPose, dt: Double) {
        let wants = attentionTarget != nil && current.allowsAttention
        attention.update(toward: wants ? 1 : 0, dt: dt, smoothTime: 0.28)
        if let t = attentionTarget {
            attentionYaw.update(toward: t.yaw, dt: dt, smoothTime: 0.2)
            attentionTilt.update(toward: t.tilt, dt: dt, smoothTime: 0.2)
            attentionLift.update(toward: t.lift, dt: dt, smoothTime: 0.25)
        }
        let w = clamp01(attention.value)
        guard w > 0.001 else { return }
        p.headYaw = lerp(p.headYaw, attentionYaw.value, w)
        p.headTilt = lerp(p.headTilt, attentionTilt.value, w)
        p.neck.y += attentionLift.value * w
    }

    /// While turning around, the duck briefly faces the viewer.
    private func applyTurn(_ p: inout DuckPose, world: DuckWorld) {
        let t = world.turnAmount
        guard t > 0 else { return }
        p.headYaw = lerp(p.headYaw, 0.5, t)
        p.wingAngle += 0.08 * t
    }
}
