import CoreGraphics
import Testing
@testable import DuckKit

@Suite("Animations")
struct AnimationTests {
    static let factories: [(String, () -> DuckAnimation)] = [
        ("idle", { IdleAnimation(duration: 4) }),
        ("walk", { WalkAnimation(targetX: 600, midStopX: 350) }),
        ("sit", { SitAnimation(duration: 2) }),
        ("sleep", { SleepAnimation(duration: 3) }),
        ("jump", { JumpAnimation() }),
        ("excited", { ExcitedAnimation(special: true) }),
        ("peck", { PeckAnimation(count: 3) }),
        ("lookAround", { LookAroundAnimation() }),
        ("preen", { PreenAnimation() }),
        ("react", { ReactAnimation() }),
        ("fall", { FallAnimation() }),
        ("throw", { ThrowAnimation(initialVelocity: CGVector(dx: 700, dy: 500)) }),
    ]

    static func world() -> DuckWorld {
        DuckWorld(position: CGPoint(x: 100, y: 0), minX: 0, maxX: 2000, groundY: 0, pointsPerUnit: 1, rng: SplitMix64(seed: 5))
    }

    @Test(arguments: factories.map(\.0))
    func finishesAndStartsAndEndsNearNeutral(name: String) {
        let animation = Self.factories.first { $0.0 == name }!.1()
        var world = Self.world()
        animation.begin(world: &world)
        let first = animation.step(dt: 1 / 60, world: &world)
        var last = first
        var steps = 0
        while !animation.isFinished, steps < 60 * 60 {
            last = animation.step(dt: 1 / 60, world: &world)
            #expect(last.components.allSatisfy { $0.isFinite })
            steps += 1
        }
        #expect(animation.isFinished, "\(name) never finished")
        // Smooth start and end: no big jumps away from the neutral pose.
        for pose in [first, last] {
            #expect(abs(pose.lift) < 1.5)
            #expect(abs(pose.crouch) < 0.1)
            #expect(abs(pose.headYaw) < 0.1)
            #expect(abs(pose.neck.y) < 1.5)
        }
    }

    @Test func requestFinishWindsDownInterruptibleAnimations() {
        for (name, make) in Self.factories {
            let animation = make()
            guard animation.isInterruptible else { continue }
            var world = Self.world()
            animation.begin(world: &world)
            for _ in 0..<60 { _ = animation.step(dt: 1 / 60, world: &world) }
            animation.requestFinish()
            var steps = 0
            while !animation.isFinished, steps < 60 * 5 {
                _ = animation.step(dt: 1 / 60, world: &world)
                steps += 1
            }
            #expect(animation.isFinished, "\(name) did not wind down within 5 s")
        }
    }

    @Test func walkReachesItsTargetAndTurnsToFaceIt() {
        let walk = WalkAnimation(targetX: 20)
        var world = Self.world()
        let animator = Animator(initial: walk)
        animator.play(walk, blendDuration: 0, world: &world)
        #expect(world.facing == -1)
        for _ in 0..<(60 * 20) where !walk.isFinished {
            world.advanceTurn(dt: 1 / 60)
            _ = animator.update(dt: 1 / 60, world: &world)
        }
        #expect(walk.isFinished)
        #expect(abs(world.position.x - 20) < 2)
    }

    @Test func poseInterpolationIsLinearAndRoundTrips() {
        let a = DuckPose.neutral
        let b = DuckPose.neutral.with { $0.crouch = 1; $0.neck = CGPoint(x: 4, y: -6); $0.nearLeg.lift = 3 }
        let mid = a.interpolated(to: b, 0.5)
        #expect(mid.crouch == 0.5)
        #expect(mid.neck == CGPoint(x: 2, y: -3))
        #expect(mid.nearLeg.lift == 1.5)
        #expect(DuckPose(components: b.components) == b)
    }
}

@Suite("Renderer")
struct RendererTests {
    @Test func hitTestMatchesTheDuckShape() {
        let renderer = DuckRenderer()
        let state = DuckRenderState()
        let origin = CGPoint(x: 70, y: 18)
        let layout = renderer.layout(for: state, origin: origin, scale: 1)
        // Body center is inside; empty canvas corners are not.
        #expect(layout.contains(CGPoint(x: 66, y: 48)))
        #expect(!layout.contains(CGPoint(x: 2, y: 130)))
        #expect(!layout.contains(CGPoint(x: 138, y: 2)))
    }

    @Test func facingLeftMirrorsTheDuck() {
        let renderer = DuckRenderer()
        let origin = CGPoint(x: 70, y: 18)
        let right = renderer.layout(for: DuckRenderState(facing: 1), origin: origin, scale: 1)
        let left = renderer.layout(for: DuckRenderState(facing: -1), origin: origin, scale: 1)
        // The head is in front: right of center when facing right, left when facing left.
        let headR = right.headCenter.applying(right.rootTransform)
        let headL = left.headCenter.applying(left.rootTransform)
        #expect(headR.x > 70)
        #expect(headL.x < 70)
    }

    @Test func drawsIntoABitmap() {
        let ctx = CGContext(data: nil, width: 140, height: 136, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        DuckRenderer().draw(in: ctx, state: DuckRenderState(), origin: CGPoint(x: 70, y: 18), scale: 1)
        #expect(ctx.makeImage() != nil)
    }
}
