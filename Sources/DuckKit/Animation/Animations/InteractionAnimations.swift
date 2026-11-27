import CoreGraphics

/// Startled little hop and quack when clicked, then a curious look at the viewer.
/// Higher `intensity` makes the hop taller and adds a celebratory spin on rapid pokes.
public final class ReactAnimation: DuckAnimation {
    private let intensity: Int
    private var quacked = false

    public init(intensity: Int = 1) {
        self.intensity = max(1, intensity)
        super.init(name: "react")
    }

    public override var isFinished: Bool { elapsed >= 1.7 }
    public override var isInterruptible: Bool { elapsed > 0.55 }
    public override var frameRate: Float { 60 }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        let t = elapsed
        let boost = CGFloat(min(intensity - 1, 3))
        if !quacked, t >= 0.08 {
            quacked = true
            world.emit(.quack(pitch: 1.0 + Double(boost) * 0.14))
        }
        var p = DuckPose.neutral
        if t < 0.12 {
            p.squash = 0.2 * Ease.smooth(CGFloat(t / 0.12))
        } else if t < 0.5 {
            let tau = CGFloat((t - 0.12) / 0.38)
            p.lift = (28 + 18 * boost) * tau * (1 - tau)
            p.squash = tau < 0.15 ? lerp(0.2, -0.14, tau / 0.15) : -0.14 * (1 - tau)
            p.wingAngle = (0.7 + 0.25 * boost) * Ease.bump(tau)
            if intensity >= 3 {
                p.rotation = 2 * .pi * Ease.inOutSine(tau) * (world.facing >= 0 ? -1 : 1)
            }
            p.nearLeg = LegPose(x: 0, lift: 2 * Ease.bump(tau), toeAngle: -0.3 * Ease.bump(tau))
            p.farLeg = p.nearLeg
        } else if t < 0.72 {
            p.squash = 0.22 * (1 - Ease.smooth(CGFloat((t - 0.5) / 0.22)))
        }
        p.beakOpen = 0.9 * pulse(progress(t, 0.1, 0.45))
        let look = Ease.smooth(progress(t, 0.3, 0.3)) * (1 - Ease.smooth(progress(t, 1.3, 0.35)))
        p.headYaw = 0.5 * look
        p.headTilt = 0.18 * look * Ease.smooth(progress(t, 0.7, 0.3))
        p.neck.y = 1.5 * look
        return p
    }
}

/// Dangling while the user drags the duck: paddling feet, fluttering wings, swinging body.
public final class HeldAnimation: DuckAnimation {
    private var swing = Spring()

    public init() { super.init(name: "held") }

    public override var isFinished: Bool { finishRequested }
    public override var frameRate: Float { 60 }
    public override var allowsBlink: Bool { true }

    public override func begin(world: inout DuckWorld) {
        world.emit(.quack(pitch: 1.2))
    }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        let t = elapsed
        let target = clamp(-world.dragVelocity.dx * world.facing * 0.0007, -0.35, 0.35)
        swing.update(toward: target, dt: dt, smoothTime: 0.15)
        var p = DuckPose.neutral
        p.bodyTilt = swing.value
        p.rotation = swing.value * 0.4
        p.squash = -0.06
        let paddle = CGFloat(t * 13)
        p.nearLeg = LegPose(x: sin(paddle) * 2.5, lift: -1 + cos(paddle) * 1.5, toeAngle: -0.5)
        p.farLeg = LegPose(x: sin(paddle + .pi) * 2.5, lift: -1 + cos(paddle + .pi) * 1.5, toeAngle: -0.5)
        p.wingAngle = 0.45 + 0.2 * CGFloat(sin(t * 18))
        p.headYaw = 0.35
        p.headTilt = -0.08
        p.neck.y = 1.5
        p.beakOpen = t < 0.4 ? 0.8 * Ease.bump(CGFloat(t / 0.4)) : 0
        p.tailWag = 0.3 * CGFloat(sin(t * 9))
        return p
    }
}

/// After being dropped: flutters down to the ground (if there is one) and lands with a squash.
public final class FallAnimation: DuckAnimation {
    private enum Stage { case falling, landing, done }
    private var stage = Stage.falling
    private var velocity: CGFloat = 0
    private var landTime: Double = 0
    private var impact: CGFloat = 0.3

    public init() { super.init(name: "fall") }

    public override var isFinished: Bool { stage == .done }
    public override var isInterruptible: Bool { false }
    public override var frameRate: Float { 60 }

    public override func begin(world: inout DuckWorld) {
        if let ground = world.groundY, world.position.y > ground + 0.5 { return }
        if let ground = world.groundY { world.position.y = ground }
        stage = .landing
    }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        var p = DuckPose.neutral
        switch stage {
        case .falling:
            let ppu = world.pointsPerUnit
            velocity = max(velocity - 1400 * ppu * dt, -320 * ppu)
            world.position.y += velocity * dt
            if let ground = world.groundY, world.position.y <= ground {
                world.position.y = ground
                impact = min(1, abs(velocity) / (250 * ppu))
                stage = .landing
                world.emit(.landed)
            } else if world.groundY == nil {
                stage = .landing
            }
            let t = elapsed
            p.wingAngle = 0.7 + 0.45 * CGFloat(sin(t * 28))
            p.nearLeg = LegPose(x: 2, lift: -1.5, toeAngle: -0.3)
            p.farLeg = LegPose(x: 2.5, lift: -1.2, toeAngle: -0.3)
            p.headYaw = 0.25
            p.neck.y = 1.5
            p.squash = -0.05
        case .landing:
            landTime += dt
            let tau = CGFloat(landTime / 0.5)
            let amount = (0.12 + 0.25 * impact) * pulse(tau, peak: 0.25)
            p.squash = amount
            p.crouch = amount * 0.7
            p.wingAngle = 0.3 * (1 - Ease.smooth(tau))
            if tau >= 1 {
                stage = .done
                world.emit(.positionCommitted)
            }
        case .done:
            break
        }
        return p
    }
}

/// Flies across the screen with gravity, tumbling and bouncing off walls, ceiling, and floor.
public final class ThrowAnimation: DuckAnimation {
    private enum Stage { case airborne, skidding, dizzy, landing, done }
    private var stage = Stage.airborne
    private var velocity: CGVector
    private var angle: CGFloat = 0
    private var spinRate: CGFloat = 0
    private var stageTime: Double = 0
    private var impactTimer: Double = 0
    private var bounces = 0
    private var quackCooldown: Double = 0

    public init(initialVelocity: CGVector) {
        self.velocity = initialVelocity
        super.init(name: "throw")
    }

    public override var isFinished: Bool { stage == .done }
    public override var isInterruptible: Bool { false }
    public override var frameRate: Float { 60 }

    public override func begin(world: inout DuckWorld) {
        let ppu = max(world.pointsPerUnit, 0.5)
        let maxSpeed = 2400 * max(ppu, 0.8)
        let speed = hypot(velocity.dx, velocity.dy)
        if speed > maxSpeed, speed > 0 {
            let scale = maxSpeed / speed
            velocity.dx *= scale
            velocity.dy *= scale
        }
        // In free-roam mode, give sideways throws a small upward pop so they make a playful arc.
        if world.groundY == nil, abs(velocity.dy) < 120 * ppu, abs(velocity.dx) > 150 * ppu {
            velocity.dy = 220 * ppu
        }
        if abs(velocity.dx) > 25 {
            world.facing = velocity.dx >= 0 ? 1 : -1
        }
        spinRate = clamp(-velocity.dx * 0.0075, -14, 14)
        if abs(spinRate) < 3, speed > 300 * ppu {
            spinRate = (velocity.dx >= 0 ? -1 : 1) * 4.5
        }
        world.emit(.quack(pitch: 1.25))
        quackCooldown = 0.18
    }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        stageTime += dt
        if quackCooldown > 0 { quackCooldown -= dt }
        if impactTimer > 0 { impactTimer = max(0, impactTimer - dt) }

        let ppu = max(world.pointsPerUnit, 0.5)
        let floorY = world.groundY ?? world.minY
        let ceilY = max(floorY, world.maxY)
        var p = DuckPose.neutral

        switch stage {
        case .airborne:
            velocity.dy -= 1850 * ppu * dt
            let airDrag = CGFloat(pow(0.88, dt))
            velocity.dx *= airDrag

            world.position.x += velocity.dx * dt
            world.position.y += velocity.dy * dt
            angle += spinRate * dt

            // Bounce off left and right screen edges.
            if world.position.x <= world.minX {
                world.position.x = world.minX
                if velocity.dx < 0 {
                    velocity.dx = -velocity.dx * 0.74
                    spinRate = clamp(-spinRate * 0.65 + velocity.dy * 0.003, -14, 14)
                    world.facing = 1
                    bounces += 1
                    impactTimer = 0.14
                    if abs(velocity.dx) > 160 * ppu, quackCooldown <= 0 {
                        quackCooldown = 0.22
                        world.emit(.quack(pitch: 1.38))
                    }
                }
            } else if world.position.x >= world.maxX {
                world.position.x = world.maxX
                if velocity.dx > 0 {
                    velocity.dx = -velocity.dx * 0.74
                    spinRate = clamp(-spinRate * 0.65 - velocity.dy * 0.003, -14, 14)
                    world.facing = -1
                    bounces += 1
                    impactTimer = 0.14
                    if abs(velocity.dx) > 160 * ppu, quackCooldown <= 0 {
                        quackCooldown = 0.22
                        world.emit(.quack(pitch: 1.38))
                    }
                }
            }

            // Bounce off the ceiling.
            if world.position.y >= ceilY {
                world.position.y = ceilY
                if velocity.dy > 0 {
                    velocity.dy = -velocity.dy * 0.62
                    velocity.dx *= 0.9
                    bounces += 1
                    impactTimer = 0.14
                    if abs(velocity.dy) > 180 * ppu, quackCooldown <= 0 {
                        quackCooldown = 0.22
                        world.emit(.quack(pitch: 1.45))
                    }
                }
            }

            // Bounce off or settle on the floor.
            if world.position.y <= floorY {
                world.position.y = floorY
                if velocity.dy < -210 * ppu {
                    velocity.dy = -velocity.dy * 0.54
                    velocity.dx *= 0.80
                    spinRate *= 0.55
                    bounces += 1
                    impactTimer = 0.16
                    world.emit(.landed)
                    if bounces <= 2, quackCooldown <= 0 {
                        quackCooldown = 0.22
                        world.emit(.quack(pitch: 0.95))
                    }
                } else {
                    velocity.dy = 0
                    angle = normalizedAngle(angle)
                    world.emit(.landed)
                    if abs(velocity.dx) > 35 * ppu {
                        stage = .skidding
                    } else {
                        stage = bounces >= 2 ? .dizzy : .landing
                    }
                    stageTime = 0
                }
            }

            if elapsed > 6.0 {
                world.position.y = floorY
                angle = normalizedAngle(angle)
                velocity = .zero
                stage = .landing
                stageTime = 0
            }

            let t = elapsed
            p.rotation = angle
            p.wingAngle = 0.75 + 0.45 * CGFloat(sin(t * 28))
            p.nearLeg = LegPose(x: sin(t * 20) * 2.5, lift: -1.5, toeAngle: -0.45)
            p.farLeg = LegPose(x: sin(t * 20 + .pi) * 2.5, lift: -1.2, toeAngle: -0.45)
            p.beakOpen = impactTimer > 0 ? 0.9 : 0.45 * Ease.smooth(progress(t, 0, 0.12))
            p.squash = impactTimer > 0 ? 0.24 * CGFloat(impactTimer / 0.16) : -0.06 * Ease.smooth(progress(t, 0, 0.12))
            p.headYaw = 0.3 * Ease.smooth(progress(t, 0, 0.12))

        case .skidding:
            world.position.x += velocity.dx * dt
            if world.position.x <= world.minX {
                world.position.x = world.minX
                velocity.dx = abs(velocity.dx) * 0.5
                world.facing = 1
            } else if world.position.x >= world.maxX {
                world.position.x = world.maxX
                velocity.dx = -abs(velocity.dx) * 0.5
                world.facing = -1
            }
            velocity.dx *= CGFloat(pow(0.025, dt))
            angle *= CGFloat(pow(0.005, dt))
            p.rotation = angle
            p.crouch = 0.35
            p.squash = 0.12
            p.wingAngle = 0.35
            p.bodyTilt = clamp(-velocity.dx * world.facing * 0.0005, -0.25, 0.25)
            if abs(velocity.dx) < 20 * ppu || stageTime > 1.2 {
                velocity.dx = 0
                angle = 0
                stage = bounces >= 2 ? .dizzy : .landing
                stageTime = 0
            }

        case .dizzy:
            let tau = CGFloat(stageTime / 0.7)
            let wobble = sin(tau * .pi * 5) * (1 - tau)
            p.rotation = wobble * 0.14
            p.shiftX = wobble * 3.0
            p.headTilt = wobble * 0.28
            p.headYaw = 0.45 * (1 - tau)
            p.happyEyes = 1 - tau
            p.squash = 0.08 * (1 - tau)
            if tau >= 1 {
                stage = .landing
                stageTime = 0
            }

        case .landing:
            let tau = CGFloat(stageTime / 0.38)
            let amount = 0.2 * pulse(tau, peak: 0.25)
            p.squash = amount
            p.crouch = amount * 0.6
            p.wingAngle = 0.2 * (1 - Ease.smooth(tau))
            if tau >= 1 {
                stage = .done
                world.emit(.positionCommitted)
            }

        case .done:
            break
        }
        return p
    }

    private func normalizedAngle(_ a: CGFloat) -> CGFloat {
        var r = a.truncatingRemainder(dividingBy: 2 * .pi)
        if r > .pi { r -= 2 * .pi }
        if r < -.pi { r += 2 * .pi }
        return r
    }
}

/// Plays child animations one after another (e.g. walk to food, then peck).
public final class SequenceAnimation: DuckAnimation {
    private var steps: [DuckAnimation]
    private var index = 0

    public init(name: String, steps: [DuckAnimation]) {
        self.steps = steps
        super.init(name: name)
    }

    private var current: DuckAnimation? { index < steps.count ? steps[index] : nil }

    public override var isFinished: Bool { current == nil }
    public override var isInterruptible: Bool { current?.isInterruptible ?? true }
    public override var allowsAttention: Bool { current?.allowsAttention ?? false }
    public override var allowsBlink: Bool { current?.allowsBlink ?? true }
    public override var frameRate: Float { current?.frameRate ?? 30 }

    public override func begin(world: inout DuckWorld) {
        current?.begin(world: &world)
    }

    public override func requestFinish() {
        super.requestFinish()
        current?.requestFinish()
        // Skip anything that hasn't started yet.
        if index + 1 < steps.count { steps.removeSubrange((index + 1)...) }
    }

    public override func pose(dt: Double, world: inout DuckWorld) -> DuckPose {
        guard let anim = current else { return .neutral }
        let p = anim.step(dt: dt, world: &world)
        if anim.isFinished {
            index += 1
            current?.begin(world: &world)
        }
        return p
    }
}
