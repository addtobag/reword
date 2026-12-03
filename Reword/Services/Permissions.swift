import AppKit
import ApplicationServices
import ServiceManagement

/// Accessibility permission (needed to send ⌘C / ⌘V to other apps).
enum Accessibility {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt, which also adds Reword to the list in System Settings.
    static func requestIfNeeded() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func openSystemSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
}

/// Start at login, via SMAppService.
enum LaunchAtLogin {
    private static let setUpKey = "launchAtLoginSetUp"

    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ enabled: Bool) throws {
        if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    }

    /// The plan says Reword starts at login, so turn it on the first time the app runs.
    /// After that the owner's choice in Settings wins.
    static func enableOnFirstRun(defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: setUpKey) else { return }
        defaults.set(true, forKey: setUpKey)
        try? set(true)
    }
}
