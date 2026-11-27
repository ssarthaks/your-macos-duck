import Foundation

/// Situation the engine considers when choosing the next activity.
public struct BehaviorContext: Equatable, Sendable {
    public var userIdleSeconds: Double
    public var hour: Int
    public var canWalk: Bool
    public var canSleep: Bool
    /// User setting: 0 = never walk, 1 = normal, 2 = walk a lot.
    public var walkingFrequency: Double

    public init(userIdleSeconds: Double = 0, hour: Int = 12, canWalk: Bool = true, canSleep: Bool = true, walkingFrequency: Double = 1) {
        self.userIdleSeconds = userIdleSeconds
        self.hour = hour
        self.canWalk = canWalk
        self.canSleep = canSleep
        self.walkingFrequency = walkingFrequency
    }
}

/// One activity the scheduler can pick, with its base probability weight and cooldown.
public struct BehaviorDefinition: Sendable {
    public var activity: DuckActivity
    public var baseWeight: Double
    /// Minimum seconds between two runs of this activity.
    public var cooldown: Double
    /// Situational multiplier.
    public var modifier: @Sendable (BehaviorContext) -> Double

    public init(_ activity: DuckActivity, weight: Double, cooldown: Double, modifier: @escaping @Sendable (BehaviorContext) -> Double = { _ in 1 }) {
        self.activity = activity
        self.baseWeight = weight
        self.cooldown = cooldown
        self.modifier = modifier
    }
}

/// Weighted-random scheduler: picks what the duck does next. It never repeats the previous
/// activity, respects per-activity cooldowns, and leaves calm pauses between activities.
public struct BehaviorEngine {
    public var definitions: [BehaviorDefinition]
    public var personality: PersonalityProfile
    public private(set) var lastActivity: DuckActivity?
    private var lastPerformed: [DuckActivity: Double] = [:]
    public var rng: SplitMix64

    public static let defaultDefinitions: [BehaviorDefinition] = [
        BehaviorDefinition(.idle, weight: 26, cooldown: 0),
        BehaviorDefinition(.walk, weight: 36, cooldown: 1.5) { ctx in ctx.canWalk ? max(0, ctx.walkingFrequency) : 0 },
        BehaviorDefinition(.lookAround, weight: 12, cooldown: 8),
        BehaviorDefinition(.peck, weight: 10, cooldown: 10),
        BehaviorDefinition(.sit, weight: 7, cooldown: 40) { ctx in ctx.userIdleSeconds > 120 ? 1.5 : 1 },
        BehaviorDefinition(.preen, weight: 6, cooldown: 30),
        BehaviorDefinition(.jump, weight: 5, cooldown: 45),
        BehaviorDefinition(.excited, weight: 4, cooldown: 90),
        BehaviorDefinition(.sleep, weight: 3, cooldown: 300) { ctx in
            guard ctx.canSleep else { return 0 }
            var m = 1.0
            if ctx.userIdleSeconds > 180 { m *= 8 }
            if ctx.hour >= 23 || ctx.hour < 6 { m *= 2.5 }
            return m
        },
    ]

    public init(definitions: [BehaviorDefinition] = BehaviorEngine.defaultDefinitions,
                personality: PersonalityProfile = PersonalityProfile(),
                rng: SplitMix64 = SplitMix64()) {
        self.definitions = definitions
        self.personality = personality
        self.rng = rng
    }

    /// Current effective weights (zero for the previous activity and for anything cooling down).
    public func weights(now: Double, context: BehaviorContext) -> [(DuckActivity, Double)] {
        definitions.map { def in
            if def.activity == lastActivity { return (def.activity, 0) }
            if let last = lastPerformed[def.activity], now - last < def.cooldown * personality.cooldown(for: def.activity) {
                return (def.activity, 0)
            }
            let w = def.baseWeight * def.modifier(context) * personality.weight(for: def.activity)
            return (def.activity, max(0, w))
        }
    }

    public mutating func chooseNext(now: Double, context: BehaviorContext) -> DuckActivity {
        let options = weights(now: now, context: context)
        let total = options.reduce(0) { $0 + $1.1 }
        var choice: DuckActivity = lastActivity == .idle ? .lookAround : .idle
        if total > 0 {
            var roll = rng.double(in: 0...total)
            for (activity, weight) in options where weight > 0 {
                choice = activity // falls back to the last positive option on rounding error
                if roll <= weight { break }
                roll -= weight
            }
        }
        record(choice, now: now)
        return choice
    }

    /// Notes that an activity ran (also used for user-triggered activities so cooldowns apply).
    public mutating func record(_ activity: DuckActivity, now: Double) {
        lastActivity = activity
        lastPerformed[activity] = now
    }

    /// Calm pause before the next activity. `activityFrequency`: 0.3 (calm) … 2 (lively).
    public mutating func restInterval(activityFrequency: Double) -> Double {
        var base = rng.double(in: 1.0...2.8)
        if rng.chance(0.1) { base *= rng.double(in: 1.6...2.2) }
        return base * personality.restScale / clamp(activityFrequency, 0.25, 2.5)
    }
}
