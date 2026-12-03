// Checks the note field's "Change" / "Edit note" refill: the field opens filled in and should put the cursor at
// the end rather than select the whole note. Uses the same trick as PopupView.NoteField (focus on appear, then
// NSApp.sendAction(moveToEndOfDocument:) to nil on the next run loop turn) in a panel set up like PopupPanel.
// Usage: DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift scripts/check-note-cursor.swift
// Prints PASS/FAIL lines and exits non-zero on any failure.
import AppKit
import SwiftUI

@MainActor final class Model: ObservableObject {
    @Published var text = "make it warmer"
    @Published var open = false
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
                    .onAppear {
                        focused = true
                        DispatchQueue.main.async {
                            NSApp.sendAction(#selector(NSResponder.moveToEndOfDocument(_:)), to: nil, from: nil)
                        }
                    }
            }
            Text("versions here")
        }
        .padding()
        .frame(width: 300)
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
    exit(failures == 0 ? 0 : 1)
}
