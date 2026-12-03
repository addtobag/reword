import AppKit
import SwiftUI

/// A glass surface: real Liquid Glass (`glassEffect`) on macOS 26 and later, and on older systems
/// a material with the same shape, a white wash, a bright top edge and a hairline, so the layout is identical.
private struct GlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    let tint: Color
    let fallbackFill: Color
    /// Dark glass with white text (the keyboard hint pill).
    var dark = false
    @Environment(\.glassFallback) private var forceFallback

    func body(content: Content) -> some View {
        if #available(macOS 26, *), !forceFallback {
            content.glassEffect(.regular.tint(tint), in: shape)
        } else {
            content
                .background {
                    ZStack {
                        if dark {
                            shape.fill(.ultraThinMaterial).environment(\.colorScheme, .dark)
                        } else {
                            shape.fill(.regularMaterial)
                        }
                        shape.fill(fallbackFill)
                    }
                }
                .overlay {
                    ZStack {
                        if !dark {
                            // inset 0 1px 0 white: the bright top edge of the glass.
                            shape.inset(by: 0.5).stroke(
                                LinearGradient(colors: [Theme.glassHighlight, .clear], startPoint: .top, endPoint: .center),
                                lineWidth: 1)
                        }
                        shape.strokeBorder(Theme.glassEdge, lineWidth: 0.5)
                    }
                    .allowsHitTesting(false)
                }
        }
    }
}

extension EnvironmentValues {
    /// Draw the pre-macOS 26 look even where Liquid Glass is available. Only for `--snapshot`: the
    /// snapshot capture can't record real glass, so it shows the fallback (same layout, materials).
    @Entry var glassFallback = false
}

/// Groups glass pieces so they render together (macOS 26+); a no-op elsewhere.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 0
    @ViewBuilder var content: Content
    @Environment(\.glassFallback) private var forceFallback

    var body: some View {
        if #available(macOS 26, *), !forceFallback {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

extension View {
    /// Popup cards, the header pill and the error card.
    func glassCard<S: InsettableShape>(_ shape: S, selected: Bool = false) -> some View {
        modifier(GlassSurface(shape: shape,
                              tint: selected ? Theme.selectedCardTint : Theme.glassTint,
                              fallbackFill: selected ? Theme.selectedCardFallbackFill : Theme.glassFallbackFill))
            .overlay {
                if selected {
                    shape.strokeBorder(Theme.selectedRing, lineWidth: Theme.selectedRingWidth).allowsHitTesting(false)
                }
            }
            .shadow(color: selected ? Theme.selectedShadow.opacity(Theme.selectedShadowOpacity)
                                    : Theme.shadow.opacity(Theme.glassShadowOpacity),
                    radius: selected ? Theme.selectedShadowRadius : Theme.glassShadowRadius,
                    y: selected ? Theme.selectedShadowY : Theme.glassShadowY)
    }

    /// Settings groups and the tab bar: lighter glass with a softer shadow.
    func glassGroup<S: InsettableShape>(_ shape: S, tint: Color = Theme.groupTint, fallbackFill: Color = Theme.groupFallbackFill) -> some View {
        modifier(GlassSurface(shape: shape, tint: tint, fallbackFill: fallbackFill))
            .shadow(color: Theme.shadow.opacity(Theme.groupShadowOpacity), radius: Theme.groupShadowRadius, y: Theme.groupShadowY)
    }

    /// The dark keyboard-hint pill under the popup.
    func glassHint<S: InsettableShape>(_ shape: S) -> some View {
        modifier(GlassSurface(shape: shape, tint: Theme.hintTint, fallbackFill: Theme.hintFallbackFill, dark: true))
    }

    /// A white pill control (buttons, fields, the shortcut box): white wash, bright top edge, hairline.
    func controlPill<S: InsettableShape>(_ shape: S, fill: Color = Theme.controlFill) -> some View {
        background(shape.fill(fill))
            .overlay {
                ZStack {
                    // inset 0 1px 0 white: the bright top edge.
                    shape.inset(by: 0.5).stroke(
                        LinearGradient(colors: [Theme.glassHighlight, .clear], startPoint: .top, endPoint: .center),
                        lineWidth: 1)
                    shape.strokeBorder(Theme.glassEdge, lineWidth: 0.5)
                }
                .allowsHitTesting(false)
            }
    }
}

extension EnvironmentValues {
    /// Off only for `--snapshot`, which can't capture the desktop behind a window and draws a wallpaper instead.
    @Entry var behindWindowBlur = true
}

/// The desktop blurred behind a window (the Settings window's see-through background).
struct BehindWindowBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// Makes the hosting window see-through with the content running under a transparent title bar,
/// so the tab bar can sit level with the traffic lights as in the design. The title stays set
/// (Window menu, VoiceOver); it just isn't drawn. Reports the title bar's height so the view can move up into it.
struct TransparentTitleBarWindow: NSViewRepresentable {
    @Binding var titleBarHeight: CGFloat

    func makeNSView(context: Context) -> NSView {
        let hook = WindowHook()
        hook.onHeight = { height in
            DispatchQueue.main.async { if titleBarHeight != height { titleBarHeight = height } }
        }
        return hook
    }

    func updateNSView(_ nsView: NSView, context: Context) { (nsView as? WindowHook)?.style() }

    private final class WindowHook: NSView {
        var onHeight: (CGFloat) -> Void = { _ in }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            style()
        }

        /// Also run on updates: SwiftUI can put the title back when it sets it.
        func style() {
            guard let window else { return }
            window.styleMask.insert(.fullSizeContentView)
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isOpaque = false
            window.backgroundColor = .clear
            window.isMovableByWindowBackground = true
            // Measured from the style, not the frame: the window may still be zero-sized here.
            var mask = window.styleMask
            mask.remove(.fullSizeContentView)
            let probe = NSRect(x: 0, y: 0, width: 100, height: 100)
            onHeight(max(0, NSWindow.frameRect(forContentRect: probe, styleMask: mask).height - probe.height))
        }
    }
}
