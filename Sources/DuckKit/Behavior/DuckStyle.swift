import Foundation

/// Selectable visual styles for the desktop duck.
public enum DuckStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    /// Primary: the animated dancing meme duck GIF.
    case memeGif = "meme_gif"
    /// Secondary: the original procedural vector duckling.
    case classicVector = "classic_vector"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .memeGif: "Shuba Duck"
        case .classicVector: "Cozy Duckling"
        }
    }

    public var badgeText: String {
        switch self {
        case .memeGif: "Primary"
        case .classicVector: "Secondary"
        }
    }

    public var tagline: String {
        switch self {
        case .memeGif: "The iconic dancing duck. Struts everywhere and bounces off walls when thrown."
        case .classicVector: "The classic procedural duckling with expressive moods and personalities."
        }
    }
}
