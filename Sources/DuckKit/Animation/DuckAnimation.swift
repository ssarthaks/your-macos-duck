import CoreGraphics

/// Base class for every duck animation.
///
/// Subclasses override `pose(dt:world:)` to produce a pose for the current frame. Animations must
/// start and end close to the neutral pose (or be blended by the `Animator`), and should wind
/// down gracefully when `requestFinish()` is called rather than stopping abruptly.
open class DuckAnimation {
    public let name: String
    /// Seconds since the animation began (already scaled by animation speed).
    public private(set) var elapsed: Double = 0
    public private(set) var finishRequested = false

    public init(name: String) { self.name = name }

    /// `true` once the animation has reached its natural end.
    open var isFinished: Bool { false }
    /// Whether the animation may be asked to wind down early (e.g. for a user interaction).
    open var isInterruptible: Bool { true }
    /// Whether the duck may glance at the cursor during this animation.
    open var allowsAttention: Bool { false }
    /// Whether the automatic blink overlay applies.
    open var allowsBlink: Bool { true }
    /// Preferred display refresh rate while this animation runs.
    open var frameRate: Float { 30 }
    /// A completely still pose — lets the host stop rendering once settled.
    open var isStill: Bool { false }

    open func begin(world: inout DuckWorld) {}

    open func pose(dt: Double, world: inout DuckWorld) -> DuckPose { .neutral }

    /// Asks the animation to finish as soon as it naturally can.
    open func requestFinish() { finishRequested = true }

    public final func step(dt: Double, world: inout DuckWorld) -> DuckPose {
        elapsed += dt
        return pose(dt: dt, world: &world)
    }
}

/// Smoothly moving head target used by several animations for glances and gazes.
struct HeadMotion {
    var yaw = Spring()
    var tilt = Spring()
    var neckX = Spring()
    var neckY = Spring()
    var target = Gaze.forward
    var smoothTime: Double = 0.22

    struct Gaze {
        var yaw: CGFloat
        var tilt: CGFloat
        var neck: CGPoint
        static let forward = Gaze(yaw: 0, tilt: 0, neck: .zero)
    }

    mutating func update(dt: Double) {
        yaw.update(toward: target.yaw, dt: dt, smoothTime: smoothTime)
        tilt.update(toward: target.tilt, dt: dt, smoothTime: smoothTime)
        neckX.update(toward: target.neck.x, dt: dt, smoothTime: smoothTime * 1.3)
        neckY.update(toward: target.neck.y, dt: dt, smoothTime: smoothTime * 1.3)
    }

    func apply(to pose: inout DuckPose, weight: CGFloat = 1) {
        pose.headYaw += yaw.value * weight
        pose.headTilt += tilt.value * weight
        pose.neck.x += neckX.value * weight
        pose.neck.y += neckY.value * weight
    }

    var isSettledForward: Bool {
        abs(yaw.value) < 0.01 && abs(tilt.value) < 0.01 && abs(neckX.value) < 0.05 && abs(neckY.value) < 0.05
    }

    /// A random, natural-looking glance.
    static func randomGlance(_ rng: inout SplitMix64, amplitude: CGFloat = 1) -> Gaze {
        let roll = rng.double(in: 0...1)
        switch roll {
        case ..<0.25: return Gaze(yaw: 0, tilt: rng.cg(in: -0.12...0.08) * amplitude, neck: CGPoint(x: 0, y: rng.cg(in: 0...1.2)))
        case ..<0.55: return Gaze(yaw: rng.cg(in: 0.28...0.55) * amplitude, tilt: rng.cg(in: -0.18...0.22) * amplitude, neck: .zero)
        case ..<0.72: return Gaze(yaw: rng.cg(in: 0.05...0.15) * amplitude, tilt: -rng.cg(in: 0.12...0.28) * amplitude, neck: CGPoint(x: 0, y: 1.5 * amplitude))
        case ..<0.86: return Gaze(yaw: rng.cg(in: 0.0...0.1), tilt: rng.cg(in: 0.12...0.25) * amplitude, neck: CGPoint(x: 1 * amplitude, y: -1 * amplitude))
        default: return Gaze(yaw: rng.cg(in: 0.72...0.86) * amplitude, tilt: rng.cg(in: -0.1...0.1), neck: CGPoint(x: -0.5, y: 0.5))
        }
    }
}
