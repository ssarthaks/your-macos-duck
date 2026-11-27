import CoreGraphics

/// Waddles to `(targetX, targetY)`, accelerating and braking smoothly. May stop halfway to look around.
public final class WalkAnimation: DuckAnimation {
    public let targetX: CGFloat
    public let targetY: CGFloat?
    private var midStopX: CGFloat?
    private var midStopY: CGFloat?
    private let continueAfterStop: Bool
    private let speedMultiplier: CGFloat

    private enum Stage { case turning, walking, pausing, done }
    private var stage = Stage.turning
    private var speed: CGFloat = 0
    private var phase: CGFloat = 0
    private var pauseRemaining: Double = 0
    private var head = HeadMotion()
    private var glanceTimer: Double = 0

    static let cruise: CGFloat = 48       // units per second
    static let accel: CGFloat = 72
    static let decel: CGFloat = 62
    static let stepLength: CGFloat = 10

    /// - Parameters:
    ///   - targetY: Optional vertical destination when roaming freely across the screen.
    ///   - midStopX: Optional point along the way where the duck pauses to look around.
    ///   - midStopY: Optional vertical midpoint paired with `midStopX`.
    ///   - continueAfterStop: Whether it carries on to `(targetX, targetY)` after pausing.
    ///   - speedMultiplier: 1 for a calm waddle; higher values make the duck scurry.
    public init(targetX: CGFloat, targetY: CGFloat? = nil, midStopX: CGFloat? = nil, midStopY: CGFloat? = nil,
                continueAfterStop: Bool = true, speedMultiplier: CGFloat = 1) {
        self.targetX = targetX
        self.targetY = targetY
        self.midStopX = midStopX
        self.midStopY = midStopY
        self.continueAfterStop = continueAfterStop
        self.speedMultiplier = max(0.3, speedMultiplier)
        super.init(name: "walk")
        head.smoothTime = 0.2
    }

    public override var isFinished: Bool { stage == .done }
    public override var frameRate: Float { stage == .pausing || speedMultiplier <= 1.4 ? 30 : 60 }

    public override func begin(world: inout DuckWorld) {
        if abs(targetX - world.position.x) > 1 {
            world.facing = targetX >= world.position.x ? 1 : -1
        }
    }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        let goalX = midStopX ?? targetX
        let goalY = midStopY ?? targetY ?? world.position.y
        let dx = goalX - world.position.x
        let dy = goalY - world.position.y
        let dist = hypot(dx, dy)
        let remaining = dist / world.pointsPerUnit

        switch stage {
        case .turning:
            if finishRequested {
                finish(&world)
            } else if !world.isTurning {
                stage = .walking
            }
        case .walking:
            let horizUnits = abs(dx) / world.pointsPerUnit
            let dir: CGFloat = dx >= 0 ? 1 : -1
            if horizUnits > 2, dir != world.facing, speed < 1 {
                world.facing = dir
                stage = .turning
                break
            }
            let cruise = Self.cruise * speedMultiplier
            let decel = Self.decel * speedMultiplier
            let desired = finishRequested ? 0 : min(cruise, sqrt(2 * decel * max(remaining - 0.4, 0)))
            let maxChange = (desired > speed ? Self.accel * speedMultiplier : decel * 1.6) * dt
            speed += clamp(desired - speed, -maxChange, maxChange)
            let before = world.position
            if dist > 0.001 {
                let step = speed * dt * world.pointsPerUnit
                let ux = dx / dist
                let uy = dy / dist
                world.position.x = clamp(before.x + ux * step, world.minX, world.maxX)
                if targetY != nil {
                    world.position.y = clamp(before.y + uy * step, world.minY, world.maxY)
                }
                if abs(dx) > 2 * world.pointsPerUnit {
                    world.facing = dx >= 0 ? 1 : -1
                }
            }
            let moved = hypot(world.position.x - before.x, world.position.y - before.y)
            let blocked = speed > 0.5 && moved < 0.0001
            if blocked { speed = 0 }
            if speed < 0.6, remaining < 1.0 || finishRequested || blocked {
                speed = 0
                if (midStopX != nil || midStopY != nil), !finishRequested, !blocked {
                    midStopX = nil
                    midStopY = nil
                    stage = .pausing
                    pauseRemaining = world.rng.double(in: 1.4...3.2)
                    glanceTimer = 0.2
                } else {
                    finish(&world)
                }
            }
        case .pausing:
            pauseRemaining -= dt
            glanceTimer -= dt
            if glanceTimer <= 0 {
                glanceTimer = world.rng.double(in: 0.6...1.2)
                head.target = HeadMotion.randomGlance(&world.rng)
            }
            if pauseRemaining <= 0 || finishRequested {
                head.target = .forward
                if continueAfterStop, !finishRequested { stage = .walking } else { finish(&world) }
            }
        case .done:
            speed = 0
        }

        head.update(dt: dt)
        let sf = clamp01(speed / Self.cruise)
        // Scurrying takes longer strides at a faster cadence.
        let stride = Self.stepLength * (1 + 0.35 * (speedMultiplier - 1))
        phase += speed * dt / stride * .pi
        if phase > 2 * .pi { phase -= 2 * .pi }

        var p = DuckPose.neutral
        let amp = Self.stepLength * 0.5 * sf
        let s = sin(phase), c = cos(phase)
        p.nearLeg = LegPose(x: -amp * c, lift: max(0, s) * 3.4 * sf, toeAngle: -0.35 * max(0, s) * sf)
        p.farLeg = LegPose(x: amp * c, lift: max(0, -s) * 3.4 * sf, toeAngle: -0.35 * max(0, -s) * sf)
        p.bob = (abs(s) * 1.3 - 0.5) * sf
        p.bodyTilt = (0.05 + sin(2 * phase) * 0.03) * sf
        p.squash = 0.035 * cos(2 * phase) * sf
        p.neck = CGPoint(x: sin(2 * phase + 0.6) * 1.5 * sf, y: cos(2 * phase) * 0.6 * sf)
        p.headTilt = sin(2 * phase) * 0.04 * sf
        p.wingAngle = (0.06 + 0.05 * sin(2 * phase)) * sf
        p.tailWag = s * 0.3 * sf
        head.apply(to: &p)
        return p
    }

    private func finish(_ world: inout DuckWorld) {
        stage = .done
        speed = 0
        world.emit(.positionCommitted)
    }
}
