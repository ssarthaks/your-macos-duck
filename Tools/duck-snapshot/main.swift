import CoreGraphics
import DuckKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Developer tool.
//   duck-snapshot poses <dir>      key poses contact sheet
//   duck-snapshot frames <dir>     one strip per animation
//   duck-snapshot icon <iconset>   app icon PNGs for iconutil

let renderer = DuckRenderer()

func makeContext(width: Int, height: Int) -> CGContext {
    CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
              space: CGColorSpace(name: CGColorSpace.sRGB)!,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func writePNG(_ ctx: CGContext, to url: URL) {
    guard let image = ctx.makeImage(),
          let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("could not create image for \(url.path)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fatalError("could not write \(url.path)") }
    print("wrote \(url.path)")
}

/// Renders a horizontal strip of states on a soft background.
func renderStrip(_ states: [DuckRenderState], scale: CGFloat, to url: URL) {
    let cell = CGSize(width: DuckRenderer.canvasUnits.width * scale, height: DuckRenderer.canvasUnits.height * scale)
    let ctx = makeContext(width: Int(cell.width) * states.count, height: Int(cell.height))
    for (i, state) in states.enumerated() {
        let x = CGFloat(i) * cell.width
        ctx.setFillColor(i % 2 == 0 ? CGColor(srgbRed: 0.78, green: 0.84, blue: 0.9, alpha: 1)
                                    : CGColor(srgbRed: 0.74, green: 0.81, blue: 0.88, alpha: 1))
        ctx.fill(CGRect(x: x, y: 0, width: cell.width, height: cell.height))
        ctx.setFillColor(CGColor(srgbRed: 0.6, green: 0.68, blue: 0.75, alpha: 1))
        ctx.fill(CGRect(x: x, y: 0, width: cell.width, height: DuckRenderer.groundAnchor.y * scale))
        let origin = CGPoint(x: x + DuckRenderer.groundAnchor.x * scale, y: DuckRenderer.groundAnchor.y * scale)
        renderer.draw(in: ctx, state: state, origin: origin, scale: scale)
    }
    writePNG(ctx, to: url)
}

func posesSheet(dir: URL) {
    let n = DuckPose.neutral
    let poses: [DuckPose] = [
        n,
        n.with { $0.headYaw = 0.5; $0.beakOpen = 0.7 },
        n.with { $0.headYaw = 0.3 },
        n.with { $0.headYaw = 0.8 },
        n.with { $0.crouch = 1 },
        n.with { $0.bodyTilt = 0.28; $0.neck = CGPoint(x: 12, y: -22); $0.headTilt = 0.75 },
        n.with { $0.wingAngle = 1.0; $0.happyEyes = 1; $0.beakOpen = 0.8; $0.headYaw = 0.2 },
        n.with { $0.crouch = 1; $0.neck = CGPoint(x: -3, y: -8); $0.headTilt = 0.4; $0.headYaw = 0.15; $0.eyeOpen = 0; $0.sleepiness = 1 },
        n.with { $0.crouch = 1; $0.neck = CGPoint(x: -14, y: -9); $0.headTilt = 0.3; $0.headYaw = 0.92; $0.eyeOpen = 0; $0.sleepiness = 1 },
        n.with { $0.neck = CGPoint(x: -11, y: -9); $0.headYaw = 0.88; $0.headTilt = 0.55; $0.wingAngle = 0.22 },
    ]
    renderStrip(poses.map { DuckRenderState(pose: $0, facing: 1, time: 0.6) }, scale: 3, to: dir.appendingPathComponent("poses.png"))
    renderStrip([DuckRenderState(pose: n, facing: -1), DuckRenderState(pose: n.with { $0.headYaw = 0.5; $0.beakOpen = 0.6 }, facing: 1), DuckRenderState(pose: n.with { $0.headYaw = 0.5 }, facing: 0.1)],
                scale: 3, to: dir.appendingPathComponent("facing.png"))
}

func iconSet(dir: URL, sourceImageURL: URL? = nil) {
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let customImage: CGImage? = sourceImageURL.flatMap { url in
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }
    let sizes: [(String, Int)] = [
        ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
        ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
        ("icon_512x512", 512), ("icon_512x512@2x", 1024),
    ]
    for (name, px) in sizes {
        let s = CGFloat(px)
        let ctx = makeContext(width: px, height: px)
        let inset = s * 100 / 1024
        let rect = CGRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
        let corner = rect.width * 0.225
        let shape = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        // Soft drop shadow beneath the tile.
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.01), blur: s * 0.02, color: CGColor(gray: 0, alpha: 0.3))
        ctx.addPath(shape)
        ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        if let customImage {
            ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            ctx.fill(rect)
            ctx.interpolationQuality = .high
            let pad = rect.width * 0.06
            ctx.draw(customImage, in: rect.insetBy(dx: pad, dy: pad))
        } else {
            // Sky gradient with a grassy ground fallback.
            let sky = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [
                CGColor(srgbRed: 0.62, green: 0.84, blue: 0.98, alpha: 1),
                CGColor(srgbRed: 0.84, green: 0.94, blue: 1.0, alpha: 1),
            ] as CFArray, locations: [0, 1])!
            ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])
            let ground = rect.minY + rect.height * 0.24
            ctx.setFillColor(CGColor(srgbRed: 0.55, green: 0.8, blue: 0.47, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: rect.minX - rect.width * 0.2, y: rect.minY - rect.height * 0.5,
                                       width: rect.width * 1.4, height: (ground - rect.minY) * 2 + rect.height * 0.5))
            let scale = rect.width / 98
            renderer.draw(in: ctx, state: DuckRenderState(pose: DuckPose.neutral.with { $0.headYaw = 0.18 }),
                          origin: CGPoint(x: rect.midX - 2 * scale, y: ground), scale: scale)
        }
        ctx.restoreGState()
        writePNG(ctx, to: dir.appendingPathComponent("\(name).png"))
    }
}

let args = CommandLine.arguments
guard args.count >= 3 else {
    print("usage: duck-snapshot poses|frames|icon <dir> [source-png]")
    exit(1)
}
let dir = URL(fileURLWithPath: args[2])
try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
switch args[1] {
case "poses": posesSheet(dir: dir)
case "frames": framesSheet(dir: dir)
case "icon":
    let srcURL = args.count >= 4 ? URL(fileURLWithPath: args[3]) : nil
    iconSet(dir: dir, sourceImageURL: srcURL)
case "bench": bench()
default:
    print("unknown command \(args[1])")
    exit(1)
}
