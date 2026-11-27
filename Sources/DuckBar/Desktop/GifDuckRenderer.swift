import CoreGraphics
import DuckKit
import Foundation
import ImageIO

/// Loads and renders the animated Shuba Duck GIF with 3D turn squeeze, stride-locked stepping,
/// dynamic contact shadow, pose transforms, alpha hit-testing, and sleep Z's.
final class GifDuckRenderer: @unchecked Sendable {
    static let shared = GifDuckRenderer()

    static let canvasUnits = CGSize(width: 156, height: 152)
    static let groundAnchor = CGPoint(x: 78, y: 22)
    static let halfWidthUnits: CGFloat = 42
    static let heightUnits: CGFloat = 90
    /// Target height of the GIF sprite inside duck-unit space.
    private static let spriteHeightUnits: CGFloat = 96

    struct Frame {
        let image: CGImage
        let delay: Double
        let maskWidth: Int
        let maskHeight: Int
        let opaqueMask: [Bool]
    }

    struct Layout {
        let frameIndex: Int
        let spriteRect: CGRect
        let transform: CGAffineTransform

        func contains(_ point: CGPoint, in frames: [Frame], tolerance: CGFloat = 4) -> Bool {
            guard frameIndex >= 0, frameIndex < frames.count else { return false }
            let local = point.applying(transform.inverted())
            guard spriteRect.insetBy(dx: -tolerance, dy: -tolerance).contains(local) else { return false }
            let frame = frames[frameIndex]
            let u = (local.x - spriteRect.minX) / max(spriteRect.width, 1)
            let v = 1 - (local.y - spriteRect.minY) / max(spriteRect.height, 1)
            let cx = Int((u * CGFloat(frame.maskWidth)).rounded(.down))
            let cy = Int((v * CGFloat(frame.maskHeight)).rounded(.down))
            let pad = max(1, Int((tolerance / max(spriteRect.width, 1) * CGFloat(frame.maskWidth)).rounded(.up)))
            for dy in -pad...pad {
                let py = cy + dy
                guard py >= 0, py < frame.maskHeight else { continue }
                for dx in -pad...pad {
                    let px = cx + dx
                    guard px >= 0, px < frame.maskWidth else { continue }
                    if frame.opaqueMask[py * frame.maskWidth + px] { return true }
                }
            }
            return false
        }
    }

    let frames: [Frame]
    let totalDuration: Double
    /// Visual horizontal center (0...1) computed from opaque pixels so flipping left/right stays centered.
    private let visualCenterXRatio: CGFloat
    /// Visual bottom padding (0...1) so the duck's feet rest cleanly on `groundAnchor.y`.
    private let bottomInsetRatio: CGFloat

    private init() {
        guard let url = Self.locateGIF(),
              let data = try? Data(contentsOf: url),
              let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            self.frames = []
            self.totalDuration = 0.6
            self.visualCenterXRatio = 0.5
            self.bottomInsetRatio = 0
            return
        }

        let count = CGImageSourceGetCount(source)
        var loaded: [Frame] = []
        loaded.reserveCapacity(count)
        var duration = 0.0
        var sumMinX = 0.0
        var sumMaxX = 0.0
        var maxBottomY = 0.0

        for i in 0..<count {
            guard let img = CGImageSourceCreateImageAtIndex(source, i, nil) else { continue }
            let props = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [CFString: Any]
            let gifProps = props?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
            let rawDelay = (gifProps?[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
                ?? (gifProps?[kCGImagePropertyGIFDelayTime] as? Double)
                ?? 0.04
            let delay = max(rawDelay, 0.02)
            duration += delay

            let maskW = 64
            let maskH = max(1, Int((Double(maskW) * Double(img.height) / Double(max(img.width, 1))).rounded()))
            let (mask, bbox) = Self.buildMask(for: img, width: maskW, height: maskH)
            sumMinX += Double(bbox.minX) / Double(maskW)
            sumMaxX += Double(bbox.maxX) / Double(maskW)
            maxBottomY = max(maxBottomY, Double(bbox.maxY) / Double(maskH))

            loaded.append(Frame(image: img, delay: delay, maskWidth: maskW, maskHeight: maskH, opaqueMask: mask))
        }

        self.frames = loaded
        self.totalDuration = max(duration, 0.1)
        if !loaded.isEmpty {
            let avgCenter = (sumMinX + sumMaxX) / (2.0 * Double(loaded.count))
            self.visualCenterXRatio = CGFloat(avgCenter)
            self.bottomInsetRatio = CGFloat(max(0, 1.0 - maxBottomY))
        } else {
            self.visualCenterXRatio = 0.5
            self.bottomInsetRatio = 0
        }
    }

    private static func locateGIF() -> URL? {
        if let mainURL = Bundle.main.url(forResource: "shuba-duck", withExtension: "gif") {
            return mainURL
        }
        if let resourceBundleURL = Bundle.main.url(forResource: "DuckBar_DuckBar", withExtension: "bundle"),
           let bundle = Bundle(url: resourceBundleURL),
           let url = bundle.url(forResource: "shuba-duck", withExtension: "gif") {
            return url
        }
        return Bundle.module.url(forResource: "shuba-duck", withExtension: "gif")
    }

    private static func buildMask(for image: CGImage, width: Int, height: Int) -> ([Bool], (minX: Int, maxX: Int, maxY: Int)) {
        var mask = [Bool](repeating: false, count: width * height)
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return (mask, (0, width - 1, height - 1))
        }
        ctx.interpolationQuality = .low
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let ptr = ctx.data?.assumingMemoryBound(to: UInt8.self) else {
            return (mask, (0, width - 1, height - 1))
        }
        var minX = width
        var maxX = 0
        var maxY = 0
        for y in 0..<height {
            for x in 0..<width {
                let alpha = ptr[(y * width + x) * 4 + 3]
                if alpha > 24 {
                    mask[y * width + x] = true
                    minX = min(minX, x)
                    maxX = max(maxX, x)
                    maxY = max(maxY, y)
                }
            }
        }
        if minX > maxX { return (mask, (0, width - 1, height - 1)) }
        return (mask, (minX, maxX, maxY))
    }

    /// Maps the current animation state and stride phase to the appropriate GIF frame.
    /// Grounded idle/resting states plant both feet instead of marching in place.
    func frameIndex(phase: Double, state: DuckRenderState) -> Int {
        guard !frames.isEmpty else { return 0 }
        let anim = state.animationName
        switch anim {
        case "still", "sleep":
            return min(4, frames.count - 1)
        case "sit":
            return min(11, frames.count - 1)
        case "rest", "idle", "lookAround", "preen", "react":
            // Face toward the viewer/cursor on Frame 11 when attending or reacting; otherwise stand in 3/4 profile (Frame 4).
            let targetFrame = abs(state.pose.headYaw) > 0.3 ? 11 : 4
            return min(targetFrame, frames.count - 1)
        case "walk", "feed":
            // When paused at a mid-walk stop or turning in place, plant both feet cleanly.
            if abs(state.pose.tailWag) < 0.015 && abs(state.pose.bob) < 0.05 {
                let targetFrame = abs(state.pose.headYaw) > 0.3 ? 11 : 4
                return min(targetFrame, frames.count - 1)
            }
        default:
            break
        }

        var t = phase.truncatingRemainder(dividingBy: totalDuration)
        if t < 0 { t += totalDuration }
        var acc = 0.0
        for (idx, frame) in frames.enumerated() {
            acc += frame.delay
            if t <= acc { return idx }
        }
        return frames.count - 1
    }

    /// Time-based playback speed for non-walk active animations (dance, held, thrown, etc.).
    static func playbackRate(for animationName: String) -> Double {
        switch animationName {
        case "still", "sleep", "sit", "rest", "idle", "lookAround", "preen": return 0
        case "walk", "feed": return 0 // Driven by actual travel distance on screen so feet never slip.
        case "react": return 0
        case "excited", "special", "jump": return 1.85
        case "held", "throw", "fall": return 2.2
        default: return 1.0
        }
    }

    func spriteRect(for frame: Frame) -> CGRect {
        let aspect = CGFloat(frame.image.width) / CGFloat(max(frame.image.height, 1))
        let h = Self.spriteHeightUnits
        let w = h * aspect
        let originX = -visualCenterXRatio * w
        let originY = -bottomInsetRatio * h
        return CGRect(x: originX, y: originY, width: w, height: h)
    }

    func transform(for state: DuckRenderState, origin: CGPoint, scale: CGFloat) -> CGAffineTransform {
        let pose = state.pose
        let anim = state.animationName
        let isWalking = (anim == "walk" || anim == "feed") && (abs(pose.tailWag) >= 0.015 || abs(pose.bob) >= 0.05)
        // Smooth 3D turn squeeze through 0 when turning left <-> right.
        let facing = (state.facing < 0 ? -1 : 1) * (0.38 + 0.62 * min(abs(state.facing), 1))
        let isPecking = anim == "peck" || anim == "feed"
        let crouchScale = 1 - 0.16 * pose.crouch
        let isResting = anim == "rest" || anim == "idle" || anim == "lookAround" || anim == "sleep"
        let breathScale = isResting ? (1 + 0.022 * CGFloat(sin(state.time * 1.8))) : 1
        let stepLift = isWalking ? max(0, pose.bob) * 2.4 : 0
        let waddleRoll = isWalking ? pose.tailWag * 0.16 : 0
        let idleSwayTilt = (anim == "lookAround" || anim == "idle") ? pose.headTilt * 0.35 : 0

        var t = CGAffineTransform(translationX: origin.x, y: origin.y)
        t = t.scaledBy(x: scale, y: scale)
        t = t.scaledBy(x: facing, y: 1)
        t = t.translatedBy(x: pose.shiftX, y: pose.lift + stepLift)

        let totalRotation = pose.rotation + waddleRoll
        if abs(totalRotation) > 0.0001 {
            t = t.translatedBy(x: 0, y: Self.heightUnits * 0.45)
            t = t.rotated(by: totalRotation)
            t = t.translatedBy(x: 0, y: -Self.heightUnits * 0.45)
        }

        let walkLean: CGFloat = isWalking ? 0.08 : 0
        let tilt = pose.bodyTilt + walkLean + idleSwayTilt + (isPecking && !isWalking ? 0.18 * abs(CGFloat(sin(state.time * 7))) : 0)
        if abs(tilt) > 0.001 {
            t = t.translatedBy(x: 0, y: 16)
            t = t.rotated(by: -tilt)
            t = t.translatedBy(x: 0, y: -16)
        }
        t = t.scaledBy(
            x: (1 + 0.22 * pose.squash) * breathScale,
            y: (1 - 0.22 * pose.squash) * crouchScale / breathScale
        )
        return t
    }

    @discardableResult
    func draw(in ctx: CGContext, state: DuckRenderState, phase: Double, origin: CGPoint, scale: CGFloat) -> Layout {
        guard !frames.isEmpty else {
            return Layout(frameIndex: -1, spriteRect: .zero, transform: .identity)
        }
        let idx = frameIndex(phase: phase, state: state)
        let frame = frames[idx]
        let rect = spriteRect(for: frame)
        let root = transform(for: state, origin: origin, scale: scale)

        ctx.saveGState()
        defer { ctx.restoreGState() }

        drawGroundShadow(ctx, state: state, origin: origin, scale: scale)

        ctx.concatenate(root)
        ctx.interpolationQuality = .high
        ctx.draw(frame.image, in: rect)

        if state.pose.sleepiness > 0.05 {
            drawSleepZs(ctx, state: state, topY: rect.maxY)
        }
        return Layout(frameIndex: idx, spriteRect: rect, transform: root)
    }

    private func drawGroundShadow(_ ctx: CGContext, state: DuckRenderState, origin: CGPoint, scale: CGFloat) {
        let lift = max(0, state.pose.lift)
        let shrink = 1 / (1 + lift / 65)
        let alpha = 0.20 / (1 + lift / 40)
        let rx = 24 * scale * shrink
        let ry = 5.5 * scale * shrink
        ctx.saveGState()
        ctx.setFillColor(CGColor(gray: 0, alpha: alpha))
        ctx.fillEllipse(in: CGRect(x: origin.x - rx, y: origin.y - ry * 0.45, width: rx * 2, height: ry * 2))
        ctx.restoreGState()
    }

    private func drawSleepZs(_ ctx: CGContext, state: DuckRenderState, topY: CGFloat) {
        let mirror: CGFloat = state.facing < 0 ? -1 : 1
        let start = CGPoint(x: 10, y: topY - 12)
        for i in 0..<3 {
            var p = (state.time * 0.4 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            if p < 0 { p += 1 }
            let t = CGFloat(p)
            let alpha = state.pose.sleepiness * sin(.pi * t)
            guard alpha > 0.02 else { continue }
            let size = 3.5 + 4.2 * t
            let pos = CGPoint(x: start.x + 4 + t * 12 + sin(t * 6) * 1.5, y: start.y + t * 20)
            ctx.saveGState()
            ctx.translateBy(x: pos.x, y: pos.y)
            ctx.scaleBy(x: mirror, y: 1)
            let z = CGMutablePath()
            z.move(to: CGPoint(x: -size / 2, y: size / 2))
            z.addLine(to: CGPoint(x: size / 2, y: size / 2))
            z.addLine(to: CGPoint(x: -size / 2, y: -size / 2))
            z.addLine(to: CGPoint(x: size / 2, y: -size / 2))
            ctx.addPath(z)
            ctx.setStrokeColor(CGColor(srgbRed: 0.28, green: 0.34, blue: 0.46, alpha: alpha))
            ctx.setLineWidth(1.8)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.strokePath()
            ctx.restoreGState()
        }
    }
}
