import CoreGraphics

/// Something the duck did that the host app may want to react to (sounds, persistence…).
public enum DuckEvent: Equatable {
    case quack(pitch: Double)
    case flap
    case landed
    /// The duck finished moving; a good moment to persist its position.
    case positionCommitted
}

/// Shared mutable state that animations read and write while they run.
///
/// Positions are in global screen points (AppKit coordinates, y up). `position` is the ground
/// point between the duck's feet.
public struct DuckWorld {
    public var position: CGPoint
    /// Desired facing: +1 right, -1 left.
    public var facing: CGFloat = 1 {
        didSet { facing = facing < 0 ? -1 : 1 }
    }
    /// Rendered facing, animated toward `facing` so the duck turns around smoothly.
    public private(set) var facingScale: CGFloat = 1
    public var minX: CGFloat
    public var maxX: CGFloat
    public var minY: CGFloat
    public var maxY: CGFloat
    /// Ground line in "bottom of screen" mode; `nil` means the duck can roam anywhere on screen.
    public var groundY: CGFloat?
    /// Screen points per duck unit (duck size).
    public var pointsPerUnit: CGFloat
    /// Pointer velocity while the duck is being dragged, in points per second.
    public var dragVelocity: CGVector = .zero
    public var rng: SplitMix64
    public private(set) var events: [DuckEvent] = []

    private var turnFrom: CGFloat = 1
    private var turnProgress: CGFloat = 1
    private var turnTarget: CGFloat = 1

    public init(position: CGPoint, minX: CGFloat, maxX: CGFloat, minY: CGFloat = 0, maxY: CGFloat = 10_000,
                groundY: CGFloat?, pointsPerUnit: CGFloat, rng: SplitMix64 = SplitMix64()) {
        self.position = position
        self.minX = minX
        self.maxX = maxX
        self.minY = minY
        self.maxY = max(minY, maxY)
        self.groundY = groundY
        self.pointsPerUnit = pointsPerUnit
        self.rng = rng
    }

    public var isTurning: Bool { turnProgress < 1 }

    /// 0 when not turning, peaks at 1 halfway through a turn.
    public var turnAmount: CGFloat { isTurning ? sin(.pi * turnProgress) : 0 }

    public mutating func advanceTurn(dt: Double, duration: Double = 0.34) {
        if facing != turnTarget {
            turnTarget = facing
            turnFrom = facingScale
            turnProgress = 0
        }
        guard turnProgress < 1 else { return }
        turnProgress = min(1, turnProgress + CGFloat(dt / duration))
        facingScale = lerp(turnFrom, turnTarget, Ease.inOutSine(turnProgress))
    }

    /// Instantly faces a direction without animating (e.g. restoring state).
    public mutating func snapFacing(_ f: CGFloat) {
        facing = f
        turnTarget = facing
        facingScale = facing
        turnProgress = 1
    }

    public mutating func emit(_ event: DuckEvent) { events.append(event) }

    public mutating func drainEvents() -> [DuckEvent] {
        defer { events.removeAll(keepingCapacity: true) }
        return events
    }

    /// Converts a distance in duck units to points.
    public func points(_ units: CGFloat) -> CGFloat { units * pointsPerUnit }
}
