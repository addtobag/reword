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
    /// Template image for the menu bar, with an orange dot when something needs attention.
    @MainActor
    static func image(needsAttention: Bool) -> NSImage {
        let view = ZStack(alignment: .topTrailing) {
            RewordGlyphView(size: 16).foregroundStyle(.black)
            if needsAttention {
                Circle().fill(Color.orange).frame(width: 5, height: 5).offset(x: 1, y: -1)
            }
        }
        .frame(width: 18, height: 16)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = renderer.nsImage ?? NSImage()
        image.size = NSSize(width: 18, height: 16)
        // Template so macOS tints it for light/dark menu bars; the dot loses its colour but stays visible.
        image.isTemplate = !needsAttention
        return image
    }
}
