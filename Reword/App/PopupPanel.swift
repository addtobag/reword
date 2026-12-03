import AppKit
import Carbon.HIToolbox
import SwiftUI

/// A floating panel that takes keystrokes without pulling the owner's app out of the front.
final class PopupPanel: NSPanel {
    /// Return = Polished, 1–3 = pick one, / = add a note, Esc = close. Return true if handled. Should leave keys alone
    /// while `isEditingText`.
    var onKey: (NSEvent) -> Bool = { _ in false }

    init<Content: View>(rootView: Content) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: Theme.popupWidth + 2 * Theme.popupShadowRoom, height: 200),
                   styleMask: [.nonactivatingPanel, .borderless],
                   backing: .buffered, defer: false)
        // The SwiftUI view draws its own glass pieces and their soft shadows (with clear room round them).
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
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
            let lowest = (screen?.visibleFrame.minY ?? 0) + 8 - Theme.popupShadowRoom
            if screen != nil, rect.minY < lowest {
                rect.origin.y = lowest
            }
        }
        super.setFrame(rect, display: flag)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// True while a text field in the popup has the keyboard (AppKit gives it a field editor, an NSText).
    /// Read straight from AppKit, so it can't lag behind SwiftUI's focus state.
    var isEditingText: Bool { firstResponder is NSText }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, isEditingText, let command = PopupKey.editCommand(for: event), perform(command) { return }
        if event.type == .keyDown, onKey(event) { return }
        super.sendEvent(event)
    }

    /// ⌘X / ⌘C / ⌘V / ⌘A / ⌘Z / ⇧⌘Z in the note field. Normally the Edit menu does these, but Reword never becomes
    /// the active app, so its menu can't be relied on; send them straight to the field's editor instead.
    private func perform(_ command: PopupKey.EditCommand) -> Bool {
        guard let responder = firstResponder else { return false }
        switch command {
        case .action(let selector):
            return responder.tryToPerform(selector, with: self)
        case .undo:
            guard let undo = responder.undoManager, undo.canUndo else { return true }
            undo.undo()
            // Undo changes the editor's text without telling the field, so SwiftUI's copy would go stale.
            (responder as? NSTextView)?.didChangeText()
            return true
        case .redo:
            guard let undo = responder.undoManager, undo.canRedo else { return true }
            undo.redo()
            (responder as? NSTextView)?.didChangeText()
            return true
        }
    }

    /// Places the panel just below and to the right of the mouse, kept on screen.
    func showNearMouse() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        layoutIfNeeded()
        let size = frame.size
        // The panel has clear shadow room round the visible pieces; place the pieces, not the panel edge.
        let room = Theme.popupShadowRoom
        var origin = NSPoint(x: mouse.x + 8 - room, y: mouse.y - size.height - 8 + room)
        if let visible = screen?.visibleFrame {
            origin.x = min(max(origin.x, visible.minX + 8 - room), visible.maxX - size.width - 8 + room)
            origin.y = min(max(origin.y, visible.minY + 8 - room), visible.maxY - size.height - 8 + room)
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

    enum EditCommand: Equatable {
        case action(Selector)
        case undo, redo
    }

    /// The standard text editing shortcuts.
    static func editCommand(for event: NSEvent) -> EditCommand? {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard flags == .command || flags == [.command, .shift] else { return nil }
        let shift = flags.contains(.shift)
        switch (event.charactersIgnoringModifiers?.lowercased(), shift) {
        case ("x", false): return .action(#selector(NSText.cut(_:)))
        case ("c", false): return .action(#selector(NSText.copy(_:)))
        case ("v", false): return .action(#selector(NSText.paste(_:)))
        case ("a", false): return .action(#selector(NSText.selectAll(_:)))
        case ("z", false): return .undo
        case ("z", true): return .redo
        default: return nil
        }
    }

    /// "/" opens the note field.
    static func isSlash(_ event: NSEvent) -> Bool {
        event.charactersIgnoringModifiers == "/" && event.modifierFlags.intersection([.command, .control, .option]).isEmpty
    }
}
