import CoreGraphics

/// Colors used to draw the duck. Swap a palette to create variants (e.g. accessories, seasonal looks).
public struct DuckPalette {
    public var outline: CGColor
    public var bodyTop: CGColor
    public var bodyBottom: CGColor
    public var bodyShade: CGColor
    public var wingTop: CGColor
    public var wingBottom: CGColor
    public var farWing: CGColor
    public var featherLine: CGColor
    public var beakUpper: CGColor
    public var beakLower: CGColor
    public var nostril: CGColor
    public var mouth: CGColor
    public var leg: CGColor
    public var farLeg: CGColor
    public var eye: CGColor
    public var sclera: CGColor
    public var eyeHighlight: CGColor
    public var cheek: CGColor
    public var groundShadow: CGColor
    public var sleepZ: CGColor

    /// Sunny yellow duckling with an orange bill and feet.
    public static let duckling = DuckPalette(
        outline: rgb(0x1F1A17),
        bodyTop: rgb(0xFFE45C),
        bodyBottom: rgb(0xFFC526),
        bodyShade: rgb(0xF2A007, 0.42),
        wingTop: rgb(0xFFE666),
        wingBottom: rgb(0xFFC92E),
        farWing: rgb(0xF2B21A),
        featherLine: rgb(0x1F1A17, 0.85),
        beakUpper: rgb(0xFF9B1F),
        beakLower: rgb(0xF07C12),
        nostril: rgb(0xB8520A, 0.85),
        mouth: rgb(0xD9443C),
        leg: rgb(0xFF9B1F),
        farLeg: rgb(0xE9800F),
        eye: rgb(0x1A1514),
        sclera: rgb(0xFFFFFF),
        eyeHighlight: rgb(0xFFFFFF),
        cheek: rgb(0xFF8A3D, 0.0),
        groundShadow: rgb(0x000000, 0.16),
        sleepZ: rgb(0x6E7891)
    )

    public static let classic = duckling
}

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}
