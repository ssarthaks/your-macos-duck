import AppKit
import DuckKit

/// Draws the active duck style (Shuba GIF duck or classic vector duck) and forwards mouse events to the stage.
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

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.contentsGravity = .resize
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("DuckBar duck")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isOpaque: Bool { false }
    override var isFlipped: Bool { false }
    // Render ourselves and hand the layer a finished image: avoids AppKit recording the drawing
    // into a display list and replaying it every frame.
    override var wantsUpdateLayer: Bool { true }

    private var bitmap: CGContext?

    override func updateLayer() {
        guard let layer else { return }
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

        switch duckStyle {
        case .memeGif:
            let anchor = GifDuckRenderer.groundAnchor
            let origin = CGPoint(x: anchor.x * pixelScale, y: anchor.y * pixelScale)
            let drawn = gifRenderer.draw(in: ctx, state: renderState, phase: gifPhase, origin: origin, scale: drawScale)
            gifLayoutCache = GifDuckRenderer.Layout(
                frameIndex: drawn.frameIndex,
                spriteRect: drawn.spriteRect,
                transform: drawn.transform.concatenating(pointScaleAdjust)
            )
            vectorLayoutCache = nil
        case .classicVector:
            let origin = CGPoint(x: DuckRenderer.groundAnchor.x * pixelScale, y: DuckRenderer.groundAnchor.y * pixelScale)
            var drawn = vectorRenderer.draw(in: ctx, state: renderState, origin: origin, scale: drawScale)
            // Keep hit testing in view points rather than pixels.
            drawn.rootTransform = drawn.rootTransform.concatenating(pointScaleAdjust)
            vectorLayoutCache = drawn
            gifLayoutCache = nil
        }

        layer.contentsScale = backing
        layer.contents = ctx.makeImage()
    }

    /// Hit test against the duck's actual shape (point in this view's coordinates).
    func containsDuck(_ point: CGPoint) -> Bool {
        switch duckStyle {
        case .memeGif:
            guard let gifLayoutCache else { return false }
            return gifLayoutCache.contains(point, in: gifRenderer.frames, tolerance: 5)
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
