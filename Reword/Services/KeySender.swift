import AppKit
import Carbon.HIToolbox

/// Sends ⌘C / ⌘V to whichever app is in front. Needs the Accessibility permission.
enum KeySender {
    static func pressCommandC() { pressCommand(keyCode: CGKeyCode(kVK_ANSI_C)) }
    static func pressCommandV() { pressCommand(keyCode: CGKeyCode(kVK_ANSI_V)) }

    private static func pressCommand(keyCode: CGKeyCode) {
        // A private event source so modifiers the owner is still holding (⌃⌥ from ⌃⌥R) don't leak in.
        let source = CGEventSource(stateID: .privateState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }

    /// Waits (up to `timeout`) until the shortcut's modifier keys are let go,
    /// so the target app sees a clean ⌘C rather than ⌃⌥⌘C.
    static func waitForModifiersReleased(timeout: Duration = .milliseconds(400)) async {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        let held: CGEventFlags = [.maskAlternate, .maskShift, .maskControl]
        while clock.now < deadline {
            let flags = CGEventSource.flagsState(.combinedSessionState)
            if flags.intersection(held).isEmpty { return }
            try? await Task.sleep(for: .milliseconds(15))
        }
    }
}
