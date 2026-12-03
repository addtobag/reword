// Checks that a SwiftUI TextField works inside a panel set up like PopupPanel (.nonactivatingPanel,
// borderless, canBecomeKey), without Reword's app becoming active, and that the panel can tell when the
// field has the keyboard so Return / 1–3 / Esc go to the field.
// Usage: DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift scripts/check-panel-textfield.swift
// Key presses are sent through the panel's own sendEvent (the path PopupPanel.onKey sits on), so no
// Accessibility permission is needed. Prints PASS/FAIL lines and exits non-zero on any failure.
import AppKit
import Carbon.HIToolbox
import SwiftUI

@MainActor final class Model: ObservableObject {
    @Published var text = ""
    @Published var submitted: String?
    @Published var focusRequest = false
    @Published var exited = false
}

struct Field: View {
    @ObservedObject var model: Model
    @FocusState private var focused: Bool
    var body: some View {
        VStack {
            TextField("Make it…", text: $model.text)
                .focused($focused)
                .onSubmit { model.submitted = model.text }
                .onExitCommand { model.exited = true }
            Text("versions here")
        }
        .padding()
        .frame(width: 300)
        .onChange(of: model.focusRequest) { _, on in focused = on }
    }
}

final class Panel: NSPanel {
    var onKey: (NSEvent) -> Bool = { _ in false }
    var isEditingText: Bool { firstResponder is NSText }
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    // Same as PopupPanel.sendEvent / perform(_:).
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
}

// Same as PopupKey.EditCommand / editCommand(for:).
enum PopupKey {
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
}

var failures = 0
func check(_ ok: Bool, _ what: String) {
    print(ok ? "PASS" : "FAIL", what)
    if !ok { failures += 1 }
}

@MainActor func key(_ panel: NSWindow, _ chars: String, code: Int, flags: NSEvent.ModifierFlags = []) {
    for type in [NSEvent.EventType.keyDown, .keyUp] {
        let e = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                                 windowNumber: panel.windowNumber, context: nil, characters: chars,
                                 charactersIgnoringModifiers: chars, isARepeat: false, keyCode: UInt16(code))!
        panel.sendEvent(e)
    }
}

@MainActor func spin(_ seconds: TimeInterval = 0.3) {
    RunLoop.main.run(until: Date().addingTimeInterval(seconds))
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    app.finishLaunching()

    let model = Model()
    let panel = Panel(contentRect: NSRect(x: 200, y: 200, width: 300, height: 120),
                      styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
    panel.isFloatingPanel = true
    panel.level = .floating
    panel.hidesOnDeactivate = false
    panel.isMovableByWindowBackground = true
    panel.contentView = NSHostingView(rootView: Field(model: model))

    var popupKeys: [String] = []
    panel.onKey = { event in
        if panel.isEditingText { return false }
        if event.keyCode == UInt16(kVK_Escape) { popupKeys.append("esc"); return true }
        if event.keyCode == UInt16(kVK_Return) { popupKeys.append("return"); return true }
        if let c = event.charactersIgnoringModifiers, ["1", "2", "3"].contains(c) { popupKeys.append(c); return true }
        return false
    }

    panel.orderFrontRegardless()
    panel.makeKey()
    spin()
    // A bare script process isn't a full app, so the window server may not make it key; the real app is.
    print("INFO panel is key: \(panel.isKeyWindow)")
    check(!app.isActive, "app stays inactive (owner's app keeps the front)")
    check(!panel.isEditingText, "field not focused at first")

    // Not focused: keys are the popup's.
    key(panel, "2", code: kVK_ANSI_2)
    key(panel, "\r", code: kVK_Return)
    check(popupKeys == ["2", "return"], "unfocused: 2 and Return go to the popup (got \(popupKeys))")
    check(model.text.isEmpty, "unfocused: nothing typed into the field")

    // Focus the field the SwiftUI way.
    model.focusRequest = true
    spin()
    check(panel.isEditingText, "FocusState focus gives the field the keyboard (firstResponder: \(String(describing: panel.firstResponder)))")
    check(!app.isActive, "focusing the field doesn't activate the app")

    popupKeys = []
    for (c, code) in [("w", kVK_ANSI_W), ("a", kVK_ANSI_A), ("r", kVK_ANSI_R), ("m", kVK_ANSI_M), ("1", kVK_ANSI_1)] {
        key(panel, c, code: code)
    }
    spin()
    check(model.text == "warm1", "typing reaches the field, 1 included (got \"\(model.text)\")")
    key(panel, "\r", code: kVK_Return)
    spin()
    check(model.submitted == "warm1", "Return submits the field (onSubmit) (got \(String(describing: model.submitted)))")
    key(panel, "\u{1b}", code: kVK_Escape)
    spin()
    check(popupKeys.isEmpty, "focused: popup saw none of 1, Return, Esc (got \(popupKeys))")
    check(model.exited, "Esc in the field reaches the field's onExitCommand (the popup uses it to close only the field)")

    // ⌘A / ⌘C / ⌘V / ⌘Z / ⇧⌘Z with no main menu (Reword is never the active app, so its Edit menu can't be relied on).
    // Uses the real clipboard, so save it first and put it back after.
    let board = NSPasteboard.general
    let saved = (board.pasteboardItems ?? []).map { item in
        item.types.compactMap { type in item.data(forType: type).map { (type, $0) } }
    }
    model.text = "warm"
    spin()
    key(panel, "a", code: kVK_ANSI_A, flags: .command)
    key(panel, "c", code: kVK_ANSI_C, flags: .command)
    check(board.string(forType: .string) == "warm", "⌘A then ⌘C copies the note (clipboard: \(String(describing: board.string(forType: .string))))")
    key(panel, "x", code: kVK_ANSI_X)
    spin()
    check(model.text == "x", "typing over the selection replaces it (got \"\(model.text)\")")
    key(panel, "v", code: kVK_ANSI_V, flags: .command)
    spin()
    check(model.text == "xwarm", "⌘V pastes (got \"\(model.text)\")")
    key(panel, "z", code: kVK_ANSI_Z, flags: .command)
    spin()
    check(model.text == "x", "⌘Z undoes the paste (got \"\(model.text)\")")
    key(panel, "Z", code: kVK_ANSI_Z, flags: [.command, .shift])
    spin()
    check(model.text == "xwarm", "⇧⌘Z redoes it (got \"\(model.text)\")")
    check(popupKeys.isEmpty, "none of these reached the popup (got \(popupKeys))")
    board.clearContents()
    board.writeObjects(saved.map { pairs in
        let item = NSPasteboardItem()
        for (type, data) in pairs { item.setData(data, forType: type) }
        return item
    })
    model.text = "warm1"
    spin()

    // Unfocus: keys go back to the popup.
    model.focusRequest = false
    spin()
    if panel.isEditingText { panel.makeFirstResponder(nil); spin() }
    check(!panel.isEditingText, "unfocused again")
    key(panel, "3", code: kVK_ANSI_3)
    check(popupKeys == ["3"], "after unfocus, 3 goes to the popup again (got \(popupKeys))")
    check(model.text == "warm1", "and isn't typed into the field")

    exit(failures == 0 ? 0 : 1)
}
