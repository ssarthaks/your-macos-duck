import DuckKit
import SceneKit
import SwiftUI

/// A live, self-contained duck preview showing any of the 3 duck styles.
struct DuckPreview: View {
    let style: DuckStyle
    let size: Double
    let speed: Double
    let personality: DuckPersonality
    @StateObject private var model = PreviewModel()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            switch style {
            case .shubaGif:
                Canvas { context, canvasSize in
                    model.advance(to: timeline.date, speed: speed, personality: personality, walkOrSleepOnly: true)
                    let scale = min(CGFloat(size) / 100, (canvasSize.height - 20) / GifDuckRenderer.heightUnits)
                    context.withCGContext { cg in
                        cg.translateBy(x: 0, y: canvasSize.height)
                        cg.scaleBy(x: 1, y: -1)
                        GifDuckRenderer.shared.draw(
                            in: cg,
                            state: model.state,
                            phase: model.gifPhase,
                            origin: CGPoint(x: canvasSize.width / 2, y: 14),
                            scale: scale
                        )
                    }
                }
            case .classicVector:
                Canvas { context, canvasSize in
                    model.advance(to: timeline.date, speed: speed, personality: personality, walkOrSleepOnly: false)
                    let renderer = DuckRenderer()
                    let scale = min(CGFloat(size) / 100, (canvasSize.height - 16) / DuckRenderer.heightUnits)
                    context.withCGContext { cg in
                        cg.translateBy(x: 0, y: canvasSize.height)
                        cg.scaleBy(x: 1, y: -1)
                        renderer.draw(
                            in: cg,
                            state: model.state,
                            origin: CGPoint(x: canvasSize.width / 2, y: 12),
                            scale: scale
                        )
                    }
                }
            case .white3D:
                Duck3DPreviewRepresentable(
                    date: timeline.date,
                    size: size,
                    speed: speed,
                    personality: personality,
                    model: model
                )
            }
        }
    }
}

/// Live SceneKit view for previewing the 3D white duck on the main thread.
private struct Duck3DPreviewRepresentable: NSViewRepresentable {
    let date: Date
    let size: Double
    let speed: Double
    let personality: DuckPersonality
    let model: PreviewModel

    @MainActor
    final class Coordinator {
        let duck3D = Duck3DScene()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = context.coordinator.duck3D.scene
        view.pointOfView = context.coordinator.duck3D.cameraNode
        view.backgroundColor = .clear
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        view.layer?.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.rendersContinuously = false
        view.isPlaying = false
        return view
    }

    func updateNSView(_ nsView: SCNView, context: Context) {
        model.advance(to: date, speed: speed, personality: personality, walkOrSleepOnly: false)
        let previewScale = clamp(CGFloat(size) / 76, 0.72, 1.32)
        context.coordinator.duck3D.apply(state: model.state, depthScale: previewScale)
        nsView.setNeedsDisplay(nsView.bounds)
    }
}

/// Runs a stationary duck brain for the preview.
@MainActor
final class PreviewModel: ObservableObject {
    private let controller = DuckController(position: .zero, minX: 0, maxX: 0, groundY: 0, pointsPerUnit: 1)
    private var last: Date?
    private(set) var gifPhase: Double = 0

    var state: DuckRenderState { controller.renderState }

    func advance(to date: Date, speed: Double, personality: DuckPersonality, walkOrSleepOnly: Bool) {
        var config = controller.config
        config.animationSpeed = speed
        config.personality = personality
        config.cursorReactions = false
        config.activityFrequency = 2
        config.walkOrSleepOnly = walkOrSleepOnly
        if config != controller.config { controller.config = config }
        let dt = last.map { min(max(date.timeIntervalSince($0), 0), 0.1) } ?? 1.0 / 30
        last = date
        controller.tick(dt: dt)
        let rate = GifDuckRenderer.playbackRate(for: controller.currentAnimationName)
        gifPhase += dt * (rate > 0 ? rate : 1.15) * speed
    }
}
