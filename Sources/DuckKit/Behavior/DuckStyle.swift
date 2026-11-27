import Foundation

/// Selectable duck options.
public enum DuckStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    /// Primary: real-time 3D white duck model rendered with SceneKit.
    case white3D = "white_3d"
    /// Secondary: the classic procedural 2D/2.5D vector duckling.
    case classicVector = "classic_vector"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .white3D: "3D White Duck"
        case .classicVector: "Cozy Duckling"
        }
    }

    public var badgeText: String {
        switch self {
        case .white3D: "Primary"
        case .classicVector: "Secondary"
        }
    }

    public var tagline: String {
        switch self {
        case .white3D: "Real-time 3D duck model with lighting, depth, shadows, and playful physics."
        case .classicVector: "The classic procedural vector duckling with expressive moods and personalities."
        }
    }
}
