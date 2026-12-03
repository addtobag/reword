// Draws the background of the Reword.dmg window ("drag Reword into Applications").
// On brand with design D-101 B "Float": the blue-to-peach wallpaper, a frosted white glass card
// behind the two icons, and the app's blue for the arrow.
//
// Usage: swift scripts/make-dmg-background.swift <output-folder>
//   -> background.png (640×420) and background@2x.png
// The icon positions here must match scripts/dmg-settings.py. Everything that matters sits in the top
// ~290 points: Finder may show its tab, path and status bars (the user's own setting), which take ~120
// points off the window. The hint line underneath only shows when those bars are hidden.
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let size = CGSize(width: 640, height: 420)

// Same colours as the snapshot wallpaper (Snapshotter.wallpaperGradient) and the app's accent (#007AFF).
let wallpaper = NSGradient(colors: [NSColor(srgbRed: 0.23, green: 0.44, blue: 0.85, alpha: 1),
                                    NSColor(srgbRed: 0.60, green: 0.72, blue: 0.96, alpha: 1),
                                    NSColor(srgbRed: 0.94, green: 0.72, blue: 0.60, alpha: 1)])!
let accent = NSColor(srgbRed: 0.0, green: 0.478, blue: 1.0, alpha: 1)
let shadow = NSColor(srgbRed: 10 / 255, green: 30 / 255, blue: 80 / 255, alpha: 1)

/// Draws on a 640×420 grid, y down (like Finder's icon positions).
func draw() {
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.translateBy(x: 0, y: size.height)
    ctx.scaleBy(x: 1, y: -1)

    // Wallpaper, top-left to bottom-right.
    wallpaper.draw(in: CGRect(origin: .zero, size: size), angle: 32)

    // Frosted glass card behind the icons and their labels (Finder draws labels in dark text).
    let card = CGRect(x: 48, y: 78, width: 544, height: 206)
    let cardPath = NSBezierPath(roundedRect: card, xRadius: 28, yRadius: 28)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 12), blur: 36, color: shadow.withAlphaComponent(0.22).cgColor)
    NSColor(white: 1, alpha: 0.62).setFill()
    cardPath.fill()
    ctx.restoreGState()
    NSColor(white: 1, alpha: 0.95).setStroke()           // glass highlight edge
    cardPath.lineWidth = 1
    cardPath.stroke()

    // Arrow from Reword (160, 166) to Applications (480, 166): a gentle curve, like the icon's mark.
    let start = CGPoint(x: 254, y: 171), end = CGPoint(x: 382, y: 171)
    let c1 = CGPoint(x: 290, y: 145), c2 = CGPoint(x: 346, y: 145)
    let arrow = NSBezierPath()
    arrow.move(to: start)
    arrow.curve(to: end, controlPoint1: c1, controlPoint2: c2)
    arrow.lineWidth = 6
    arrow.lineCapStyle = .round
    accent.setStroke()
    arrow.stroke()
    // Head: two arms set back from the curve's end direction.
    let angle = atan2(end.y - c2.y, end.x - c2.x), arm: CGFloat = 18, spread: CGFloat = .pi / 5
    let head = NSBezierPath()
    head.move(to: CGPoint(x: end.x - arm * cos(angle - spread), y: end.y - arm * sin(angle - spread)))
    head.line(to: end)
    head.line(to: CGPoint(x: end.x - arm * cos(angle + spread), y: end.y - arm * sin(angle + spread)))
    head.lineWidth = 6
    head.lineCapStyle = .round
    head.lineJoinStyle = .round
    head.stroke()

    // Headline and hint, white on the wallpaper.
    func text(_ string: String, size: CGFloat, weight: NSFont.Weight, alpha: CGFloat, y: CGFloat) {
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        let shade = NSShadow()
        shade.shadowColor = shadow.withAlphaComponent(0.35)
        shade.shadowBlurRadius = 6
        shade.shadowOffset = CGSize(width: 0, height: -1)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: NSColor(white: 1, alpha: alpha),
            .paragraphStyle: para,
            .shadow: shade,
        ]
        // Text draws y-up; flip locally around its line.
        ctx.saveGState()
        ctx.translateBy(x: 0, y: y)
        ctx.scaleBy(x: 1, y: -1)
        NSAttributedString(string: string, attributes: attrs).draw(in: CGRect(x: 0, y: -size * 0.3, width: 640, height: size * 1.6))
        ctx.restoreGState()
    }
    text("Drag Reword into Applications", size: 22, weight: .semibold, alpha: 1, y: 44)
    text("Then open Reword from your Applications folder.", size: 13, weight: .medium, alpha: 0.9, y: 330)
}

func write(scale: CGFloat, name: String) throws {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size   // points, so the 2x file is marked 144 dpi
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name))
}

try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
try write(scale: 1, name: "background.png")
try write(scale: 2, name: "background@2x.png")
print("Wrote \(out.path)/background.png and background@2x.png")
