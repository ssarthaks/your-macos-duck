import CoreGraphics
import Foundation

@inline(__always) public func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

@inline(__always) public func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T { min(max(v, lo), hi) }

@inline(__always) public func clamp01(_ v: CGFloat) -> CGFloat { clamp(v, 0, 1) }

/// Progress (0...1) of `t` through the window `[start, start + duration]`.
@inline(__always) public func progress(_ t: Double, _ start: Double, _ duration: Double) -> CGFloat {
    guard duration > 0 else { return t >= start ? 1 : 0 }
    return clamp01(CGFloat((t - start) / duration))
}

public enum Ease {
    public static func smooth(_ t: CGFloat) -> CGFloat { let x = clamp01(t); return x * x * (3 - 2 * x) }
    public static func smoother(_ t: CGFloat) -> CGFloat { let x = clamp01(t); return x * x * x * (x * (x * 6 - 15) + 10) }
    public static func outCubic(_ t: CGFloat) -> CGFloat { let x = 1 - clamp01(t); return 1 - x * x * x }
    public static func inCubic(_ t: CGFloat) -> CGFloat { let x = clamp01(t); return x * x * x }
    public static func inOutSine(_ t: CGFloat) -> CGFloat { -(cos(.pi * clamp01(t)) - 1) / 2 }
    /// Rises 0→1→0 smoothly over the unit interval.
    public static func bump(_ t: CGFloat) -> CGFloat { let x = clamp01(t); return sin(.pi * x) }
}

/// Fade-in / fade-out envelope for an animation of `duration` seconds.
public func envelope(_ t: Double, duration: Double, fadeIn: Double, fadeOut: Double) -> CGFloat {
    let a = Ease.smooth(progress(t, 0, fadeIn))
    let b = 1 - Ease.smooth(progress(t, duration - fadeOut, fadeOut))
    return min(a, b)
}

/// Critically damped spring ("smooth damp"). Gives C1-continuous motion toward a moving target.
public struct Spring: Equatable {
    public var value: CGFloat
    public var velocity: CGFloat = 0

    public init(_ value: CGFloat = 0) { self.value = value }

    @discardableResult
    public mutating func update(toward target: CGFloat, dt: Double, smoothTime: Double) -> CGFloat {
        guard dt > 0 else { return value }
        let st = CGFloat(max(smoothTime, 0.0001))
        let omega = 2 / st
        let x = omega * CGFloat(dt)
        let decay = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)
        let change = value - target
        let temp = (velocity + omega * change) * CGFloat(dt)
        velocity = (velocity - omega * temp) * decay
        value = target + (change + temp) * decay
        return value
    }

    public func isSettled(at target: CGFloat, tolerance: CGFloat = 0.002) -> Bool {
        abs(value - target) < tolerance && abs(velocity) < tolerance * 10
    }
}

/// Small, fast, seedable PRNG so behavior can be reproduced in tests.
public struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }
    public init() { state = UInt64.random(in: .min ... .max) }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func double(in range: ClosedRange<Double>) -> Double { Double.random(in: range, using: &self) }
    public mutating func cg(in range: ClosedRange<CGFloat>) -> CGFloat { CGFloat.random(in: range, using: &self) }
    public mutating func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &self) < p }
    public mutating func int(in range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &self) }
}
