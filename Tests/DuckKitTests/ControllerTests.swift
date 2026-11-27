import CoreGraphics
import Testing
@testable import DuckKit

@MainActor
@Suite("Duck controller")
struct ControllerTests {
    func makeController(personality: DuckPersonality = .standard, seed: UInt64 = 1) -> DuckController {
        var config = DuckConfig()
        config.personality = personality
        return DuckController(position: CGPoint(x: 500, y: 100), minX: 100, maxX: 1400, groundY: 100,
                              pointsPerUnit: 1, config: config, seed: seed)
    }

    func run(_ controller: DuckController, seconds: Double, fps: Double = 30, each: (DuckPose) -> Void = { _ in }) {
        for _ in 0..<Int(seconds * fps) { each(controller.tick(dt: 1 / fps)) }
    }

    @Test(arguments: DuckPersonality.allCases)
    func staysInBoundsAndProducesFinitePoses(personality: DuckPersonality) {
        let controller = makeController(personality: personality)
        run(controller, seconds: 900) { pose in
            #expect(pose.components.allSatisfy { $0.isFinite })
            let p = controller.world.position
            #expect(p.x >= 100 && p.x <= 1400)
            #expect(abs(p.y - 100) < 0.001)
        }
    }

    @Test func autonomousDuckActuallyDoesThings() {
        let controller = makeController(seed: 4)
        var seen = Set<String>()
        run(controller, seconds: 600) { _ in seen.insert(controller.currentAnimationName) }
        #expect(seen.contains("walk"))
        #expect(seen.contains("idle"))
        #expect(seen.count >= 5)
    }

    @Test func clickReactionWaitsForGracefulFinish() {
        let controller = makeController()
        controller.perform(.sleep)
        run(controller, seconds: 5)
        #expect(controller.isAsleep)
        controller.perform(.react)
        controller.tick(dt: 1 / 30)
        // Still waking up (stretching) rather than cut off.
        #expect(controller.currentAnimationName == "sleep")
        #expect(!controller.isAsleep)
        run(controller, seconds: 3.5)
        var reacted = false
        run(controller, seconds: 2) { _ in reacted = reacted || controller.currentAnimationName == "react" }
        #expect(reacted || controller.currentAnimationName == "react")
    }

    @Test func requestQueueDoesNotPileUp() {
        let controller = makeController()
        for _ in 0..<10 { controller.perform(.react); controller.perform(.special) }
        #expect(controller.pendingRequests.count <= 2)
    }

    @Test func droppedDuckFallsBackToTheGround() {
        let controller = makeController()
        run(controller, seconds: 1)
        controller.beginDrag()
        controller.drag(to: CGPoint(x: 700, y: 500), velocity: CGVector(dx: 300, dy: 0))
        run(controller, seconds: 0.5)
        #expect(controller.world.position.y == 500)
        controller.endDrag()
        run(controller, seconds: 3)
        #expect(abs(controller.world.position.y - 100) < 0.001)
    }

    @Test func pausedDuckSettlesSoRenderingCanStop() {
        let controller = makeController()
        run(controller, seconds: 5)
        controller.setPaused(true)
        run(controller, seconds: 6)
        #expect(controller.isSettled)
        controller.setPaused(false)
        controller.tick(dt: 1 / 30)
        #expect(!controller.isSettled)
    }

    @Test func shyDuckRunsAwayFromTheCursor() {
        let controller = makeController(personality: .shy)
        run(controller, seconds: 2)
        let start = controller.world.position.x
        // Cursor approaches from the left.
        for i in 0..<20 {
            controller.updateCursor(CGPoint(x: start - 120 + CGFloat(i) * 3, y: 140))
            controller.tick(dt: 1 / 30)
        }
        run(controller, seconds: 4)
        #expect(controller.world.position.x > start + 60)
    }

    @Test func standardDuckDoesNotFlee() {
        let controller = makeController(personality: .standard, seed: 8)
        var config = controller.config
        config.autonomous = false
        controller.config = config
        run(controller, seconds: 2)
        let start = controller.world.position.x
        for i in 0..<20 {
            controller.updateCursor(CGPoint(x: start - 120 + CGFloat(i) * 3, y: 140))
            controller.tick(dt: 1 / 30)
        }
        run(controller, seconds: 4)
        #expect(abs(controller.world.position.x - start) < 1)
    }

    @Test func wanderWalksSomewhereElse() {
        let controller = makeController()
        var config = controller.config
        config.autonomous = false
        controller.config = config
        let start = controller.world.position.x
        controller.perform(.wander)
        run(controller, seconds: 60)
        #expect(abs(controller.world.position.x - start) > 200)
    }

    @Test func freeRoamWalksIn2DAcrossScreen() {
        let controller = DuckController(
            position: CGPoint(x: 400, y: 300),
            minX: 50, maxX: 1200, minY: 40, maxY: 800,
            groundY: nil, pointsPerUnit: 0.72, seed: 7
        )
        var config = controller.config
        config.autonomous = false
        controller.config = config
        let start = controller.world.position
        controller.perform(.wander)
        run(controller, seconds: 25)
        let end = controller.world.position
        #expect(abs(end.x - start.x) > 50)
        #expect(abs(end.y - start.y) > 20)
        #expect(end.x >= 50 && end.x <= 1200)
        #expect(end.y >= 40 && end.y <= 800)
    }

    @Test func throwingDuckBouncesInsideBoundsAndSettles() {
        let controller = DuckController(
            position: CGPoint(x: 600, y: 400),
            minX: 100, maxX: 900, minY: 50, maxY: 700,
            groundY: nil, pointsPerUnit: 0.72, seed: 3
        )
        controller.beginDrag()
        controller.drag(to: CGPoint(x: 850, y: 600), velocity: CGVector(dx: 1600, dy: 900))
        controller.endDrag(velocity: CGVector(dx: 1600, dy: 900))
        #expect(controller.isThrown)
        run(controller, seconds: 6) { _ in
            let p = controller.world.position
            #expect(p.x >= 100 && p.x <= 900)
            #expect(p.y >= 50 && p.y <= 700)
        }
        #expect(!controller.isThrown)
        #expect(abs(controller.world.position.y - 50) < 0.01)
    }

    @Test func rapidPokesLaunchPlayfulFling() {
        let controller = DuckController(
            position: CGPoint(x: 500, y: 200),
            minX: 100, maxX: 1200, minY: 40, maxY: 800,
            groundY: nil, pointsPerUnit: 0.72, seed: 11
        )
        for _ in 0..<5 {
            controller.perform(.react)
            controller.tick(dt: 1 / 30)
        }
        #expect(controller.isThrown)
    }

    @Test func duckStylesHavePrimarySecondaryAndTernaryOptions() {
        #expect(DuckStyle.allCases == [.shubaGif, .classicVector, .white3D])
    }

    @Test func walkOrSleepOnlyNeverEatsOrIdles() {
        var config = DuckConfig()
        config.walkOrSleepOnly = true
        let controller = DuckController(
            position: CGPoint(x: 400, y: 200),
            minX: 50, maxX: 1200, minY: 40, maxY: 800,
            groundY: nil, pointsPerUnit: 0.72, config: config, seed: 19
        )
        var seen = Set<String>()
        run(controller, seconds: 120) { _ in seen.insert(controller.currentAnimationName) }
        #expect(seen.contains("walk"))
        #expect(!seen.contains("peck"))
        #expect(!seen.contains("sit"))
        #expect(!seen.contains("preen"))

        controller.perform(.feed(atX: 900))
        controller.perform(.feedAt(CGPoint(x: 900, y: 500)))
        #expect(controller.pendingRequests.isEmpty)
    }

    @Test func stayInPlaceNeverRoamsAcrossScreen() {
        for walkOrSleepOnly in [false, true] {
            var config = DuckConfig()
            config.allowRoaming = false
            config.personality = .shy
            config.walkOrSleepOnly = walkOrSleepOnly
            let start = CGPoint(x: 420, y: 260)
            let controller = DuckController(
                position: start,
                minX: 50, maxX: 1200, minY: 40, maxY: 800,
                groundY: nil, pointsPerUnit: 0.72, config: config, seed: 23
            )
            controller.perform(.wander)
            controller.updateCursor(CGPoint(x: start.x - 40, y: start.y + 30))
            run(controller, seconds: 180) { _ in
                let p = controller.world.position
                #expect(abs(p.x - start.x) < 0.001)
                #expect(abs(p.y - start.y) < 0.001)
            }
        }
    }

    @Test func stayAwakeNeverSleepsAndWakesWhenEnabled() {
        for walkOrSleepOnly in [false, true] {
            var config = DuckConfig()
            config.allowSleep = false
            config.walkOrSleepOnly = walkOrSleepOnly
            let controller = DuckController(
                position: CGPoint(x: 400, y: 200),
                minX: 50, maxX: 1200, minY: 40, maxY: 800,
                groundY: nil, pointsPerUnit: 0.72, config: config, seed: 29
            )
            controller.userIdleSeconds = { 500 }
            controller.perform(.sleep)
            run(controller, seconds: 240) { _ in
                #expect(!controller.isAsleep)
                #expect(controller.currentAnimationName != "sleep")
            }
        }

        // Enabling allowSleep = false mid-sleep wakes the duck up.
        let wakingController = makeController(seed: 31)
        wakingController.perform(.sleep)
        run(wakingController, seconds: 5)
        #expect(wakingController.isAsleep)
        wakingController.config.allowSleep = false
        wakingController.tick(dt: 1 / 30)
        #expect(!wakingController.isAsleep)
    }

    @Test func disablingRoamingStopsActiveWalkImmediately() {
        let controller = makeController(seed: 37)
        controller.perform(.wander)
        run(controller, seconds: 2)
        #expect(controller.currentAnimationName == "walk")
        controller.config.allowRoaming = false
        let stoppedPos = controller.world.position
        run(controller, seconds: 3) { _ in
            #expect(abs(controller.world.position.x - stoppedPos.x) < 0.001)
            #expect(abs(controller.world.position.y - stoppedPos.y) < 0.001)
        }
    }

    @Test func topStripWalksHorizontallyAtPinnedTopY() {
        let topY: CGFloat = 780
        let controller = DuckController(
            position: CGPoint(x: 600, y: topY),
            minX: 50, maxX: 1200, minY: topY, maxY: topY,
            groundY: topY, pointsPerUnit: 0.72, seed: 41
        )
        let startX = controller.world.position.x
        controller.perform(.wander)
        run(controller, seconds: 25) { _ in
            #expect(abs(controller.world.position.y - topY) < 0.001)
        }
        #expect(abs(controller.world.position.x - startX) > 100)
    }
}
