import Foundation

/// Selectable duck options: Primary (Shuba GIF), Secondary (Yellow Duckling), Ternary (3D White Duck).
public enum DuckStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    /// Primary: the classic animated white Shuba GIF duck (keeps walking or falls down to sleep).
    case shubaGif = "shuba_gif"
    /// Secondary: the procedural 2D/2.5D yellow vector duckling.
    case classicVector = "classic_vector"
    /// Ternary: the real-time SceneKit 3D white duck model.
    case white3D = "white_3d"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .shubaGif: "Shuba Duck"
        case .classicVector: "Yellow Duckling"
        case .white3D: "3D White Duck"
        }
    }

    public var badgeText: String {
        switch self {
        case .shubaGif: "Primary"
        case .classicVector: "Secondary"
        case .white3D: "Ternary"
        }
    }

    public var tagline: String {
        switch self {
        case .shubaGif: "The iconic white dancing duck — keeps walking or flops down to sleep."
        case .classicVector: "The classic yellow duckling with expressive moods and personalities."
        case .white3D: "Real-time 3D duck model with lighting, soft shadows, and playful physics."
        }
    }
}
