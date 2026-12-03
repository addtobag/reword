import KeyboardShortcuts
import RewordCore
import SwiftUI

/// Settings window. Placeholder look: values live in SettingsStore.
struct SettingsView: View {
    let controller: AppController
    @Bindable var settings: SettingsStore
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var launchError: String?

    private let models = ["sonnet", "opus", "haiku"]

    var body: some View {
        Form {
            Section("Shortcut") {
                KeyboardShortcuts.Recorder("Rewrite selection:", name: .rewrite)
            }

            Section("How I write") {
                TextEditor(text: $settings.styleNote)
                    .frame(height: 70)
                Text("e.g. UK English, casual, short sentences, I say 'cheers' not 'thanks', no emojis")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Samples of my writing") {
                ForEach(0..<PromptBuilder.maxSamples, id: \.self) { i in
                    TextEditor(text: $settings.samples[i])
                        .frame(height: 60)
                }
                Text("Paste up to three real messages you've sent. They're sent with every rewrite.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Claude") {
                Picker("Model:", selection: $settings.model) {
                    ForEach(models, id: \.self) { Text($0.capitalized).tag($0) }
                    if !models.contains(settings.model) { Text(settings.model).tag(settings.model) }
                }
                TextField("Path to claude:", text: $settings.claudePath, prompt: Text("Find automatically"))
                Text(claudeStatus).font(.caption).foregroundStyle(.secondary)
            }

            Section("General") {
                Toggle("Start Reword at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        do { try LaunchAtLogin.set(newValue); launchError = nil }
                        catch { launchError = error.localizedDescription }
                    }
                if let launchError { Text(launchError).font(.caption).foregroundStyle(.red) }

                HStack {
                    Text(controller.accessibilityTrusted ? "Accessibility: allowed" : "Accessibility: not allowed")
                    Spacer()
                    if !controller.accessibilityTrusted {
                        Button("Open System Settings") {
                            Accessibility.requestIfNeeded()
                            Accessibility.openSystemSettings()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .onAppear { controller.refreshAccessibility() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            controller.refreshAccessibility()
        }
    }

    private var claudeStatus: String {
        let override = settings.claudePath.isEmpty ? nil : settings.claudePath
        if let url = ClaudeLocator().locate(override: override) { return "Using \(url.path)" }
        return override == nil ? "Claude Code not found. Install it or enter its path." : "No program at that path."
    }
}
