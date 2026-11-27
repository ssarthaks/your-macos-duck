import CoreGraphics

/// Smoothly interpolates a list of `(time, value)` keys (times ascending).
func keyframes(_ t: Double, _ keys: [(Double, CGFloat)]) -> CGFloat {
    guard let first = keys.first else { return 0 }
    if t <= first.0 { return first.1 }
    for i in 1..<keys.count where t <= keys[i].0 {
        let a = keys[i - 1], b = keys[i]
        return lerp(a.1, b.1, Ease.smooth(progress(t, a.0, b.0 - a.0)))
    }
    return keys[keys.count - 1].1
}

/// Rises quickly then falls back: 0 → 1 at `peak` → 0 at 1.
func pulse(_ t: CGFloat, peak: CGFloat = 0.3) -> CGFloat {
    guard t > 0, t < 1 else { return 0 }
    return t < peak ? Ease.smooth(t / peak) : 1 - Ease.smooth((t - peak) / (1 - peak))
}
