import AppKit
import OSLog

/// Reads the selected text in the front app, and pastes over it, without losing the owner's clipboard.
///
/// Copy: save clipboard → ⌘C → read → put the saved clipboard back.
/// Replace: save clipboard → put new text on it → bring the original app forward → ⌘V → put the saved clipboard back.
/// The clipboard is only put back if nothing else has changed it in the meantime.
@MainActor
enum SelectionService {
    private static let log = Logger(subsystem: "local.reword.Reword", category: "selection")

    enum ReplaceResult: Equatable {
        case pasted
        /// ⌘V wasn't sent (the app quit or couldn't be brought forward). The text is left on the clipboard.
        case notPasted(appName: String?)
    }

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
        guard changed else {
            log.info("⌘C didn't change the clipboard: nothing selected")
            return nil
        }
        // Some apps write several types one after another; give them a moment.
        try? await Task.sleep(for: .milliseconds(30))
        let copiedCount = pasteboard.changeCount
        let text = pasteboard.string(forType: .string)
        restore(snapshot, to: pasteboard, ifStill: copiedCount)
        log.debug("Grabbed selection (\(text?.count ?? 0) characters)")
        return text
    }

    /// Pastes `text` into `app` over its current selection, then restores the clipboard.
    static func replaceSelection(with text: String, in app: NSRunningApplication?) async -> ReplaceResult {
        let pasteboard = NSPasteboard.general
        let snapshot = ClipboardSnapshot(of: pasteboard)

        guard let app, !app.isTerminated else {
            copyToClipboard(text)
            return .notPasted(appName: app?.localizedName)
        }

        // Temporary: marked so clipboard-history apps skip it.
        write(text, to: pasteboard, transient: true)
        let ourCount = pasteboard.changeCount

        if !app.isActive {
            app.activate()
            for _ in 0..<40 where !app.isActive {
                try? await Task.sleep(for: .milliseconds(15))
            }
            // Let the app's window settle and its text field regain focus.
            try? await Task.sleep(for: .milliseconds(80))
        }

        // Only paste into the app the text came from. Anything else could put it in the wrong place.
        guard !app.isTerminated, NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else {
            log.info("Original app isn't in front; not pasting")
            copyToClipboard(text) // leave a normal, non-transient copy for the owner to paste
            return .notPasted(appName: app.localizedName)
        }

        KeySender.pressCommandV()

        // The target app reads the clipboard asynchronously; don't restore too soon.
        try? await Task.sleep(for: .milliseconds(400))
        restore(snapshot, to: pasteboard, ifStill: ourCount)
        return .pasted
    }

    /// Copy leaves the text on the clipboard: that's what the owner asked for.
    static func copyToClipboard(_ text: String) {
        write(text, to: NSPasteboard.general, transient: false)
    }

    private static func write(_ text: String, to pasteboard: NSPasteboard, transient: Bool) {
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        if transient { ClipboardSnapshot.markTransient(item) }
        pasteboard.writeObjects([item])
    }

    /// Puts the saved clipboard back, unless something else (the owner, another app) has changed it since.
    private static func restore(_ snapshot: ClipboardSnapshot, to pasteboard: NSPasteboard, ifStill count: Int) {
        guard pasteboard.changeCount == count else {
            log.info("Clipboard changed by something else; not restoring")
            return
        }
        snapshot.restore(to: pasteboard)
    }
}
