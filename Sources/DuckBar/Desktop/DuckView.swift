import AppKit
import DuckKit
import QuartzCore

/// Draws the active duck style (GPU-accelerated 3D Shuba GIF duck or classic vector duck)
/// and forwards mouse events on the duck's body to the stage.
@MainActor
final class DuckView: NSView {
    var renderState = DuckRenderState()
    var duckStyle: DuckStyle = .memeGif
    var gifPhase: Double = 0
    var scale: CGFloat = 1
    var depthScale: CGFloat = 1
    weak var stage: DuckStage?

    private let vectorRenderer = DuckRenderer()
    private let gifRenderer = GifDuckRenderer.shared
    private var vectorLayoutCache: DuckLayout?
    private var gifLayoutCache: GifDuckRenderer.Layout?

    // GPU sublayers used for zero-lag 60fps 3D rendering of the Shuba GIF duck.
    private let gifShadowLayer = CALayer()
    private let gifSpriteLayer = CALayer()
    private var lastGifFrameIndex: Int = -1
    private var bitmap: CGContext?

    private static let disabledLayerActions: [String: CAAction] = [
        "position": NSNull(),
        "bounds": NSNull(),
        "transform": NSNull(),
        "contents": NSNull(),
        "opacity": NSNull(),
        "cornerRadius": NSNull(),
        "hidden": NSNull(),
    ]

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.contentsGravity = .resize

        gifShadowLayer.actions = Self.disabledLayerActions
        gifShadowLayer.backgroundColor = NSColor.black.cgColor
        gifShadowLayer.isHidden = true

        gifSpriteLayer.actions = Self.disabledLayerActions
        gifSpriteLayer.contentsGravity = .resize
        gifSpriteLayer.isDoubleSided = true
        gifSpriteLayer.minificationFilter = .trilinear
        gifSpriteLayer.magnificationFilter = .trilinear
        gifSpriteLayer.anchorPoint = CGPoint(x: gifRenderer.visualCenterXRatio, y: gifRenderer.bottomInsetRatio)
        gifSpriteLayer.isHidden = true

        layer?.addSublayer(gifShadowLayer)
        layer?.addSublayer(gifSpriteLayer)

        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("DuckBar duck")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isOpaque: Bool { false }
    override var isFlipped: Bool { false }
    override var wantsUpdateLayer: Bool { true }

    /// Fast per-frame update called directly from the display link.
    func applyFrame() {
        switch duckStyle {
        case .memeGif:
            updateGifLayers()
            // Only fall back to bitmap layer if sleeping Z's need drawing on top.
            if renderState.pose.sleepiness > 0.05 {
                needsDisplay = true
            } else if layer?.contents != nil {
                layer?.contents = nil
            }
        case .classicVector:
            gifShadowLayer.isHidden = true
            gifSpriteLayer.isHidden = true
            lastGifFrameIndex = -1
            needsDisplay = true
        }
    }

    private func updateGifLayers() {
        let effectiveScale = scale * depthScale
        let origin = CGPoint(
            x: GifDuckRenderer.groundAnchor.x * scale,
            y: GifDuckRenderer.groundAnchor.y * scale
        )
        let frames = gifRenderer.frames
        guard !frames.isEmpty else { return }

        let idx = gifRenderer.frameIndex(phase: gifPhase, state: renderState)
        let frame = frames[idx]
        let size = gifRenderer.spriteSize(for: frame, scale: effectiveScale)

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        gifShadowLayer.isHidden = false
        gifSpriteLayer.isHidden = false

        if idx != lastGifFrameIndex {
            gifSpriteLayer.contents = frame.image
            lastGifFrameIndex = idx
        }
        gifSpriteLayer.contentsScale = window?.backingScaleFactor ?? 2
        gifSpriteLayer.bounds = CGRect(origin: .zero, size: size)
        gifSpriteLayer.position = origin
        gifSpriteLayer.transform = gifRenderer.transform3D(for: renderState, scale: effectiveScale)

        let lift = max(0, renderState.pose.lift)
        let shrink = 1 / (1 + lift / 65)
        let shadowW = 48 * effectiveScale * shrink
        let shadowH = 10.5 * effectiveScale * shrink
        let facingSign: CGFloat = renderState.facing < 0 ? -1 : 1
        gifShadowLayer.bounds = CGRect(x: 0, y: 0, width: shadowW, height: shadowH)
        gifShadowLayer.cornerRadius = shadowH / 2
        gifShadowLayer.position = CGPoint(
            x: origin.x + renderState.pose.shiftX * facingSign * effectiveScale,
            y: origin.y + 1.5 * effectiveScale
        )
        gifShadowLayer.opacity = Float(0.20 / (1 + lift / 40))

        CATransaction.commit()

        gifLayoutCache = gifRenderer.layout(for: renderState, phase: gifPhase, origin: origin, scale: effectiveScale)
        vectorLayoutCache = nil
    }

    override func updateLayer() {
        guard let layer else { return }
        if duckStyle == .memeGif {
            updateGifLayers()
            guard renderState.pose.sleepiness > 0.05 else {
                layer.contents = nil
                return
            }
            // Draw only the floating sleep Z's into the overlay bitmap.
            let backing = window?.backingScaleFactor ?? 2
            let width = Int((bounds.width * backing).rounded())
            let height = Int((bounds.height * backing).rounded())
            guard width > 0, height > 0 else { return }
            let space = window?.screen?.colorSpace?.cgColorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
            if bitmap?.width != width || bitmap?.height != height || bitmap?.colorSpace != space {
                bitmap = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                   space: space,
                                   bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
            }
            guard let ctx = bitmap else { return }
            ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
            let pixelScale = scale * depthScale * backing
            let origin = CGPoint(x: GifDuckRenderer.groundAnchor.x * scale * backing, y: GifDuckRenderer.groundAnchor.y * scale * backing)
            ctx.saveGState()
            ctx.translateBy(x: origin.x, y: origin.y)
            ctx.scaleBy(x: pixelScale, y: pixelScale)
            gifRenderer.drawSleepZs(ctx, state: renderState, topY: GifDuckRenderer.heightUnits)
            ctx.restoreGState()
            layer.contentsScale = backing
            layer.contents = ctx.makeImage()
            return
        }

        gifShadowLayer.isHidden = true
        gifSpriteLayer.isHidden = true
        lastGifFrameIndex = -1

        let backing = window?.backingScaleFactor ?? 2
        let width = Int((bounds.width * backing).rounded())
        let height = Int((bounds.height * backing).rounded())
        guard width > 0, height > 0 else { return }
        // Render in the display's own color space so CoreAnimation doesn't convert every frame.
        let space = window?.screen?.colorSpace?.cgColorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        if bitmap?.width != width || bitmap?.height != height || bitmap?.colorSpace != space {
            bitmap = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                               space: space,
                               bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        }
        guard let ctx = bitmap else { return }
        ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
        let pixelScale = scale * backing
        let drawScale = pixelScale * depthScale
        let pointScaleAdjust = CGAffineTransform(scaleX: 1 / backing, y: 1 / backing)

        let origin = CGPoint(x: DuckRenderer.groundAnchor.x * pixelScale, y: DuckRenderer.groundAnchor.y * pixelScale)
        var drawn = vectorRenderer.draw(in: ctx, state: renderState, origin: origin, scale: drawScale)
        // Keep hit testing in view points rather than pixels.
        drawn.rootTransform = drawn.rootTransform.concatenating(pointScaleAdjust)
        vectorLayoutCache = drawn
        gifLayoutCache = nil

        layer.contentsScale = backing
        layer.contents = ctx.makeImage()
    }

    /// Hit test against the duck's actual shape (point in this view's coordinates).
    func containsDuck(_ point: CGPoint) -> Bool {
        switch duckStyle {
        case .memeGif:
            guard let gifLayoutCache else { return false }
            return gifLayoutCache.contains(point, in: gifRenderer.frames, tolerance: 6)
        case .classicVector:
            guard let vectorLayoutCache else { return false }
            return vectorLayoutCache.contains(point, tolerance: 3)
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = superview.map { convert(point, from: $0) } ?? point
        return containsDuck(local) ? self : nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) { stage?.mouseDown(event) }
    override func mouseDragged(with event: NSEvent) { stage?.mouseDragged(event) }
    override func mouseUp(with event: NSEvent) { stage?.mouseUp(event) }
    override func rightMouseDown(with event: NSEvent) { stage?.rightMouseDown(event, in: self) }
}

/// Borderless, transparent, non-activating panel that never takes keyboard focus.
final class DuckPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
