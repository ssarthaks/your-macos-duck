import AppKit
import CoreGraphics
import DuckKit
import Foundation
import ImageIO
import QuartzCore

/// Loads and renders the older animated white Shuba GIF duck:
/// walks cleanly like before, cannot eat, and falls down sideways (`90°`) with `z z Z` when sleeping.
final class GifDuckRenderer: @unchecked Sendable {
    static let shared = GifDuckRenderer()

    static let canvasUnits = CGSize(width: 156, height: 152)
    static let groundAnchor = CGPoint(x: 78, y: 22)
    static let halfWidthUnits: CGFloat = 42
    static let heightUnits: CGFloat = 90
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
    let visualCenterXRatio: CGFloat
    let bottomInsetRatio: CGFloat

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

    func frameIndex(phase: Double, state: DuckRenderState) -> Int {
        guard !frames.isEmpty else { return 0 }
        let anim = state.animationName
        if anim == "sleep" || anim == "still" || anim == "sit" {
            return min(4, frames.count - 1)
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

    static func playbackRate(for animationName: String) -> Double {
        switch animationName {
        case "still", "sleep", "sit": return 0
        case "rest", "idle", "lookAround": return 0.75
        case "walk": return 1.25
        case "react": return 1.5
        case "excited", "special", "jump": return 1.85
        case "held", "throw", "fall": return 2.2
        default: return 1.15
        }
    }

    func spriteSize(for frame: Frame, scale: CGFloat) -> CGSize {
        let aspect = CGFloat(frame.image.width) / CGFloat(max(frame.image.height, 1))
        let h = Self.spriteHeightUnits * scale
        return CGSize(width: h * aspect, height: h)
    }

    func spriteRect(for frame: Frame) -> CGRect {
        let size = spriteSize(for: frame, scale: 1)
        return CGRect(x: -visualCenterXRatio * size.width, y: -bottomInsetRatio * size.height, width: size.width, height: size.height)
    }

    /// Clean 2D transform matching the original walking Shuba duck, plus falling down `90°` when sleeping.
    func layerTransform(for state: DuckRenderState, scale: CGFloat) -> CATransform3D {
        let pose = state.pose
        let anim = state.animationName
        let facingSign: CGFloat = state.facing < 0 ? -1 : 1
        let isSleeping = anim == "sleep"
        let fallProgress = isSleeping ? clamp01(pose.crouch) : 0
        let breathScale = isSleeping ? (1 + 0.025 * CGFloat(sin(state.time * 1.4))) : 1

        // When sleeping, flop forward/sideways 90 degrees onto the floor and rest low on the ground.
        let sleepFallAngle: CGFloat = -(.pi / 2) * fallProgress
        let sleepDropY: CGFloat = 14 * fallProgress
        let spinAngle = pose.rotation + sleepFallAngle

        var t = CATransform3DIdentity
        t = CATransform3DTranslate(t, pose.shiftX * scale, (pose.lift + sleepDropY) * scale, 0)
        t = CATransform3DScale(t, facingSign, 1, 1)

        if abs(spinAngle) > 0.0001 {
            let pivotY: CGFloat = isSleeping ? 16 * scale : Self.heightUnits * 0.45 * scale
            t = CATransform3DTranslate(t, 0, pivotY, 0)
            t = CATransform3DRotate(t, spinAngle, 0, 0, 1)
            t = CATransform3DTranslate(t, 0, -pivotY, 0)
        }

        if abs(pose.bodyTilt) > 0.001 && !isSleeping {
            let pivotY = 16 * scale
            t = CATransform3DTranslate(t, 0, pivotY, 0)
            t = CATransform3DRotate(t, -pose.bodyTilt, 0, 0, 1)
            t = CATransform3DTranslate(t, 0, -pivotY, 0)
        }

        let sx = (1 + 0.22 * pose.squash) * breathScale
        let sy = (1 - 0.22 * pose.squash) / breathScale
        t = CATransform3DScale(t, sx, sy, 1)
        return t
    }

    func transform2D(for state: DuckRenderState, origin: CGPoint, scale: CGFloat) -> CGAffineTransform {
        let pose = state.pose
        let anim = state.animationName
        let facingSign: CGFloat = state.facing < 0 ? -1 : 1
        let isSleeping = anim == "sleep"
        let fallProgress = isSleeping ? clamp01(pose.crouch) : 0
        let breathScale = isSleeping ? (1 + 0.025 * CGFloat(sin(state.time * 1.4))) : 1
        let sleepFallAngle: CGFloat = -(.pi / 2) * fallProgress
        let sleepDropY: CGFloat = 14 * fallProgress
        let spinAngle = pose.rotation + sleepFallAngle

        var t = CGAffineTransform(translationX: origin.x, y: origin.y)
        t = t.scaledBy(x: scale, y: scale)
        t = t.translatedBy(x: pose.shiftX, y: pose.lift + sleepDropY)
        t = t.scaledBy(x: facingSign, y: 1)

        if abs(spinAngle) > 0.0001 {
            let pivotY: CGFloat = isSleeping ? 16 : Self.heightUnits * 0.45
            t = t.translatedBy(x: 0, y: pivotY)
            t = t.rotated(by: spinAngle)
            t = t.translatedBy(x: 0, y: -pivotY)
        }
        if abs(pose.bodyTilt) > 0.001 && !isSleeping {
            t = t.translatedBy(x: 0, y: 16)
            t = t.rotated(by: -pose.bodyTilt)
            t = t.translatedBy(x: 0, y: -16)
        }
        t = t.scaledBy(x: (1 + 0.22 * pose.squash) * breathScale, y: (1 - 0.22 * pose.squash) / breathScale)
        return t
    }

    func layout(for state: DuckRenderState, phase: Double, origin: CGPoint, scale: CGFloat) -> Layout {
        guard !frames.isEmpty else {
            return Layout(frameIndex: -1, spriteRect: .zero, transform: .identity)
        }
        let idx = frameIndex(phase: phase, state: state)
        let rect = spriteRect(for: frames[idx])
        return Layout(frameIndex: idx, spriteRect: rect, transform: transform2D(for: state, origin: origin, scale: scale))
    }

    /// Software CGContext draw path used by Settings / Onboarding previews.
    @discardableResult
    func draw(in ctx: CGContext, state: DuckRenderState, phase: Double, origin: CGPoint, scale: CGFloat) -> Layout {
        guard !frames.isEmpty else {
            return Layout(frameIndex: -1, spriteRect: .zero, transform: .identity)
        }
        let idx = frameIndex(phase: phase, state: state)
        let frame = frames[idx]
        let rect = spriteRect(for: frame)
        let root = transform2D(for: state, origin: origin, scale: scale)

        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.concatenate(root)
        ctx.interpolationQuality = .medium
        ctx.draw(frame.image, in: rect)

        if state.pose.sleepiness > 0.05 {
            drawSleepZs(ctx, state: state, topY: rect.maxY)
        }
        return Layout(frameIndex: idx, spriteRect: rect, transform: root)
    }

    func drawSleepZs(_ ctx: CGContext, state: DuckRenderState, topY: CGFloat) {
        let mirror: CGFloat = state.facing < 0 ? -1 : 1
        let start = CGPoint(x: 16, y: topY - 34)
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
