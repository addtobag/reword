import SwiftUI

@main
struct RewordApp: App {
    @State private var controller = AppController()

    var body: some Scene {
        MenuBarExtra {
            MenuContent(controller: controller)
        } label: {
            MenuBarLabel(controller: controller)
        }
        .menuBarExtraStyle(.window)

        Window("Settings", id: WindowID.settings) {
            SettingsView(controller: controller, settings: controller.settings)
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)

        Window("Debug Rewrite", id: WindowID.debug) {
            DebugView(settings: controller.settings)
        }
    }
}

/// The menu bar icon. Also hands `openWindow` to the controller, since this view is always alive.
private struct MenuBarLabel: View {
    let controller: AppController
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(nsImage: MenuBarIcon.image(needsAttention: !controller.accessibilityTrusted))
            .onAppear {
                controller.openWindowAction = { id in openWindow(id: id) }
                if CommandLine.arguments.contains("--snapshot") {
                    Task { await Snapshotter.run(controller: controller) }
                }
            }
    }
}
