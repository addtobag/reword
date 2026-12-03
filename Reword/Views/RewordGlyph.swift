import AppKit
import SwiftUI

/// The Reword mark from the design: three lines and a circular arrow, drawn on a 16×16 grid.
struct RewordGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 16
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        var path = Path()
        path.move(to: p(2, 4)); path.addLine(to: p(10, 4))
        path.move(to: p(2, 7.5)); path.addLine(to: p(7, 7.5))
        path.move(to: p(2, 11)); path.addLine(to: p(6, 11))
        // Arc of radius 3.5 around (10.5, 9.5), open at the top right, ending in an arrowhead.
        path.addArc(center: p(10.5, 9.5), radius: 3.5 * s, startAngle: .degrees(0), endAngle: .degrees(311), clockwise: false)
        path.move(to: p(13.6, 5.2)); path.addLine(to: p(13.6, 7.2)); path.addLine(to: p(11.6, 7.2))
        return path
    }
}

struct RewordGlyphView: View {
    var size: CGFloat = 16
    var body: some View {
        RewordGlyph()
            .stroke(style: StrokeStyle(lineWidth: 1.5 * size / 16, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

enum MenuBarIcon {
    /// Always a template image: macOS tints it (white in a dark menu bar, black in a light one, dimmed when
    /// inactive) like every other menu bar icon. While something needs attention a small dot is added in the
    /// same tint, cut out from the glyph. A coloured dot isn't possible in a template image.
    static func image(needsAttention: Bool) -> NSImage {
        let size = NSSize(width: Theme.menuBarIconWidth, height: Theme.menuBarIconHeight)
        let image = NSImage(size: size, flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            // The glyph sits on its 16×16 grid, left-aligned, leaving room on the right for the dot.
            let glyph = RewordGlyph().path(in: CGRect(x: 0, y: 0, width: 16, height: 16)).cgPath
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setLineWidth(1.5)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.addPath(glyph)
            ctx.strokePath()
            if needsAttention {
                let centre = CGPoint(x: rect.maxX - 2.5, y: 2.5)
                // Clear a ring round the dot so it reads as a badge, not part of the arrow.
                ctx.setBlendMode(.clear)
                ctx.fillEllipse(in: CGRect(x: centre.x - 3.5, y: centre.y - 3.5, width: 7, height: 7))
                ctx.setBlendMode(.normal)
                ctx.setFillColor(NSColor.black.cgColor)
                ctx.fillEllipse(in: CGRect(x: centre.x - 2.25, y: centre.y - 2.25, width: 4.5, height: 4.5))
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = needsAttention ? "Reword: needs permission" : "Reword"
        return image
    }
}
