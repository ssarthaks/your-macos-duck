import CoreGraphics

/// Pose of a single leg, relative to its rest position. Units are "duck units" (the duck is ~76 units tall).
public struct LegPose: Equatable {
    /// Horizontal foot offset (positive = forward).
    public var x: CGFloat = 0
    /// Foot lift above the ground.
    public var lift: CGFloat = 0
    /// Rotation of the foot (negative = toes pointing down).
    public var toeAngle: CGFloat = 0

    public init(x: CGFloat = 0, lift: CGFloat = 0, toeAngle: CGFloat = 0) {
        self.x = x; self.lift = lift; self.toeAngle = toeAngle
    }
}

/// Every articulation of the duck rig. Animations produce poses; the renderer draws them.
///
/// Coordinates are in the duck's local space, facing right, with the ground at y = 0.
public struct DuckPose: Equatable {
    /// Whole-body horizontal shift (dance sway, shaking).
    public var shiftX: CGFloat = 0
    /// Whole-body vertical offset (jumping).
    public var lift: CGFloat = 0
    /// Whole-body rotation around center, radians (used when thrown/tumbling).
    public var rotation: CGFloat = 0
    /// Squash & stretch: positive = squashed (wider, shorter), negative = stretched.
    public var squash: CGFloat = 0
    /// Upper body vertical offset relative to the legs (walking bob, breathing).
    public var bob: CGFloat = 0
    /// 0 = standing, 1 = sitting (body lowered, legs folded).
    public var crouch: CGFloat = 0
    /// Body pitch around the hips, radians (positive = leaning forward / nose down).
    public var bodyTilt: CGFloat = 0
    /// Head offset from its rest position, in body space.
    public var neck: CGPoint = .zero
    /// Head pitch, radians (positive = nose down).
    public var headTilt: CGFloat = 0
    /// Head turn: 0 = profile looking forward, 0.5 = looking at the viewer, 1 = looking backwards.
    public var headYaw: CGFloat = 0
    /// 1 = eyes open, 0 = closed.
    public var eyeOpen: CGFloat = 1
    /// 0...1 blend toward happy "^ ^" eyes.
    public var happyEyes: CGFloat = 0
    /// 0...1 bill opening.
    public var beakOpen: CGFloat = 0
    /// Wing raise, radians (positive = wing tip up).
    public var wingAngle: CGFloat = 0
    /// Tail tip offset (positive = up).
    public var tailWag: CGFloat = 0
    public var nearLeg = LegPose()
    public var farLeg = LegPose()
    /// 0...1 visibility of the floating "z" letters.
    public var sleepiness: CGFloat = 0
    /// Breathing amplitude multiplier used by the animator's breathing overlay.
    public var breath: CGFloat = 1

    public init() {}

    public static let neutral = DuckPose()

    // MARK: - Vector form (used for interpolation and springs)

    public static let componentCount = 24

    public var components: [CGFloat] {
        [shiftX, lift, squash, bob, crouch, bodyTilt, neck.x, neck.y, headTilt, headYaw,
         eyeOpen, happyEyes, beakOpen, wingAngle, tailWag,
         nearLeg.x, nearLeg.lift, nearLeg.toeAngle, farLeg.x, farLeg.lift, farLeg.toeAngle,
         sleepiness, breath, rotation]
    }

    public init(components c: [CGFloat]) {
        precondition(c.count == DuckPose.componentCount)
        shiftX = c[0]; lift = c[1]; squash = c[2]; bob = c[3]; crouch = c[4]; bodyTilt = c[5]
        neck = CGPoint(x: c[6], y: c[7]); headTilt = c[8]; headYaw = c[9]
        eyeOpen = c[10]; happyEyes = c[11]; beakOpen = c[12]; wingAngle = c[13]; tailWag = c[14]
        nearLeg = LegPose(x: c[15], lift: c[16], toeAngle: c[17])
        farLeg = LegPose(x: c[18], lift: c[19], toeAngle: c[20])
        sleepiness = c[21]; breath = c[22]; rotation = c[23]
    }

    public func interpolated(to other: DuckPose, _ t: CGFloat) -> DuckPose {
        if t <= 0 { return self }
        if t >= 1 { return other }
        let a = components, b = other.components
        var out = [CGFloat](repeating: 0, count: a.count)
        for i in 0..<a.count { out[i] = lerp(a[i], b[i], t) }
        return DuckPose(components: out)
    }

    /// Returns a copy with `mutate` applied — handy for building key poses inline.
    public func with(_ mutate: (inout DuckPose) -> Void) -> DuckPose {
        var copy = self
        mutate(&copy)
        return copy
    }
}

/// Drives every pose component with a critically damped spring so animations can simply set
/// target poses and get smooth, natural transitions between them.
public struct PoseSpring {
    private var springs: [Spring]

    public init(_ pose: DuckPose = .neutral) {
        springs = pose.components.map { Spring($0) }
    }

    public var pose: DuckPose { DuckPose(components: springs.map(\.value)) }

    @discardableResult
    public mutating func update(toward target: DuckPose, dt: Double, smoothTime: Double) -> DuckPose {
        let t = target.components
        for i in 0..<springs.count { springs[i].update(toward: t[i], dt: dt, smoothTime: smoothTime) }
        return pose
    }

    public mutating func reset(to pose: DuckPose) {
        springs = pose.components.map { Spring($0) }
    }

    public func isSettled(at target: DuckPose, tolerance: CGFloat = 0.01) -> Bool {
        let t = target.components
        for i in 0..<springs.count where !springs[i].isSettled(at: t[i], tolerance: tolerance) { return false }
        return true
    }
}

/// Everything the renderer needs for one frame.
public struct DuckRenderState: Equatable {
    public var pose: DuckPose
    /// Horizontal facing in -1...1. Passes through 0 while the duck turns around.
    public var facing: CGFloat
    /// Seconds, used for ambient effects such as the floating "z"s.
    public var time: Double
    /// Name of the active animation (e.g. "walk", "sleep", "excited", "throw").
    public var animationName: String

    public init(pose: DuckPose = .neutral, facing: CGFloat = 1, time: Double = 0, animationName: String = "") {
        self.pose = pose; self.facing = facing; self.time = time; self.animationName = animationName
    }
}
