// Draws Reword's app icon and writes every macOS size into the AppIcon asset catalog,
// plus a 1024px preview. Original artwork: a speech bubble holding the Reword mark
// (three text lines and a curved "reword" arrow), white on the app's blue.
//
// Usage: swift scripts/make-icon.swift [repo-root]
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath)
let iconset = root.appendingPathComponent("Reword/Resources/Assets.xcassets/AppIcon.appiconset")
let preview = root.appendingPathComponent("docs/icon-preview.png")

// The app's accent blue from Theme.swift / design D-92 (--accent #007aff), and a deeper shade for the gradient.
let blueTop = NSColor(srgbRed: 0.16, green: 0.56, blue: 1.0, alpha: 1)     // lighter #298FFF
let blueBottom = NSColor(srgbRed: 0.0, green: 0.38, blue: 0.86, alpha: 1)  // deeper  #0061DB
let accent = NSColor(srgbRed: 0.0, green: 0.478, blue: 1.0, alpha: 1)      // #007AFF

/// Draws the icon on a 1024 grid into the current context (y up).
func drawIcon(in ctx: CGContext) {
    // macOS icon grid: 824×824 rounded square centred on 1024, corner radius ~185, soft shadow below.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: NSColor.black.withAlphaComponent(0.28).cgColor)
    blueBottom.setFill()
    shape.fill()
    ctx.restoreGState()

    ctx.saveGState()
    shape.addClip()
    NSGradient(starting: blueTop, ending: blueBottom)!.draw(in: body, angle: -90)
    // A faint top highlight, like the system icons.
    NSGradient(starting: NSColor.white.withAlphaComponent(0.14), ending: NSColor.white.withAlphaComponent(0))!
        .draw(in: CGRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
    ctx.restoreGState()

    // White speech bubble with a tail at bottom left.
    let bubble = NSBezierPath(roundedRect: CGRect(x: 232, y: 330, width: 560, height: 420), xRadius: 120, yRadius: 120)
    // Tail starts well inside the bubble so the two fill as one shape (one shadow, no seam).
    bubble.move(to: CGPoint(x: 320, y: 420))
    bubble.curve(to: CGPoint(x: 262, y: 250), controlPoint1: CGPoint(x: 322, y: 330), controlPoint2: CGPoint(x: 300, y: 280))
    bubble.curve(to: CGPoint(x: 450, y: 420), controlPoint1: CGPoint(x: 350, y: 262), controlPoint2: CGPoint(x: 420, y: 320))
    bubble.close()
    bubble.windingRule = .nonZero
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: NSColor.black.withAlphaComponent(0.18).cgColor)
    NSColor.white.setFill()
    bubble.fill()
    ctx.restoreGState()

    // The Reword mark (RewordGlyph's geometry on its 16-unit grid, y down) inside the bubble, in blue.
    // At this size the lower two lines are shortened so they don't run into the circle.
    let unit: CGFloat = 22
    let origin = CGPoint(x: 512 - 8 * unit, y: 540 + 8 * unit) // top-left of the 16×16 grid, centred in the bubble
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * unit, y: origin.y - y * unit) }
    let mark = NSBezierPath()
    mark.lineWidth = 1.3 * unit
    mark.lineCapStyle = .round
    mark.lineJoinStyle = .round
    mark.move(to: p(2, 4)); mark.line(to: p(10, 4))
    mark.move(to: p(2, 7.5)); mark.line(to: p(5, 7.5))
    mark.move(to: p(2, 11)); mark.line(to: p(4.6, 11))
    // Arc around (10.5, 9.5), r 3.5, open at the top right. y is flipped here, so angles run the other way.
    let c = p(10.5, 9.5)
    mark.move(to: CGPoint(x: c.x + 3.5 * unit, y: c.y))
    mark.appendArc(withCenter: c, radius: 3.5 * unit, startAngle: 0, endAngle: -311, clockwise: true)
    mark.move(to: p(13.6, 5.2)); mark.line(to: p(13.6, 7.2)); mark.line(to: p(11.6, 7.2))
    accent.setStroke()
    mark.stroke()
}

func png(size: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: size, height: size)
    NSGraphicsContext.saveGraphicsState()
    let gc = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = gc
    gc.imageInterpolation = .high
    let ctx = gc.cgContext
    ctx.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    drawIcon(in: ctx)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try png(size: pixels).write(to: iconset.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: iconset.appendingPathComponent("Contents.json"))
try JSONSerialization.data(withJSONObject: ["info": ["author": "xcode", "version": 1]], options: [.prettyPrinted])
    .write(to: iconset.deletingLastPathComponent().appendingPathComponent("Contents.json"))

try FileManager.default.createDirectory(at: preview.deletingLastPathComponent(), withIntermediateDirectories: true)
try png(size: 1024).write(to: preview)
print("Wrote \(iconset.path) and \(preview.path)")
