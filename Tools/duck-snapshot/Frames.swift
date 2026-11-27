import CoreGraphics
import DuckKit
import Foundation

/// Simulates each animation at 60 fps and renders evenly spaced frames into one strip per animation.
func framesSheet(dir: URL) {
    let cases: [(String, () -> DuckAnimation, Double)] = [
        ("idle", { IdleAnimation(duration: 5) }, 5),
        ("walk", { WalkAnimation(targetX: 400) }, 3),
        ("scurry", { WalkAnimation(targetX: 600, speedMultiplier: 2.6) }, 2),
        ("sit", { SitAnimation(duration: 2) }, 3.8),
        ("sleep", { SleepAnimation(duration: 3) }, 7.8),
        ("jump", { JumpAnimation() }, 1.05),
        ("excited", { ExcitedAnimation(special: true) }, 3.6),
        ("peck", { PeckAnimation(count: 3) }, 3),
        ("lookAround", { LookAroundAnimation() }, 4.5),
        ("preen", { PreenAnimation() }, 6),
        ("react", { ReactAnimation() }, 1.7),
        ("held", { HeldAnimation() }, 1),
    ]
    let frames = 10
    for (name, make, duration) in cases {
        var world = DuckWorld(position: CGPoint(x: 100, y: 0), minX: 0, maxX: 2000, groundY: 0, pointsPerUnit: 1,
                              rng: SplitMix64(seed: 7))
        let animator = Animator(initial: make(), rng: SplitMix64(seed: 3))
        animator.play(animator.current, blendDuration: 0, world: &world)
        var states: [DuckRenderState] = []
        let dt = 1.0 / 60
        var t = 0.0
        var nextSample = 0.0
        while t <= duration + 1e-6 {
            world.advanceTurn(dt: dt)
            let pose = animator.update(dt: dt, world: &world)
            if t >= nextSample, states.count < frames {
                states.append(DuckRenderState(pose: pose, facing: world.facingScale, time: t))
                nextSample += duration / Double(frames - 1)
            }
            t += dt
        }
        _ = world.drainEvents()
        renderStrip(states, scale: 1.6, to: dir.appendingPathComponent("\(name).png"))
    }
}

/// Times rendering to find hot spots.
func bench() {
    let ctx = makeContext(width: 540, height: 524)
    let pose = DuckPose.neutral.with { $0.wingAngle = 0.8; $0.headYaw = 0.3; $0.beakOpen = 0.5 }
    let state = DuckRenderState(pose: pose)
    let n = 600
    var start = Date()
    for _ in 0..<n { ctx.clear(CGRect(x: 0, y: 0, width: 540, height: 524)); renderer.draw(in: ctx, state: state, origin: CGPoint(x: 270, y: 70), scale: 3.84) }
    print(String(format: "draw: %.3f ms/frame", Date().timeIntervalSince(start) * 1000 / Double(n)))
    start = Date()
    for _ in 0..<n { _ = renderer.layout(for: state, origin: .zero, scale: 1) }
    print(String(format: "layout only: %.3f ms/frame", Date().timeIntervalSince(start) * 1000 / Double(n)))
}
