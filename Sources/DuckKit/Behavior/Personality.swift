import CoreGraphics

/// Everything the duck can choose to do on its own.
public enum DuckActivity: String, CaseIterable, Codable, Sendable {
    case idle, walk, lookAround, peck, sit, preen, jump, excited, sleep
}

/// How a personality bends the default behavior.
public struct PersonalityProfile: Equatable, Sendable {
    /// Multiplies each activity's base weight (missing = 1).
    public var weightMultipliers: [DuckActivity: Double] = [:]
    /// Multiplies each activity's cooldown (missing = 1).
    public var cooldownScale: [DuckActivity: Double] = [:]
    /// Multiplies the quiet pause between activities.
    public var restScale: Double = 1
    /// Walking speed multiplier.
    public var walkSpeed: CGFloat = 1
    /// Multiplies how far the duck wanders.
    public var walkDistanceScale: CGFloat = 1
    /// Multiplies how long naps and sit-downs last.
    public var restfulDurationScale: Double = 1
    /// Chance that the duck glances at a nearby moving cursor.
    public var attentionChance: Double = 0.35
    /// Scurries away when the cursor comes close.
    public var fleesFromCursor = false

    public init(weightMultipliers: [DuckActivity: Double] = [:], cooldownScale: [DuckActivity: Double] = [:],
                restScale: Double = 1, walkSpeed: CGFloat = 1, walkDistanceScale: CGFloat = 1,
                restfulDurationScale: Double = 1, attentionChance: Double = 0.35, fleesFromCursor: Bool = false) {
        self.weightMultipliers = weightMultipliers
        self.cooldownScale = cooldownScale
        self.restScale = restScale
        self.walkSpeed = walkSpeed
        self.walkDistanceScale = walkDistanceScale
        self.restfulDurationScale = restfulDurationScale
        self.attentionChance = attentionChance
        self.fleesFromCursor = fleesFromCursor
    }

    public func weight(for activity: DuckActivity) -> Double { weightMultipliers[activity] ?? 1 }
    public func cooldown(for activity: DuckActivity) -> Double { cooldownScale[activity] ?? 1 }
}

/// Selectable duck personalities.
public enum DuckPersonality: String, CaseIterable, Codable, Identifiable, Sendable {
    case standard = "default"
    case lazy
    case curious
    case energetic
    case shy

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .standard: "Default"
        case .lazy: "Lazy Duck"
        case .curious: "Curious Duck"
        case .energetic: "Energetic Duck"
        case .shy: "Shy Duck"
        }
    }

    public var summary: String {
        switch self {
        case .standard: "A calm, balanced little duck."
        case .lazy: "Sleeps most of the time and rarely bothers to walk."
        case .curious: "Explores constantly, pecking and looking at everything."
        case .energetic: "Full of beans — jumps and dances a lot."
        case .shy: "Scurries away when your cursor comes close."
        }
    }

    public var symbolName: String {
        switch self {
        case .standard: "bird"
        case .lazy: "moon.zzz"
        case .curious: "magnifyingglass"
        case .energetic: "bolt"
        case .shy: "hand.raised"
        }
    }

    public var profile: PersonalityProfile {
        switch self {
        case .standard:
            return PersonalityProfile()
        case .lazy:
            return PersonalityProfile(
                weightMultipliers: [.sleep: 10, .sit: 3, .walk: 0.3, .jump: 0.25, .excited: 0.2, .lookAround: 0.6, .peck: 0.6],
                cooldownScale: [.sleep: 0.1, .sit: 0.4],
                restScale: 1.8,
                walkSpeed: 0.75,
                walkDistanceScale: 0.6,
                restfulDurationScale: 2.2,
                attentionChance: 0.15
            )
        case .curious:
            return PersonalityProfile(
                weightMultipliers: [.walk: 2.2, .lookAround: 2.5, .peck: 1.8, .sleep: 0.25, .sit: 0.5, .idle: 0.7],
                cooldownScale: [.lookAround: 0.5, .peck: 0.5],
                restScale: 0.55,
                walkSpeed: 1.1,
                walkDistanceScale: 1.4,
                restfulDurationScale: 0.6,
                attentionChance: 0.75
            )
        case .energetic:
            return PersonalityProfile(
                weightMultipliers: [.jump: 5, .excited: 5, .walk: 1.4, .sleep: 0.15, .sit: 0.4, .preen: 0.6, .idle: 0.6],
                cooldownScale: [.jump: 0.25, .excited: 0.2],
                restScale: 0.45,
                walkSpeed: 1.35,
                walkDistanceScale: 1.3,
                restfulDurationScale: 0.5,
                attentionChance: 0.5
            )
        case .shy:
            return PersonalityProfile(
                weightMultipliers: [.sit: 1.4, .preen: 1.3, .excited: 0.5, .jump: 0.6],
                restScale: 1.2,
                walkSpeed: 0.9,
                attentionChance: 0.2,
                fleesFromCursor: true
            )
        }
    }
}
