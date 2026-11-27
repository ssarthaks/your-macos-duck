import CoreGraphics
import Foundation

/// Geometry of one frame, in duck-local space (facing right, ground at y = 0).
public struct DuckLayout {
    public var silhouette: CGPath
    public var legs: [CGPath]
    /// Maps duck-local space to the drawing space passed to the renderer.
    public var rootTransform: CGAffineTransform
    public var headCenter: CGPoint

    /// Hit test in drawing space, with a little tolerance so the duck is easy to grab.
    public func contains(_ point: CGPoint, tolerance: CGFloat = 3) -> Bool {
        let local = point.applying(rootTransform.inverted())
        // Cheap rejection first: this runs on every mouse move and animation frame.
        var bounds = silhouette.boundingBoxOfPath
        for leg in legs { bounds = bounds.union(leg.boundingBoxOfPath) }
        guard bounds.insetBy(dx: -tolerance, dy: -tolerance).contains(local) else { return false }
        if silhouette.contains(local) { return true }
        for leg in legs where leg.contains(local) { return true }
        let padded = silhouette.copy(strokingWithWidth: tolerance * 2, lineCap: .round, lineJoin: .round, miterLimit: 4)
        return padded.contains(local)
    }
}

/// Draws the duckling procedurally from a `DuckPose`, so every body part animates smoothly.
public struct DuckRenderer {
    /// Size of the drawing canvas in duck units (scale by points-per-unit to get points).
    public static let canvasUnits = CGSize(width: 140, height: 136)
    /// Where the ground point (between the duck's feet) sits inside the canvas, in duck units.
    public static let groundAnchor = CGPoint(x: 70, y: 18)
    /// Half-width of the duck including its bill, used to keep it fully on screen.
    public static let halfWidthUnits: CGFloat = 50
    /// Approximate standing height of the duck in units.
    public static let heightUnits: CGFloat = 86

    public var palette: DuckPalette
    public var outlineWidth: CGFloat = 2.0

    public init(palette: DuckPalette = .duckling) {
        self.palette = palette
    }

    // MARK: Rig constants (rest pose, duck-local units)

    static let hipRest = CGPoint(x: -2, y: 18)
    static let neckBaseRest = CGPoint(x: 8, y: 42)
    static let headRest = CGPoint(x: 14, y: 63)
    static let headRadius: CGFloat = 17
    static let shoulderRest = CGPoint(x: 0, y: 32)
    static let crouchDrop: CGFloat = 10
    static let eyeAzimuth: CGFloat = 0.64

    struct Rig {
        var body: CGAffineTransform
        var headCenter: CGPoint
        var neckBase: CGPoint
        /// Rotation applied to head features (CoreGraphics angle, counter-clockwise positive).
        var headRotation: CGFloat
        /// Head yaw in radians (0 = profile, π/2 = facing viewer, π = looking back).
        var yaw: CGFloat
        var hipNear: CGPoint
        var hipFar: CGPoint
        var ankleNear: CGPoint
        var ankleFar: CGPoint
    }

    // MARK: - Public API

    public static func rootTransform(for state: DuckRenderState, origin: CGPoint, scale: CGFloat) -> CGAffineTransform {
        let pose = state.pose
        // Keep some width while turning so the duck never becomes a paper-thin card; the head
        // faces the viewer at the midpoint (see Animator), which hides the snap through zero.
        let facing = (state.facing < 0 ? -1 : 1) * (0.42 + 0.58 * min(abs(state.facing), 1))
        var t = CGAffineTransform(translationX: origin.x, y: origin.y)
        t = t.scaledBy(x: scale, y: scale)
        t = t.scaledBy(x: facing, y: 1)
        t = t.translatedBy(x: pose.shiftX, y: pose.lift)
        if abs(pose.rotation) > 0.0001 {
            t = t.translatedBy(x: 0, y: 32)
            t = t.rotated(by: pose.rotation)
            t = t.translatedBy(x: 0, y: -32)
        }
        t = t.scaledBy(x: 1 + 0.22 * pose.squash, y: 1 - 0.22 * pose.squash)
        return t
    }

    public func layout(for state: DuckRenderState, origin: CGPoint, scale: CGFloat) -> DuckLayout {
        let rig = makeRig(state.pose)
        return DuckLayout(
            silhouette: silhouette(rig: rig, pose: state.pose),
            legs: [legPath(hip: rig.hipNear, ankle: rig.ankleNear, toeAngle: state.pose.nearLeg.toeAngle),
                   legPath(hip: rig.hipFar, ankle: rig.ankleFar, toeAngle: state.pose.farLeg.toeAngle)],
            rootTransform: Self.rootTransform(for: state, origin: origin, scale: scale),
            headCenter: rig.headCenter
        )
    }

    /// Draws one frame. `origin` is the ground anchor (between the feet) in the context's coordinates.
    @discardableResult
    public func draw(in ctx: CGContext, state: DuckRenderState, origin: CGPoint, scale: CGFloat) -> DuckLayout {
        let pose = state.pose
        let rig = makeRig(pose)
        let root = Self.rootTransform(for: state, origin: origin, scale: scale)
        let body = silhouette(rig: rig, pose: pose)
        let nearLeg = legPath(hip: rig.hipNear, ankle: rig.ankleNear, toeAngle: pose.nearLeg.toeAngle)
        let farLeg = legPath(hip: rig.hipFar, ankle: rig.ankleFar, toeAngle: pose.farLeg.toeAngle)

        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)

        drawGroundShadow(ctx, state: state, origin: origin, scale: scale)

        ctx.concatenate(root)

        fillAndStroke(ctx, farLeg, fill: palette.farLeg)
        fillAndStroke(ctx, nearLeg, fill: palette.leg)

        if pose.wingAngle > 0.2 { drawFarWing(ctx, rig: rig, pose: pose) }

        drawBody(ctx, silhouette: body, rig: rig)
        drawWing(ctx, rig: rig, pose: pose)
        drawHeadFeatures(ctx, rig: rig, pose: pose)

        if pose.sleepiness > 0.01 { drawSleepZs(ctx, rig: rig, state: state) }

        return DuckLayout(silhouette: body, legs: [nearLeg, farLeg], rootTransform: root, headCenter: rig.headCenter)
    }

    /// A flat silhouette (body, head, bill, feet) for template images such as the menubar icon.
    /// Returns the outline path and the eye position, both in duck-local space.
    public func iconSilhouette(pose: DuckPose = .neutral) -> (path: CGPath, eye: CGPoint) {
        let rig = makeRig(pose)
        var path = silhouette(rig: rig, pose: pose)
        let (base, _) = headPoint(rig, azimuth: 0, elevation: -0.12, radius: 14.5)
        var bt = CGAffineTransform(translationX: base.x, y: base.y).rotated(by: rig.headRotation)
        if let upper = Self.upperBill.copy(using: &bt) { path = path.union(upper) }
        if let lower = Self.lowerBill.copy(using: &bt) { path = path.union(lower) }
        path = path.union(legPath(hip: rig.hipNear, ankle: rig.ankleNear, toeAngle: 0))
        path = path.union(legPath(hip: rig.hipFar, ankle: rig.ankleFar, toeAngle: 0))
        let (eye, _) = headPoint(rig, azimuth: Self.eyeAzimuth, elevation: 0.2, radius: 15)
        return (path, eye)
    }

    // MARK: - Rig

    func makeRig(_ pose: DuckPose) -> Rig {
        let drop = Self.crouchDrop * pose.crouch
        let hipNow = CGPoint(x: Self.hipRest.x, y: Self.hipRest.y + pose.bob - drop)
        var body = CGAffineTransform(translationX: hipNow.x, y: hipNow.y)
        body = body.rotated(by: -pose.bodyTilt)
        body = body.translatedBy(x: -Self.hipRest.x, y: -Self.hipRest.y)

        let head = CGPoint(x: Self.headRest.x + pose.neck.x, y: Self.headRest.y + pose.neck.y).applying(body)
        let neckBase = Self.neckBaseRest.applying(body)
        let tuck = 3 * pose.crouch
        let legDrop = pose.bob - drop
        return Rig(
            body: body,
            headCenter: head,
            neckBase: neckBase,
            headRotation: -(pose.bodyTilt + pose.headTilt),
            yaw: clamp(pose.headYaw, 0, 1) * .pi,
            hipNear: CGPoint(x: 0, y: 18 + legDrop),
            hipFar: CGPoint(x: 6, y: 19 + legDrop),
            ankleNear: CGPoint(x: 1 + pose.nearLeg.x + tuck, y: 4 + pose.nearLeg.lift),
            ankleFar: CGPoint(x: 7 + pose.farLeg.x + tuck, y: 4 + pose.farLeg.lift)
        )
    }

    /// Projects a point on the head sphere (azimuth measured from the bill direction toward the viewer).
    func headPoint(_ rig: Rig, azimuth: CGFloat, elevation: CGFloat, radius: CGFloat) -> (CGPoint, CGFloat) {
        let x = radius * cos(azimuth + rig.yaw) * cos(elevation)
        let y = radius * sin(elevation)
        let depth = sin(azimuth + rig.yaw) * cos(elevation)
        let r = rig.headRotation
        let p = CGPoint(x: x * cos(r) - y * sin(r), y: x * sin(r) + y * cos(r))
        return (CGPoint(x: rig.headCenter.x + p.x, y: rig.headCenter.y + p.y), depth)
    }

    // MARK: - Shapes

    static func bodyPath(tailWag: CGFloat) -> CGPath {
        let tipX: CGFloat = -35
        let tipY: CGFloat = 43 + tailWag * 8
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 25, y: 28))
        p.addCurve(to: CGPoint(x: 2, y: 11), control1: CGPoint(x: 26, y: 16), control2: CGPoint(x: 16, y: 11))
        p.addCurve(to: CGPoint(x: -24, y: 17), control1: CGPoint(x: -10, y: 11), control2: CGPoint(x: -19, y: 12))
        p.addCurve(to: CGPoint(x: tipX, y: tipY), control1: CGPoint(x: -30, y: 22), control2: CGPoint(x: -34, y: tipY - 10))
        p.addCurve(to: CGPoint(x: -21, y: 41), control1: CGPoint(x: -31, y: tipY), control2: CGPoint(x: -26, y: 41.5))
        p.addCurve(to: CGPoint(x: 6, y: 46), control1: CGPoint(x: -12, y: 43), control2: CGPoint(x: -2, y: 47))
        p.addCurve(to: CGPoint(x: 25, y: 28), control1: CGPoint(x: 18, y: 45), control2: CGPoint(x: 25, y: 38))
        p.closeSubpath()
        return p
    }

    /// Three-curl feather tuft on the crown, in head-local space (before yaw squeeze).
    static let tuft: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -5, y: 15.6))
        p.addQuadCurve(to: CGPoint(x: -8.5, y: 21.2), control: CGPoint(x: -9.4, y: 17.6))
        p.addQuadCurve(to: CGPoint(x: -3.0, y: 19.0), control: CGPoint(x: -5.2, y: 21.2))
        p.addQuadCurve(to: CGPoint(x: -0.8, y: 24.0), control: CGPoint(x: -2.4, y: 22.6))
        p.addQuadCurve(to: CGPoint(x: 2.2, y: 19.0), control: CGPoint(x: 2.4, y: 22.0))
        p.addQuadCurve(to: CGPoint(x: 6.6, y: 21.0), control: CGPoint(x: 5.0, y: 21.0))
        p.addQuadCurve(to: CGPoint(x: 5.0, y: 15.6), control: CGPoint(x: 7.2, y: 17.6))
        p.closeSubpath()
        return p
    }()

    func silhouette(rig: Rig, pose: DuckPose) -> CGPath {
        var bt = rig.body
        let body = Self.bodyPath(tailWag: pose.tailWag).copy(using: &bt)!

        let neckLine = CGMutablePath()
        neckLine.move(to: rig.neckBase)
        neckLine.addLine(to: CGPoint(x: rig.headCenter.x, y: rig.headCenter.y - 4))
        let neck = neckLine.copy(strokingWithWidth: 20, lineCap: .round, lineJoin: .round, miterLimit: 4)

        let r = Self.headRadius
        let head = CGPath(ellipseIn: CGRect(x: rig.headCenter.x - r, y: rig.headCenter.y - r * 0.96, width: 2 * r, height: 2 * r * 0.96), transform: nil)

        // The tuft sits on the crown; squeeze it horizontally as the head turns.
        let squeeze = max(0.45, abs(cos(rig.yaw)))
        var tt = CGAffineTransform(translationX: rig.headCenter.x, y: rig.headCenter.y)
            .rotated(by: rig.headRotation)
            .scaledBy(x: cos(rig.yaw) >= 0 ? squeeze : -squeeze, y: 1)
        let tuft = Self.tuft.copy(using: &tt)!

        return body.union(neck).union(head).union(tuft)
    }

    static let footPath: CGPath = {
        let f = CGMutablePath()
        f.move(to: CGPoint(x: -1.2, y: 0.9))
        f.addLine(to: CGPoint(x: -2.6, y: -1.6))
        f.addQuadCurve(to: CGPoint(x: -1.4, y: -3.0), control: CGPoint(x: -2.9, y: -3.0))
        f.addLine(to: CGPoint(x: 9.2, y: -3.0))
        f.addQuadCurve(to: CGPoint(x: 9.6, y: -1.4), control: CGPoint(x: 10.8, y: -2.4))
        f.addQuadCurve(to: CGPoint(x: 6.6, y: -1.3), control: CGPoint(x: 8.2, y: -0.5))
        f.addQuadCurve(to: CGPoint(x: 3.6, y: -0.8), control: CGPoint(x: 5.1, y: 0.1))
        f.addQuadCurve(to: CGPoint(x: -1.2, y: 0.9), control: CGPoint(x: 1.2, y: 1.0))
        f.closeSubpath()
        return f
    }()

    func legPath(hip: CGPoint, ankle: CGPoint, toeAngle: CGFloat) -> CGPath {
        let line = CGMutablePath()
        line.move(to: hip)
        line.addLine(to: ankle)
        let leg = line.copy(strokingWithWidth: 3.8, lineCap: .round, lineJoin: .round, miterLimit: 4)
        var ft = CGAffineTransform(translationX: ankle.x, y: ankle.y).rotated(by: toeAngle).scaledBy(x: 1.3, y: 1.3)
        let foot = Self.footPath.copy(using: &ft)!
        return leg.union(foot)
    }

    static let wingPath: CGPath = {
        let w = CGMutablePath()
        w.move(to: CGPoint(x: 4, y: 3))
        w.addCurve(to: CGPoint(x: -27, y: 6), control1: CGPoint(x: -4, y: 9), control2: CGPoint(x: -18, y: 9))
        // Scalloped feather tips along the trailing edge.
        w.addQuadCurve(to: CGPoint(x: -20, y: -1), control: CGPoint(x: -26, y: 0))
        w.addQuadCurve(to: CGPoint(x: -12, y: -6), control: CGPoint(x: -18, y: -6))
        w.addQuadCurve(to: CGPoint(x: -3, y: -9), control: CGPoint(x: -9, y: -10))
        w.addCurve(to: CGPoint(x: 4, y: 3), control1: CGPoint(x: 3, y: -8), control2: CGPoint(x: 6.5, y: -3))
        w.closeSubpath()
        return w
    }()

    static let wingFeathers: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -19.5, y: -0.6))
        p.addQuadCurve(to: CGPoint(x: -13, y: 2.8), control: CGPoint(x: -15.5, y: 1.6))
        p.move(to: CGPoint(x: -11.8, y: -5.6))
        p.addQuadCurve(to: CGPoint(x: -5.5, y: -1.2), control: CGPoint(x: -7.6, y: -3.6))
        return p
    }()

    static let upperBill: CGPath = {
        let u = CGMutablePath()
        u.move(to: CGPoint(x: -2, y: 5.0))
        u.addCurve(to: CGPoint(x: 15, y: 2.8), control1: CGPoint(x: 4, y: 5.8), control2: CGPoint(x: 10.5, y: 4.4))
        u.addCurve(to: CGPoint(x: 15, y: -1.2), control1: CGPoint(x: 17.8, y: 2.0), control2: CGPoint(x: 17.6, y: -1.2))
        u.addLine(to: CGPoint(x: -2, y: -0.6))
        u.closeSubpath()
        return u
    }()

    static let lowerBill: CGPath = {
        let l = CGMutablePath()
        l.move(to: CGPoint(x: -2, y: -0.6))
        l.addLine(to: CGPoint(x: 13.8, y: -1.2))
        l.addCurve(to: CGPoint(x: 11, y: -4.4), control1: CGPoint(x: 14.8, y: -3.0), control2: CGPoint(x: 13.4, y: -4.4))
        l.addCurve(to: CGPoint(x: -2, y: -4.8), control1: CGPoint(x: 6, y: -4.6), control2: CGPoint(x: 1, y: -5.2))
        l.closeSubpath()
        return l
    }()

    // MARK: - Drawing helpers

    private func fillAndStroke(_ ctx: CGContext, _ path: CGPath, fill: CGColor) {
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.addPath(path)
        ctx.setStrokeColor(palette.outline)
        ctx.setLineWidth(outlineWidth)
        ctx.strokePath()
    }

    private func drawGroundShadow(_ ctx: CGContext, state: DuckRenderState, origin: CGPoint, scale: CGFloat) {
        let pose = state.pose
        let k = 1 - min(max(pose.lift, 0) / 45, 0.55)
        let cx = origin.x + state.facing * (pose.shiftX - 3) * scale
        let rx = (27 + 2 * pose.crouch) * k * scale
        let ry = 3.8 * k * scale
        ctx.saveGState()
        ctx.setFillColor(palette.groundShadow.copy(alpha: palette.groundShadow.alpha * k) ?? palette.groundShadow)
        ctx.fillEllipse(in: CGRect(x: cx - rx, y: origin.y - ry - 0.5 * scale, width: 2 * rx, height: 2 * ry))
        ctx.restoreGState()
    }

    /// Flat cel shading (like the reference art) — much cheaper per frame than gradients.
    private func drawBody(_ ctx: CGContext, silhouette: CGPath, rig: Rig) {
        ctx.addPath(silhouette)
        ctx.setFillColor(palette.bodyTop)
        ctx.fillPath()

        ctx.saveGState()
        ctx.addPath(silhouette)
        ctx.clip()
        // Belly shade: a soft-edged band along the underside of the body.
        ctx.saveGState()
        ctx.concatenate(rig.body)
        ctx.setFillColor(palette.bodyBottom)
        ctx.fillEllipse(in: CGRect(x: -40, y: -14, width: 70, height: 36))
        ctx.setFillColor(palette.bodyShade)
        ctx.fillEllipse(in: CGRect(x: -34, y: -12, width: 56, height: 28))
        ctx.restoreGState()
        // Shadow where the head meets the body.
        let chin = CGPoint(x: rig.headCenter.x - 3, y: rig.headCenter.y - 18)
        ctx.setFillColor(palette.bodyShade)
        ctx.fillEllipse(in: CGRect(x: chin.x - 11, y: chin.y - 3.5, width: 22, height: 7))
        ctx.restoreGState()

        ctx.addPath(silhouette)
        ctx.setStrokeColor(palette.outline)
        ctx.setLineWidth(outlineWidth)
        ctx.strokePath()
    }

    private func wingTransform(_ rig: Rig, angle: CGFloat, offset: CGPoint = .zero, scale: CGFloat = 1) -> CGAffineTransform {
        rig.body
            .translatedBy(x: Self.shoulderRest.x + offset.x, y: Self.shoulderRest.y + offset.y)
            .rotated(by: -angle)
            .scaledBy(x: scale, y: scale)
    }

    private func drawFarWing(_ ctx: CGContext, rig: Rig, pose: DuckPose) {
        var t = wingTransform(rig, angle: pose.wingAngle * 1.05, offset: CGPoint(x: 6, y: 4), scale: 0.92)
        guard let wing = Self.wingPath.copy(using: &t) else { return }
        fillAndStroke(ctx, wing, fill: palette.farWing)
    }

    private func drawWing(_ ctx: CGContext, rig: Rig, pose: DuckPose) {
        var t = wingTransform(rig, angle: pose.wingAngle)
        guard let wing = Self.wingPath.copy(using: &t), let feathers = Self.wingFeathers.copy(using: &t) else { return }
        ctx.addPath(wing)
        ctx.setFillColor(palette.wingTop)
        ctx.fillPath()
        ctx.saveGState()
        ctx.addPath(wing)
        ctx.clip()
        ctx.concatenate(t)
        ctx.setFillColor(palette.wingBottom)
        ctx.fillEllipse(in: CGRect(x: -30, y: -16, width: 38, height: 15))
        ctx.restoreGState()

        ctx.addPath(feathers)
        ctx.setStrokeColor(palette.featherLine)
        ctx.setLineWidth(outlineWidth * 0.75)
        ctx.strokePath()

        ctx.addPath(wing)
        ctx.setStrokeColor(palette.outline)
        ctx.setLineWidth(outlineWidth)
        ctx.strokePath()
    }

    private func drawHeadFeatures(_ ctx: CGContext, rig: Rig, pose: DuckPose) {
        if palette.cheek.alpha > 0.01 {
            let (cheek, cheekDepth) = headPoint(rig, azimuth: 0.6, elevation: -0.22, radius: 14.5)
            if cheekDepth > 0.2 {
                ctx.saveGState()
                ctx.translateBy(x: cheek.x, y: cheek.y)
                ctx.rotate(by: rig.headRotation)
                let rx = 3.2 * cheekDepth
                ctx.setFillColor(palette.cheek)
                ctx.fillEllipse(in: CGRect(x: -rx, y: -1.8, width: 2 * rx, height: 3.6))
                ctx.restoreGState()
            }
        }

        for azimuth: CGFloat in [Self.eyeAzimuth, -Self.eyeAzimuth] {
            let (p, depth) = headPoint(rig, azimuth: azimuth, elevation: 0.2, radius: 15)
            if depth > 0.1 { drawEye(ctx, at: p, depth: depth, rotation: rig.headRotation, pose: pose) }
        }

        drawBill(ctx, rig: rig, pose: pose)
    }

    private func drawEye(_ ctx: CGContext, at p: CGPoint, depth: CGFloat, rotation: CGFloat, pose: DuckPose) {
        let fx = 0.45 + 0.55 * depth
        let open = clamp01(pose.eyeOpen)
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: p.x, y: p.y)
        ctx.rotate(by: rotation)

        if pose.happyEyes > 0.5 {
            let arc = CGMutablePath()
            arc.move(to: CGPoint(x: -3.0 * fx, y: -1.2))
            arc.addQuadCurve(to: CGPoint(x: 3.0 * fx, y: -1.2), control: CGPoint(x: 0, y: 3.6))
            ctx.addPath(arc)
            ctx.setStrokeColor(palette.outline)
            ctx.setLineWidth(outlineWidth)
            ctx.strokePath()
        } else if open < 0.2 {
            // Peaceful closed eye.
            let arc = CGMutablePath()
            arc.move(to: CGPoint(x: -3.2 * fx, y: 0.4))
            arc.addQuadCurve(to: CGPoint(x: 3.2 * fx, y: 0.4), control: CGPoint(x: 0, y: -2.6))
            ctx.addPath(arc)
            ctx.setStrokeColor(palette.outline)
            ctx.setLineWidth(outlineWidth)
            ctx.strokePath()
        } else {
            let rx = 3.3 * fx
            let ry = 4.2 * open
            let sclera = CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry)
            ctx.setFillColor(palette.sclera)
            ctx.fillEllipse(in: sclera)
            ctx.saveGState()
            ctx.addEllipse(in: sclera)
            ctx.clip()
            let pr = 2.3
            let pupil = CGRect(x: 0.9 * fx - pr * fx, y: -0.2 * open - pr * open * 1.1, width: 2 * pr * fx, height: 2 * pr * open * 1.1)
            ctx.setFillColor(palette.eye)
            ctx.fillEllipse(in: pupil)
            if open > 0.45 {
                ctx.setFillColor(palette.eyeHighlight)
                let r: CGFloat = 0.95
                ctx.fillEllipse(in: CGRect(x: 1.6 * fx - r, y: 0.9 * open - r, width: 2 * r, height: 2 * r))
            }
            ctx.restoreGState()
            ctx.addEllipse(in: sclera)
            ctx.setStrokeColor(palette.outline)
            ctx.setLineWidth(outlineWidth * 0.8)
            ctx.strokePath()
        }
    }

    private func drawBill(_ ctx: CGContext, rig: Rig, pose: DuckPose) {
        let (base, _) = headPoint(rig, azimuth: 0, elevation: -0.12, radius: 14.5)
        let ca = cos(rig.yaw)
        let sa = sin(rig.yaw)
        let open = clamp01(pose.beakOpen) * 0.5

        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: base.x, y: base.y)
        ctx.rotate(by: rig.headRotation)

        let sx = abs(ca) < 0.06 ? (ca < 0 ? -0.06 : 0.06) : ca
        let hinge = CGPoint(x: -1, y: -0.6)
        let hingeT = CGAffineTransform(translationX: hinge.x, y: hinge.y).rotated(by: -open).translatedBy(x: -hinge.x, y: -hinge.y)
        var lowerT = hingeT.concatenating(CGAffineTransform(scaleX: sx, y: 1))
        var upperT = CGAffineTransform(scaleX: sx, y: 1)
        guard let lower = Self.lowerBill.copy(using: &lowerT), var upper = Self.upperBill.copy(using: &upperT) else { return }

        // Red mouth visible between the mandibles when the bill opens (profile).
        if open > 0.02, abs(ca) > 0.3 {
            let mouth = CGMutablePath()
            mouth.move(to: CGPoint(x: -1, y: -0.6))
            mouth.addLine(to: CGPoint(x: 14.5, y: -1.2))
            mouth.addLine(to: CGPoint(x: 13.8, y: -1.2).applying(hingeT))
            mouth.closeSubpath()
            var st = CGAffineTransform(scaleX: sx, y: 1)
            if let m = mouth.copy(using: &st) {
                ctx.addPath(m)
                ctx.setFillColor(palette.mouth)
                ctx.fillPath()
            }
        }

        let w = 1 + 8.4 * sa
        let cx = 6.5 * ca
        if sa > 0.15 {
            // Seen from the front the bill reads as a broad, rounded paddle.
            let front = CGPath(ellipseIn: CGRect(x: cx - w, y: -5.0 - open * 3, width: 2 * w, height: 9.6 + open * 3), transform: nil)
            upper = upper.union(front)
        }

        fillAndStroke(ctx, lower, fill: palette.beakLower)
        fillAndStroke(ctx, upper, fill: palette.beakUpper)

        if abs(ca) > 0.3 {
            ctx.setFillColor(palette.nostril.copy(alpha: palette.nostril.alpha * abs(ca)) ?? palette.nostril)
            ctx.fillEllipse(in: CGRect(x: 4.2 * sx - 0.7, y: 2.2, width: 1.4, height: 0.9))
        }
        if sa > 0.4 {
            // Smiling mouth on the front-facing bill; opens into a red mouth.
            let mw = w * 0.78
            let depth = -2.4 - open * 9
            let mouth = CGMutablePath()
            mouth.move(to: CGPoint(x: cx - mw, y: -0.6))
            mouth.addQuadCurve(to: CGPoint(x: cx + mw, y: -0.6), control: CGPoint(x: cx, y: depth))
            if open > 0.02 {
                let fill = CGMutablePath()
                fill.addPath(mouth)
                fill.addQuadCurve(to: CGPoint(x: cx - mw, y: -0.6), control: CGPoint(x: cx, y: -0.2))
                ctx.addPath(fill)
                ctx.setFillColor(palette.mouth)
                ctx.fillPath()
            }
            ctx.addPath(mouth)
            ctx.setStrokeColor(palette.outline)
            ctx.setLineWidth(outlineWidth * 0.85)
            ctx.strokePath()
        }
    }

    private func drawSleepZs(_ ctx: CGContext, rig: Rig, state: DuckRenderState) {
        let mirror: CGFloat = state.facing < 0 ? -1 : 1
        let start = CGPoint(x: rig.headCenter.x + 8, y: rig.headCenter.y + 14)
        for i in 0..<3 {
            var p = (state.time * 0.4 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            if p < 0 { p += 1 }
            let t = CGFloat(p)
            let alpha = state.pose.sleepiness * sin(.pi * t)
            guard alpha > 0.02 else { continue }
            let size = 3.0 + 3.8 * t
            let pos = CGPoint(x: start.x + 4 + t * 10 + sin(t * 6) * 1.5, y: start.y + t * 18)
            ctx.saveGState()
            ctx.translateBy(x: pos.x, y: pos.y)
            ctx.scaleBy(x: mirror, y: 1)
            let z = CGMutablePath()
            z.move(to: CGPoint(x: -size / 2, y: size / 2))
            z.addLine(to: CGPoint(x: size / 2, y: size / 2))
            z.addLine(to: CGPoint(x: -size / 2, y: -size / 2))
            z.addLine(to: CGPoint(x: size / 2, y: -size / 2))
            ctx.addPath(z)
            ctx.setStrokeColor(palette.sleepZ.copy(alpha: alpha) ?? palette.sleepZ)
            ctx.setLineWidth(1.6)
            ctx.strokePath()
            ctx.restoreGState()
        }
    }
}
