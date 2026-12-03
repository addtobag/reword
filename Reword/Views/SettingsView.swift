import AppKit
import KeyboardShortcuts
import RewordCore
import SwiftUI

/// Settings window: General, My Voice, AI (design D-92). Values live in SettingsStore.
struct SettingsView: View {
    @Bindable var controller: AppController
    @Bindable var settings: SettingsStore

    var body: some View {
        VStack(spacing: 0) {
            SettingsTabBar(selection: $controller.settingsTab)
            Divider()
            Group {
                switch controller.settingsTab {
                case .general: GeneralTab(controller: controller)
                case .voice: VoiceTab(settings: settings)
                case .ai: AITab(controller: controller, settings: settings)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 16)
            .padding(.bottom, 14)
        }
        .frame(width: Theme.settingsWidth)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.window)
        .navigationTitle(controller.settingsTab.title)
        .onAppear { controller.refreshAccessibility() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            controller.refreshAccessibility()
        }
    }
}

private struct SettingsTabBar: View {
    @Binding var selection: SettingsTab

    var body: some View {
        HStack(spacing: 2) {
            ForEach(SettingsTab.allCases) { tab in
                let selected = tab == selection
                Button { selection = tab } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.systemImage).font(.system(size: 15)).frame(height: 18)
                        Text(tab.title).font(.system(size: Theme.caption))
                    }
                    .foregroundStyle(selected ? Theme.accent : Theme.text2)
                    .frame(width: 52, height: 32)
                    .padding(.horizontal, 1)
                    .padding(.vertical, 1)
                    .background(selected ? Theme.kbd : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - General

private struct GeneralTab: View {
    let controller: AppController
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var launchError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsGroup(title: "Shortcut") {
                SettingsRow(title: "Rewrite highlighted text",
                            help: "Works in any app. Highlight some text first, then press it.") {
                    ShortcutBox(name: .rewrite)
                }
            }

            SettingsGroup(title: "Startup") {
                SettingsRow(title: "Open Reword when I log in") {
                    Toggle("", isOn: $launchAtLogin)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .onChange(of: launchAtLogin) { _, newValue in
                            do { try LaunchAtLogin.set(newValue); launchError = nil }
                            catch { launchError = error.localizedDescription; launchAtLogin = LaunchAtLogin.isEnabled }
                        }
                }
                if let launchError {
                    Text(launchError).font(.system(size: Theme.small)).foregroundStyle(Theme.red)
                        .padding(.horizontal, 9).padding(.bottom, 8)
                }
            }

            SettingsGroup(title: "Permission") {
                if controller.accessibilityTrusted {
                    SettingsRow(title: "Accessibility",
                                help: "Lets Reword copy your highlighted text and paste the new version back.") {
                        HStack(spacing: 6) { StatusDot(color: Theme.green); Text("Allowed") }
                            .font(.system(size: Theme.body))
                    }
                } else {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Accessibility").font(.system(size: Theme.body))
                            (Text("Lets Reword copy your highlighted text and paste the new version back. Turn on ")
                             + Text("Reword").fontWeight(.semibold).foregroundColor(.primary)
                             + Text(" in the list that opens."))
                                .font(.system(size: Theme.small))
                                .foregroundStyle(Theme.text2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        HStack(spacing: 6) { StatusDot(color: Theme.red); Text("Not allowed") }
                            .font(.system(size: Theme.body))
                            .fixedSize()
                        Button("Open System Settings…") {
                            Accessibility.requestIfNeeded()
                            Accessibility.openSystemSettings()
                        }
                        .fixedSize()
                    }
                    .padding(9)
                }
            }
        }
    }
}

// MARK: - My Voice

private struct VoiceTab: View {
    @Bindable var settings: SettingsStore

    private var filled: Int { settings.voice.usableSamples.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsGroup(title: "How I write",
                          footnote: "A few lines about your style. Sent with every rewrite so it sounds like you.") {
                PlaceholderEditor(text: $settings.styleNote,
                                  placeholder: "e.g. UK English, casual, short sentences. I say \"cheers\" not \"thanks\". No emojis.",
                                  height: 64)
                    .padding(8)
            }

            SettingsGroup(title: "Samples of my writing", detail: "\(filled) of \(PromptBuilder.maxSamples)",
                          footnote: "Two or three real messages work best. Mix chat and email if you can. Only kept on this Mac and sent to \(settings.provider.displayName) with each rewrite.") {
                ForEach(0..<PromptBuilder.maxSamples, id: \.self) { i in
                    if i > 0 { Divider() }
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(i + 1)").font(.system(size: Theme.small)).foregroundStyle(Theme.text2)
                            .frame(width: 10).padding(.top, 6)
                        PlaceholderEditor(text: $settings.samples[i],
                                          placeholder: "Paste a message or email you've actually sent…",
                                          height: 66)
                        Button { settings.samples[i] = "" } label: {
                            Image(systemName: "xmark").font(.system(size: 9, weight: .semibold)).foregroundStyle(Theme.text2)
                                .frame(width: 14, height: 14)
                        }
                        .buttonStyle(.plain)
                        .help("Remove this sample")
                        .opacity(settings.samples[i].isEmpty ? 0 : 1)
                        .disabled(settings.samples[i].isEmpty)
                        .padding(.top, 5)
                    }
                    .padding(8)
                }
            }
        }
    }
}

/// A bordered multi-line text box with grey placeholder text.
private struct PlaceholderEditor: View {
    @Binding var text: String
    let placeholder: String
    let height: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .font(.system(size: Theme.body))
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 3)
                .padding(.vertical, 5)
            if text.isEmpty {
                Text(placeholder)
                    .font(.system(size: Theme.body))
                    .foregroundStyle(Theme.text3)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .allowsHitTesting(false)
            }
        }
        .frame(height: height)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.separator, lineWidth: 0.5))
    }
}

// MARK: - AI

private struct AITab: View {
    let controller: AppController
    @Bindable var settings: SettingsStore
    @State private var checking = false
    /// Only the latest "Check now" stops the spinner.
    @State private var checkNumber = 0

    private var provider: Provider { settings.provider }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsGroup(title: "AI") {
                SettingsRow(title: "Rewrite with", help: "Uses the plan you already pay for, through its app on this Mac. No API key.") {
                    Picker("", selection: $settings.provider) {
                        ForEach(Provider.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                }
            }

            SettingsGroup(title: "Model") {
                SettingsRow(title: "Model", help: modelHelp) {
                    Picker("", selection: $settings.activeModel) {
                        ForEach(provider.models, id: \.id) { Text($0.label).tag($0.id) }
                        if !provider.models.contains(where: { $0.id == settings.activeModel }) {
                            Text(settings.activeModel).tag(settings.activeModel)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }

            SettingsGroup(title: provider.toolName, footnote: toolFootnote) {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        (Text("Location of the ") + Text(provider.command).font(.system(size: Theme.body, design: .monospaced)) + Text(" command"))
                            .font(.system(size: Theme.body))
                        Text(settings.activePath.isEmpty
                             ? "Found automatically. Only change this if you installed it somewhere unusual."
                             : "Set by you. Use Find again to go back to finding it automatically.")
                            .font(.system(size: Theme.small)).foregroundStyle(Theme.text2)
                    }
                    HStack(spacing: 6) {
                        TextField("", text: $settings.activePath, prompt: Text(foundPath ?? "Not found"))
                            .font(.system(size: Theme.body, design: .monospaced))
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { recheck() }
                        Button("Choose…", action: choose)
                        Button("Find again") {
                            settings.activePath = ""
                            recheck()
                        }
                    }
                }
                .padding(9)

                Divider()

                HStack(spacing: 6) {
                    if checking {
                        ProgressView().controlSize(.small).scaleEffect(0.7).frame(width: 7, height: 7)
                        Text("Checking…")
                    } else {
                        StatusDot(color: health.color)
                        Text(health.text)
                    }
                    Spacer()
                    Button("Check now") { recheck() }.disabled(checking)
                }
                .font(.system(size: Theme.body))
                .padding(9)
            }
        }
        .onAppear { if controller.health(for: provider) == nil { recheck() } }
        .onChange(of: settings.provider) { recheck() }
    }

    private var modelHelp: String {
        switch provider {
        case .claude: "Sonnet is best at keeping your voice. Haiku is quicker but less careful."
        case .chatgpt: "Sol is a good balance. Luna is quicker but less careful. Astra is the strongest."
        }
    }

    private var toolFootnote: String {
        switch provider {
        case .claude:
            "Reword uses your existing Claude subscription through Claude Code. No API key, no extra cost. Each rewrite usually takes 3 to 8 seconds."
        case .chatgpt:
            "Reword uses your ChatGPT plan through OpenAI's Codex, signed in with Sign in with ChatGPT. No API key, no extra cost. Install Codex, then run codex login in Terminal."
        }
    }

    private var foundPath: String? {
        BinaryLocator().locate(provider).map { abbreviate($0.path) }
    }

    private func abbreviate(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return path.hasPrefix(home) ? "~" + path.dropFirst(home.count) : path
    }

    private var health: (text: String, color: Color) {
        switch controller.health(for: provider) {
        case .ready(_, let version)?:
            return ("Found and logged in" + (version.map { " · version \($0)" } ?? ""), Theme.green)
        case .readyWithAPIKey?:
            return ("Signed in with an API key: rewrites are billed to it. Run codex login to use ChatGPT.", Theme.orange)
        case .notLoggedIn?:
            return ("Found, but not logged in. Run \(provider.loginCommand) in Terminal to sign in.", Theme.orange)
        case .notFound?:
            return (settings.activePath.isEmpty ? "Not found. Install \(provider.toolName) or choose where it is." : "Nothing at that location.", Theme.red)
        case .unknown(_, let detail)?:
            return (detail, Theme.orange)
        case nil:
            return ("Not checked yet", Theme.text3)
        }
    }

    private func recheck() {
        checking = true
        checkNumber += 1
        let number = checkNumber
        Task {
            await controller.refreshHealth(settings)
            if number == checkNumber { checking = false }
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        panel.message = "Choose the \(provider.command) command"
        if panel.runModal() == .OK, let url = panel.url {
            settings.activePath = abbreviate(url.path)
            recheck()
        }
    }
}
