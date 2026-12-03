import AppKit
import OSLog

/// Reads the selected text in the front app, and pastes over it, without losing the owner's clipboard.
///
/// Copy: save clipboard → ⌘C → read → put the saved clipboard back.
/// Replace: save clipboard → put new text on it → bring the original app forward → ⌘V → put the saved clipboard back.
@MainActor
enum SelectionService {
    private static let log = Logger(subsystem: "local.reword.Reword", category: "selection")

    /// The selected text, or nil if nothing was selected (the clipboard didn't change after ⌘C).
    static func copySelection() async -> String? {
        let pasteboard = NSPasteboard.general
        let snapshot = ClipboardSnapshot(of: pasteboard)
        let before = pasteboard.changeCount

        await KeySender.waitForModifiersReleased()
        KeySender.pressCommandC()

        // Wait for the app to write to the clipboard (up to ~600ms).
        var changed = false
        for _ in 0..<40 {
            try? await Task.sleep(for: .milliseconds(15))
            if pasteboard.changeCount != before { changed = true; break }
        }
        defer { if changed { snapshot.restore(to: pasteboard) } }
        guard changed else {
            log.info("⌘C didn't change the clipboard: nothing selected")
            return nil
        }
        // Some apps write several types one after another; give them a moment.
        try? await Task.sleep(for: .milliseconds(30))
        let text = pasteboard.string(forType: .string)
        log.debug("Grabbed selection (\(text?.count ?? 0) characters)")
        return text
    }

    /// Pastes `text` into `app` over its current selection, then restores the clipboard.
    static func replaceSelection(with text: String, in app: NSRunningApplication?) async {
        let pasteboard = NSPasteboard.general
        let snapshot = ClipboardSnapshot(of: pasteboard)

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        if let app, !app.isActive {
            app.activate()
            for _ in 0..<40 where !app.isActive {
                try? await Task.sleep(for: .milliseconds(15))
            }
            // Let the app's window settle and its text field regain focus.
            try? await Task.sleep(for: .milliseconds(80))
        }
        KeySender.pressCommandV()

        // The target app reads the clipboard asynchronously; don't restore too soon.
        try? await Task.sleep(for: .milliseconds(400))
        snapshot.restore(to: pasteboard)
    }

    /// Copy leaves the text on the clipboard: that's what the owner asked for.
    static func copyToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
