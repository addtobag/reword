import KeyboardShortcuts
import SwiftUI

/// The menu bar menu. Placeholder look.
struct MenuContent: View {
    let controller: AppController
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Rewrite Selection") {
            // Let the menu close so the owner's app is in front again before ⌘C.
            Task {
                try? await Task.sleep(for: .milliseconds(200))
                await controller.rewriteSelection()
            }
        }

        if !controller.accessibilityTrusted {
            Button("Grant Accessibility Permission…") {
                Accessibility.requestIfNeeded()
                Accessibility.openSystemSettings()
            }
        }

        Divider()

        Button("Settings…") { open(WindowID.settings) }
            .keyboardShortcut(",")
        Button("Rewriter Debug…") { open(WindowID.debug) }

        Divider()

        Button("Quit Reword") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func open(_ id: String) {
        openWindow(id: id)
        NSApp.activate()
    }
}
