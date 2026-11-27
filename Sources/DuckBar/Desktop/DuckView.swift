import AppKit
import DuckKit
import SceneKit

/// Transparent SCNView that lets AppKit route mouse events directly through `DuckView.hitTest`.
private final class NonInteractiveSCNView: SCNView {
    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Draws the active duck style:
/// - `white3D` (Primary): real-time GPU SceneKit 3D white duck model (`Duck3DScene`).
/// - `classicVector` (Secondary): classic procedural 2D/2.5D vector duckling (`DuckRenderer`).
@MainActor
final class DuckView: NSView {
    var renderState = DuckRenderState()
    var duckStyle: DuckStyle = .white3D
    var scale: CGFloat = 1
    var depthScale: CGFloat = 1
    weak var stage: DuckStage?

    private let duck3D = Duck3DScene()
    private let scnView: NonInteractiveSCNView
    private let vectorRenderer = DuckRenderer()
    private var vectorLayoutCache: DuckLayout?
    private var bitmap: CGContext?

    override init(frame frameRect: NSRect) {
        scnView = NonInteractiveSCNView(frame: NSRect(origin: .zero, size: frameRect.size))
        super.init(frame: frameRect)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.contentsGravity = .resize

        scnView.autoresizingMask = [.width, .height]
        scnView.scene = duck3D.scene
        scnView.pointOfView = duck3D.cameraNode
        scnView.backgroundColor = .clear
        scnView.wantsLayer = true
        scnView.layer?.backgroundColor = NSColor.clear.cgColor
        scnView.layer?.isOpaque = false
        scnView.antialiasingMode = .multisampling4X
        scnView.rendersContinuously = false
        scnView.isPlaying = false
        addSubview(scnView)

        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("DuckBar duck")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isOpaque: Bool { false }
    override var isFlipped: Bool { false }
    override var wantsUpdateLayer: Bool { true }

    /// Fast per-frame update called from the display link.
    func applyFrame() {
        switch duckStyle {
        case .white3D:
            if scnView.isHidden { scnView.isHidden = false }
            if layer?.contents != nil { layer?.contents = nil }
            duck3D.apply(state: renderState, depthScale: depthScale)
            scnView.setNeedsDisplay(scnView.bounds)
        case .classicVector:
            if !scnView.isHidden { scnView.isHidden = true }
            needsDisplay = true
        }
    }

    override func updateLayer() {
        guard let layer else { return }
        if duckStyle == .white3D {
            if scnView.isHidden { scnView.isHidden = false }
            layer.contents = nil
            duck3D.apply(state: renderState, depthScale: depthScale)
            scnView.setNeedsDisplay(scnView.bounds)
            return
        }

        if !scnView.isHidden { scnView.isHidden = true }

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

        layer.contentsScale = backing
        layer.contents = ctx.makeImage()
    }

    /// Hit test against the duck's actual shape (point in this view's coordinates).
    func containsDuck(_ point: CGPoint) -> Bool {
        switch duckStyle {
        case .white3D:
            guard bounds.contains(point) else { return false }
            let options: [SCNHitTestOption: Any] = [
                .categoryBitMask: Duck3DScene.duckMeshCategory,
                .ignoreHiddenNodes: true,
                .searchMode: SCNHitTestSearchMode.closest.rawValue,
            ]
            let p = convert(point, to: scnView)
            if !scnView.hitTest(p, options: options).isEmpty { return true }
            let tol: CGFloat = 4
            for (dx, dy) in [(tol, 0), (-tol, 0), (0, tol), (0, -tol)] as [(CGFloat, CGFloat)] {
                if !scnView.hitTest(CGPoint(x: p.x + dx, y: p.y + dy), options: options).isEmpty {
                    return true
                }
            }
            return false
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
