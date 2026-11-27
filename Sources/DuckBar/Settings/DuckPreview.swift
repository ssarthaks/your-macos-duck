import DuckKit
import SwiftUI

/// A live, self-contained duck preview showing either the Shuba GIF duck or the vector duckling.
struct DuckPreview: View {
    let style: DuckStyle
    let size: Double
    let speed: Double
    let personality: DuckPersonality
    @StateObject private var model = PreviewModel()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            Canvas { context, canvasSize in
                model.advance(to: timeline.date, speed: speed, personality: personality)
                switch style {
                case .memeGif:
                    let gif = GifDuckRenderer.shared
                    let scale = min(CGFloat(size) / 100, (canvasSize.height - 20) / GifDuckRenderer.heightUnits)
                    context.withCGContext { cg in
                        cg.translateBy(x: 0, y: canvasSize.height)
                        cg.scaleBy(x: 1, y: -1)
                        gif.draw(
                            in: cg,
                            state: model.state,
                            phase: model.gifPhase,
                            origin: CGPoint(x: canvasSize.width / 2, y: 14),
                            scale: scale
                        )
                    }
                case .classicVector:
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
            }
        }
    }
}

/// Runs a stationary duck brain for the preview (it can't walk away inside the settings window).
@MainActor
final class PreviewModel: ObservableObject {
    private let controller = DuckController(position: .zero, minX: 0, maxX: 0, groundY: 0, pointsPerUnit: 1)
    private var last: Date?
    private(set) var gifPhase: Double = 0

    var state: DuckRenderState { controller.renderState }

    func advance(to date: Date, speed: Double, personality: DuckPersonality) {
        var config = controller.config
        config.animationSpeed = speed
        config.personality = personality
        config.cursorReactions = false
        // Livelier than the real duck so the preview shows some personality.
        config.activityFrequency = 2
        if config != controller.config { controller.config = config }
        let dt = last.map { min(date.timeIntervalSince($0), 0.1) } ?? 1.0 / 30
        last = date
        controller.tick(dt: dt)
        let rate = GifDuckRenderer.playbackRate(for: controller.currentAnimationName)
        let activeRate = rate > 0 ? rate : (controller.currentAnimationName == "walk" ? 1.35 : 0.85)
        gifPhase += dt * activeRate * speed
    }
}
