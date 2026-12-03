import AppKit
import Carbon.HIToolbox
import SwiftUI

/// A floating panel that takes keystrokes without pulling the owner's app out of the front.
final class PopupPanel: NSPanel {
    /// Return = Polished, 1–3 = pick one, Esc = close. Return true if handled.
    var onKey: (NSEvent) -> Bool = { _ in false }

    init<Content: View>(rootView: Content) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: Theme.popupWidth, height: 200),
                   styleMask: [.nonactivatingPanel, .borderless],
                   backing: .buffered, defer: false)
        // The SwiftUI view draws its own rounded background.
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let hosting = NSHostingView(rootView: rootView)
        hosting.sizingOptions = [.preferredContentSize]
        contentView = hosting
    }

    /// Keeps the top edge still when the content grows (loading → versions), so it grows downwards.
    private var anchorTop: CGFloat?

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        var rect = frameRect
        if let anchorTop, rect.size != frame.size {
            rect.origin.y = anchorTop - rect.height
            if let visible = screen?.visibleFrame, rect.minY < visible.minY + 8 {
                rect.origin.y = visible.minY + 8
            }
        }
        super.setFrame(rect, display: flag)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, onKey(event) { return }
        super.sendEvent(event)
    }

    /// Places the panel just below and to the right of the mouse, kept on screen.
    func showNearMouse() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        layoutIfNeeded()
        let size = frame.size
        var origin = NSPoint(x: mouse.x + 8, y: mouse.y - size.height - 8)
        if let visible = screen?.visibleFrame {
            origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - size.width - 8)
            origin.y = min(max(origin.y, visible.minY + 8), visible.maxY - size.height - 8)
        }
        anchorTop = nil
        setFrameOrigin(origin)
        anchorTop = origin.y + size.height
        orderFrontRegardless()
        makeKey()
    }
}

enum PopupKey {
    static func style(for event: NSEvent) -> Int? {
        switch event.charactersIgnoringModifiers {
        case "1": 0
        case "2": 1
        case "3": 2
        default: nil
        }
    }

    static func isReturn(_ event: NSEvent) -> Bool {
        event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter)
    }

    static func isEscape(_ event: NSEvent) -> Bool { event.keyCode == UInt16(kVK_Escape) }
}
