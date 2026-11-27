import Testing
@testable import DuckKit

@Suite("Behavior engine")
struct BehaviorEngineTests {
    @Test func neverRepeatsTheSameActivityConsecutively() {
        var engine = BehaviorEngine(rng: SplitMix64(seed: 1))
        var previous: DuckActivity?
        var now = 0.0
        for _ in 0..<2_000 {
            let next = engine.chooseNext(now: now, context: BehaviorContext())
            #expect(next != previous)
            previous = next
            now += 5
        }
    }

    @Test func respectsCooldowns() {
        var engine = BehaviorEngine(rng: SplitMix64(seed: 2))
        var lastRun: [DuckActivity: Double] = [:]
        let cooldowns = Dictionary(uniqueKeysWithValues: BehaviorEngine.defaultDefinitions.map { ($0.activity, $0.cooldown) })
        var now = 0.0
        for _ in 0..<3_000 {
            let next = engine.chooseNext(now: now, context: BehaviorContext())
            if let last = lastRun[next] {
                #expect(now - last >= cooldowns[next]!)
            }
            lastRun[next] = now
            now += 3
        }
    }

    @Test func idleIsMoreCommonThanUnusualActions() {
        var engine = BehaviorEngine(rng: SplitMix64(seed: 3))
        var counts: [DuckActivity: Int] = [:]
        var now = 0.0
        for _ in 0..<5_000 {
            counts[engine.chooseNext(now: now, context: BehaviorContext()), default: 0] += 1
            now += 10
        }
        #expect(counts[.idle, default: 0] > counts[.jump, default: 0] * 3)
        #expect(counts[.walk, default: 0] > counts[.excited, default: 0] * 3)
    }

    @Test func doesNotWalkWithoutRoomOrWhenWalkingIsOff() {
        var engine = BehaviorEngine(rng: SplitMix64(seed: 4))
        for context in [BehaviorContext(canWalk: false), BehaviorContext(walkingFrequency: 0)] {
            var now = 0.0
            for _ in 0..<500 {
                #expect(engine.chooseNext(now: now, context: context) != .walk)
                now += 10
            }
        }
    }

    @Test func restIntervalScalesWithActivityFrequency() {
        var calm = BehaviorEngine(rng: SplitMix64(seed: 5))
        var lively = BehaviorEngine(rng: SplitMix64(seed: 5))
        let calmTotal = (0..<200).reduce(0.0) { acc, _ in acc + calm.restInterval(activityFrequency: 0.3) }
        let livelyTotal = (0..<200).reduce(0.0) { acc, _ in acc + lively.restInterval(activityFrequency: 2) }
        #expect(calmTotal > livelyTotal * 5)
    }

    // Walking is already the most common activity, and the no-repeat rule caps any activity's
    // share, so the curious duck's extra walking shows up as a smaller (but clear) increase.
    @Test(arguments: [
        (DuckPersonality.lazy, DuckActivity.sleep, 1.5),
        (DuckPersonality.energetic, DuckActivity.jump, 1.5),
        (DuckPersonality.energetic, DuckActivity.excited, 1.5),
        (DuckPersonality.curious, DuckActivity.lookAround, 1.5),
        (DuckPersonality.curious, DuckActivity.walk, 1.2),
    ])
    func personalitiesFavorTheirSignatureActivity(personality: DuckPersonality, activity: DuckActivity, factor: Double) {
        func share(_ p: DuckPersonality) -> Double {
            var engine = BehaviorEngine(personality: p.profile, rng: SplitMix64(seed: 9))
            var hits = 0
            var now = 0.0
            for _ in 0..<4_000 {
                if engine.chooseNext(now: now, context: BehaviorContext()) == activity { hits += 1 }
                now += 30
            }
            return Double(hits) / 4_000
        }
        #expect(share(personality) > share(.standard) * factor)
    }

    @Test func lazyDuckSleepsMostOfTheTime() {
        // Weight activities by how long they last: sleep dominates the lazy duck's day.
        var engine = BehaviorEngine(personality: DuckPersonality.lazy.profile, rng: SplitMix64(seed: 11))
        var sleepTime = 0.0, otherTime = 0.0
        var now = 0.0
        for _ in 0..<2_000 {
            let activity = engine.chooseNext(now: now, context: BehaviorContext())
            let rest = engine.restInterval(activityFrequency: 1)
            if activity == .sleep { sleepTime += 90 * 2.2 } else { otherTime += 8 }
            otherTime += rest
            now += 30
        }
        #expect(sleepTime > otherTime)
    }
}
