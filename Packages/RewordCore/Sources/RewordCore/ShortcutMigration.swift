import Foundation

/// One-time move of the rewrite shortcut from the old default ⌥⌘R to the new default ⌃⌥R.
/// The shortcut library saves its default on first launch, so people who never touched it have ⌥⌘R
/// stored. Runs once: the flag is always set, so anyone who picks ⌥⌘R again later keeps it.
public enum ShortcutMigration {
    static let flagKey = "migratedShortcutToControlOptionR"
    /// The key KeyboardShortcuts stores the rewrite shortcut under (a JSON string).
    static let shortcutKey = "KeyboardShortcuts_rewrite"

    static let keyCodeR = 15            // kVK_ANSI_R
    static let optionCommand = 2304     // Carbon optionKey | cmdKey
    static let controlOption = 6144     // Carbon controlKey | optionKey

    /// Returns true if the shortcut was changed.
    @discardableResult
    public static func run(defaults: UserDefaults = .standard) -> Bool {
        guard !defaults.bool(forKey: flagKey) else { return false }
        defaults.set(true, forKey: flagKey)
        guard let saved = defaults.string(forKey: shortcutKey),
              let shortcut = decode(saved),
              shortcut.keyCode == keyCodeR, shortcut.modifiers == optionCommand
        else { return false }
        defaults.set(#"{"carbonKeyCode":\#(keyCodeR),"carbonModifiers":\#(controlOption)}"#, forKey: shortcutKey)
        return true
    }

    private static func decode(_ json: String) -> (keyCode: Int, modifiers: Int)? {
        guard let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let keyCode = object["carbonKeyCode"] as? Int,
              let modifiers = object["carbonModifiers"] as? Int
        else { return nil }
        return (keyCode, modifiers)
    }
}
