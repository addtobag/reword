import SwiftUI

@main
struct RewordApp: App {
    @State private var controller = AppController()

    var body: some Scene {
        MenuBarExtra("Reword", systemImage: "text.badge.checkmark") {
            MenuContent(controller: controller)
        }

        Window("Reword Settings", id: WindowID.settings) {
            SettingsView(controller: controller, settings: controller.settings)
        }
        .windowResizability(.contentSize)

        Window("Rewriter Debug", id: WindowID.debug) {
            DebugView(settings: controller.settings)
        }
    }
}

enum WindowID {
    static let settings = "settings"
    static let debug = "debug"
}
