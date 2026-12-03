// Checks the note field's "Change" / "Edit note" refill: the field opens filled in and should put the cursor at
// the end rather than select the whole note, also when the keyboard is put back in the field later (Return / 1–3 /
// "/" while the field is open but unfocused). Uses a copy of PopupView's CursorToEnd (works on the field's own
// editor, found through its window, not the key window) in a panel set up like PopupPanel.
// Usage: DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift scripts/check-note-cursor.swift
// Prints PASS/FAIL lines and exits non-zero on any failure.
import AppKit
import SwiftUI

@MainActor final class Model: ObservableObject {
    @Published var text = "make it warmer"
    @Published var open = false
    @Published var focusRequest = 0
}

struct Field: View {
    @ObservedObject var model: Model
    @FocusState private var focused: Bool
    var body: some View {
        VStack {
            if model.open {
                TextField("Note", text: $model.text)
                    .lineLimit(1)
                    .focused($focused)
                    .background(CursorToEnd(trigger: model.focusRequest))
                    .onAppear { focused = true }
                    .onChange(of: model.focusRequest) { focused = true }
            }
            Text("versions here")
        }
        .padding()
        .frame(width: 300)
    }
}

// Copy of PopupView.CursorToEnd (Theme.cursorToEndTries = 20, cursorToEndInterval = 0.025).
struct CursorToEnd: NSViewRepresentable {
    var trigger = 0

    func makeNSView(context: Context) -> Probe {
        let probe = Probe()
        probe.trigger = trigger
        return probe
    }

    func updateNSView(_ probe: Probe, context: Context) {
        guard probe.trigger != trigger else { return }
        probe.trigger = trigger
        DispatchQueue.main.async { probe.moveWhenFocused(triesLeft: 20) }
    }

    final class Probe: NSView {
        var trigger = 0

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil else { return }
            moveWhenFocused(triesLeft: 20)
        }

        /// Keeps going until the cursor has stayed at the end for three turns in a row: AppKit may select it all
        /// a moment after focus, later still when the Mac is busy.
        func moveWhenFocused(triesLeft: Int, settled: Int = 0) {
            var settled = settled
            if let editor = window?.firstResponder as? NSTextView {
                let end = NSRange(location: (editor.string as NSString).length, length: 0)
                if editor.selectedRange() == end {
                    settled += 1
                    if settled >= 3 { return }
                } else {
                    settled = 0
                    editor.setSelectedRange(end)
                }
            }
            guard triesLeft > 0, window != nil else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.025) { [weak self] in
                self?.moveWhenFocused(triesLeft: triesLeft - 1, settled: settled)
            }
        }
    }
}

final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

var failures = 0
func check(_ ok: Bool, _ what: String) {
    print(ok ? "PASS" : "FAIL", what)
    if !ok { failures += 1 }
}

@MainActor func spin(_ seconds: TimeInterval = 0.4) {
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
    panel.contentView = NSHostingView(rootView: Field(model: model))
    panel.orderFrontRegardless()
    panel.makeKey()
    spin()
    print("INFO panel is key: \(panel.isKeyWindow), NSApp.keyWindow is panel: \(NSApp.keyWindow === panel)")

    model.open = true
    spin()
    guard let editor = panel.firstResponder as? NSTextView else {
        check(false, "field has the keyboard after opening (firstResponder: \(String(describing: panel.firstResponder)))")
        exit(1)
    }
    let range = editor.selectedRange()
    let length = (editor.string as NSString).length
    print("INFO text \"\(editor.string)\", selection \(range)")
    check(range.length == 0 && range.location == length,
          "Change refill: cursor at the end, nothing selected (got location \(range.location), length \(range.length) of \(length))")

    // The field loses the keyboard (a click elsewhere), then gets it back: still no select-all.
    panel.makeFirstResponder(nil)
    spin()
    check(!(panel.firstResponder is NSTextView), "field lost the keyboard")
    model.text = "make it warmer, and mention the deadline"
    model.focusRequest += 1
    spin()
    if let again = panel.firstResponder as? NSTextView {
        let r = again.selectedRange()
        let n = (again.string as NSString).length
        check(r.length == 0 && r.location == n,
              "keyboard put back: cursor at the end, draft not selected (got location \(r.location), length \(r.length) of \(n))")
    } else {
        check(false, "keyboard put back in the field (firstResponder: \(String(describing: panel.firstResponder)))")
    }
    exit(failures == 0 ? 0 : 1)
}
