import AppKit
import Combine
import DuckKit

enum ScreenPositioning: String, CaseIterable, Identifiable {
    /// The duck roams freely anywhere across the screen and bounces when thrown.
    case free
    /// The duck walks left and right along the top of the screen.
    case top
    /// The duck walks left and right along the bottom of the screen (on top of the Dock).
    case bottom

    var id: String { rawValue }
    var title: String {
        switch self {
        case .free: "Anywhere on screen"
        case .top: "Top of the screen (left ↔ right)"
        case .bottom: "Bottom of the screen (left ↔ right)"
        }
    }

    var shortTitle: String {
        switch self {
        case .free: "Anywhere"
        case .top: "Top"
        case .bottom: "Bottom"
        }
    }
}

enum DuckSizePreset: Double, CaseIterable, Identifiable {
    case tiny = 36
    case mini = 45
    case small = 54
    case compact = 63
    case regular = 72

    var id: Double { rawValue }

    var title: String {
        switch self {
        case .tiny: "Tiny"
        case .mini: "Mini"
        case .small: "Small"
        case .compact: "Compact"
        case .regular: "Default"
        }
    }

    var menuTitle: String { "\(title) (\(Int(rawValue)) pt)" }
}

enum DisplayPreference: String, CaseIterable, Identifiable {
    /// Stays on whichever display it is on; drag it to move between displays.
    case current
    /// Always lives on the main display.
    case main

    var id: String { rawValue }
    var title: String {
        switch self {
        case .current: "Any display (drag to move)"
        case .main: "Main display only"
        }
    }
}

struct SavedPosition: Codable, Equatable {
    var x: Double
    var y: Double
    var facing: Double
}

/// User preferences, persisted in UserDefaults.
@MainActor
final class Preferences: ObservableObject {
    private let defaults: UserDefaults

    private enum Key {
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let duckStyle = "duckStyle"
        static let personality = "personality"
        static let autonomous = "autonomousBehavior"
        static let activityFrequency = "activityFrequency"
        static let walkingFrequency = "walkingFrequency"
        static let stayInPlace = "stayInPlace"
        static let stayAwake = "stayAwake"
        static let mouseInteraction = "mouseInteraction"
        static let cursorReactions = "cursorReactions"
        static let duckSize = "duckSize"
        static let animationSpeed = "animationSpeed"
        static let positioning = "screenPositioning"
        static let alwaysOnTop = "alwaysOnTop"
        static let display = "displayPreference"
        static let soundEnabled = "soundEnabled"
        static let volume = "volume"
        static let hideInFullScreen = "hideInFullScreen"
        static let pauseWhenInactive = "pauseWhenInactive"
        static let savedPosition = "savedPosition"
    }

    static let sizeRange: ClosedRange<Double> = 36...160
    static let speedRange: ClosedRange<Double> = 0.5...1.6

    @Published var hasCompletedOnboarding: Bool { didSet { defaults.set(hasCompletedOnboarding, forKey: Key.hasCompletedOnboarding) } }
    @Published var duckStyle: DuckStyle { didSet { defaults.set(duckStyle.rawValue, forKey: Key.duckStyle) } }
    @Published var personality: DuckPersonality { didSet { defaults.set(personality.rawValue, forKey: Key.personality) } }
    @Published var autonomousBehavior: Bool { didSet { defaults.set(autonomousBehavior, forKey: Key.autonomous) } }
    @Published var activityFrequency: Double { didSet { defaults.set(activityFrequency, forKey: Key.activityFrequency) } }
    @Published var walkingFrequency: Double { didSet { defaults.set(walkingFrequency, forKey: Key.walkingFrequency) } }
    @Published var stayInPlace: Bool { didSet { defaults.set(stayInPlace, forKey: Key.stayInPlace) } }
    @Published var stayAwake: Bool { didSet { defaults.set(stayAwake, forKey: Key.stayAwake) } }
    @Published var mouseInteraction: Bool { didSet { defaults.set(mouseInteraction, forKey: Key.mouseInteraction) } }
    @Published var cursorReactions: Bool { didSet { defaults.set(cursorReactions, forKey: Key.cursorReactions) } }
    @Published var duckSize: Double { didSet { defaults.set(duckSize, forKey: Key.duckSize) } }
    @Published var animationSpeed: Double { didSet { defaults.set(animationSpeed, forKey: Key.animationSpeed) } }
    @Published var positioning: ScreenPositioning { didSet { defaults.set(positioning.rawValue, forKey: Key.positioning) } }
    @Published var alwaysOnTop: Bool { didSet { defaults.set(alwaysOnTop, forKey: Key.alwaysOnTop) } }
    @Published var display: DisplayPreference { didSet { defaults.set(display.rawValue, forKey: Key.display) } }
    @Published var soundEnabled: Bool { didSet { defaults.set(soundEnabled, forKey: Key.soundEnabled) } }
    @Published var volume: Double { didSet { defaults.set(volume, forKey: Key.volume) } }
    @Published var hideInFullScreen: Bool { didSet { defaults.set(hideInFullScreen, forKey: Key.hideInFullScreen) } }
    @Published var pauseWhenInactive: Bool { didSet { defaults.set(pauseWhenInactive, forKey: Key.pauseWhenInactive) } }

    var savedPosition: SavedPosition? {
        get {
            guard let data = defaults.data(forKey: Key.savedPosition) else { return nil }
            return try? JSONDecoder().decode(SavedPosition.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Key.savedPosition)
            } else {
                defaults.removeObject(forKey: Key.savedPosition)
            }
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.hasCompletedOnboarding: false,
            Key.duckStyle: DuckStyle.shubaGif.rawValue,
            Key.personality: DuckPersonality.standard.rawValue,
            Key.autonomous: true,
            Key.activityFrequency: 1.0,
            Key.walkingFrequency: 1.0,
            Key.stayInPlace: false,
            Key.stayAwake: false,
            Key.mouseInteraction: true,
            Key.cursorReactions: true,
            Key.duckSize: 72.0,
            Key.animationSpeed: 1.0,
            Key.positioning: ScreenPositioning.free.rawValue,
            Key.alwaysOnTop: true,
            Key.display: DisplayPreference.current.rawValue,
            Key.soundEnabled: true,
            Key.volume: 0.35,
            Key.hideInFullScreen: true,
            Key.pauseWhenInactive: true,
        ])
        hasCompletedOnboarding = defaults.bool(forKey: Key.hasCompletedOnboarding)
        duckStyle = DuckStyle(rawValue: defaults.string(forKey: Key.duckStyle) ?? "") ?? .shubaGif
        personality = DuckPersonality(rawValue: defaults.string(forKey: Key.personality) ?? "") ?? .standard
        autonomousBehavior = defaults.bool(forKey: Key.autonomous)
        activityFrequency = clamp(defaults.double(forKey: Key.activityFrequency), 0.3, 2.0)
        walkingFrequency = clamp(defaults.double(forKey: Key.walkingFrequency), 0, 2)
        stayInPlace = defaults.bool(forKey: Key.stayInPlace)
        stayAwake = defaults.bool(forKey: Key.stayAwake)
        mouseInteraction = defaults.bool(forKey: Key.mouseInteraction)
        cursorReactions = defaults.bool(forKey: Key.cursorReactions)
        duckSize = clamp(defaults.double(forKey: Key.duckSize), Self.sizeRange.lowerBound, Self.sizeRange.upperBound)
        animationSpeed = clamp(defaults.double(forKey: Key.animationSpeed), Self.speedRange.lowerBound, Self.speedRange.upperBound)
        positioning = ScreenPositioning(rawValue: defaults.string(forKey: Key.positioning) ?? "") ?? .free
        alwaysOnTop = defaults.bool(forKey: Key.alwaysOnTop)
        display = DisplayPreference(rawValue: defaults.string(forKey: Key.display) ?? "") ?? .current
        soundEnabled = defaults.bool(forKey: Key.soundEnabled)
        volume = clamp(defaults.double(forKey: Key.volume), 0, 1)
        hideInFullScreen = defaults.bool(forKey: Key.hideInFullScreen)
        pauseWhenInactive = defaults.bool(forKey: Key.pauseWhenInactive)
    }

    /// Duck points per rig unit for the chosen size.
    var pointsPerUnit: CGFloat { CGFloat(duckSize) / 100 }
    var sizePreset: DuckSizePreset? { DuckSizePreset.allCases.first { abs($0.rawValue - duckSize) < 0.5 } }

    var duckConfig: DuckConfig {
        var c = DuckConfig()
        c.autonomous = autonomousBehavior
        c.activityFrequency = activityFrequency
        c.walkingFrequency = walkingFrequency
        c.animationSpeed = animationSpeed
        c.cursorReactions = cursorReactions
        c.personality = personality
        c.walkOrSleepOnly = (duckStyle == .shubaGif)
        c.allowRoaming = !stayInPlace
        c.allowSleep = !stayAwake
        return c
    }
}
