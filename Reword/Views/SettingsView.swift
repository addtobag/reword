import AppKit
import KeyboardShortcuts
import RewordCore
import SwiftUI

/// Settings window: General, My Voice, AI (design D-101 B "Float": a see-through window with a
/// glass tab bar level with the traffic lights and glass groups). Values live in SettingsStore.
struct SettingsView: View {
    @Bindable var controller: AppController
    @Bindable var settings: SettingsStore
    @State private var titleBarHeight: CGFloat = 0
    @Environment(\.behindWindowBlur) private var behindWindowBlur

    var body: some View {
        VStack(spacing: 0) {
            SettingsTabBar(selection: $controller.settingsTab)
                .padding(.top, Theme.tabBarTop)
            Group {
                switch controller.settingsTab {
                case .general: GeneralTab(controller: controller)
                case .voice: VoiceTab(settings: settings)
                case .ai: AITab(controller: controller, settings: settings)
                }
            }
            .padding(.horizontal, Theme.settingsPadH)
            .padding(.top, Theme.settingsPadTop + 12)
            .padding(.bottom, Theme.settingsPadBottom)
        }
        .frame(width: Theme.settingsWidth)
        .fixedSize(horizontal: false, vertical: true)
        // Laid out under the title bar, then moved up into it, so the tab bar sits level with the traffic lights.
        .padding(.top, -titleBarHeight)
        .background {
            ZStack {
                if behindWindowBlur { BehindWindowBlur() }
                Theme.windowWash
            }
            .ignoresSafeArea()
        }
        .background(TransparentTitleBarWindow(titleBarHeight: $titleBarHeight))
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
        GlassGroup { tabs }
        .frame(maxWidth: .infinity)
    }

    private var tabs: some View {
        HStack(spacing: 2) {
            ForEach(SettingsTab.allCases) { tab in
                TabButton(tab: tab, selected: tab == selection) { selection = tab }
            }
        }
        .padding(Theme.tabBarPad)
        .glassGroup(Capsule(), tint: Theme.tabBarTint, fallbackFill: Theme.tabBarFallbackFill)
    }

    private struct TabButton: View {
        let tab: SettingsTab
        let selected: Bool
        let action: () -> Void
        @State private var hovering = false

        var body: some View {
            Button(action: action) {
                HStack(spacing: 7) {
                    Image(systemName: tab.systemImage).font(.system(size: Theme.tabIcon))
                        .opacity(selected ? 1 : Theme.tabIconIdleOpacity)
                    Text(tab.title).font(.system(size: Theme.body, weight: selected ? .medium : .regular))
                }
                .foregroundStyle(selected ? Theme.onAccentText : Theme.text)
                .padding(.horizontal, Theme.tabPadH)
                .frame(height: Theme.tabHeight)
                .background {
                    if selected {
                        Capsule().fill(Theme.accent)
                            .shadow(color: Theme.accent.opacity(Theme.accentShadowOpacity),
                                    radius: Theme.accentShadowRadius, y: Theme.accentShadowY)
                    } else if hovering {
                        Capsule().fill(Theme.rowHover)
                    }
                }
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }
}

// MARK: - General

private struct GeneralTab: View {
    let controller: AppController
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var launchError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.groupGap) {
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
                        .tint(Theme.green)
                        .labelsHidden()
                        .onChange(of: launchAtLogin) { _, newValue in
                            do { try LaunchAtLogin.set(newValue); launchError = nil }
                            catch { launchError = error.localizedDescription; launchAtLogin = LaunchAtLogin.isEnabled }
                        }
                }
                if let launchError {
                    Text(launchError).font(.system(size: Theme.hint)).foregroundStyle(Theme.red)
                        .padding(.horizontal, Theme.rowPadH).padding(.bottom, Theme.rowPadV)
                }
            }

            SettingsGroup(title: "Permission") {
                if controller.accessibilityTrusted {
                    SettingsRow(title: "Accessibility",
                                help: "Lets Reword copy your highlighted text and paste the new version back.") {
                        HStack(spacing: 7) { StatusDot(color: Theme.green, halo: true); Text("Allowed") }
                            .font(.system(size: Theme.body))
                    }
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Accessibility").font(.system(size: Theme.body))
                            (Text("Lets Reword copy your highlighted text and paste the new version back. Turn on ")
                             + Text("Reword").fontWeight(.semibold).foregroundColor(.primary)
                             + Text(" in the list that opens."))
                                .font(.system(size: Theme.hint))
                                .foregroundStyle(Theme.text2)
                                .lineSpacing(1.5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        HStack(spacing: 7) { StatusDot(color: Theme.red, halo: true); Text("Not allowed") }
                            .font(.system(size: Theme.body))
                            .fixedSize()
                        Button("Open System Settings…") {
                            Accessibility.requestIfNeeded()
                            Accessibility.openSystemSettings()
                        }
                        .buttonStyle(.popupLargeProminent)
                        .fixedSize()
                    }
                    .padding(.horizontal, Theme.rowPadH)
                    .padding(.vertical, Theme.rowPadV)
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
        VStack(alignment: .leading, spacing: Theme.groupGap) {
            SettingsGroup(title: "How I write",
                          footnote: "A few lines about your style. Sent with every rewrite so it sounds like you.") {
                PlaceholderEditor(text: $settings.styleNote,
                                  placeholder: "e.g. UK English, casual, short sentences. I say \"cheers\" not \"thanks\". No emojis.",
                                  height: Theme.editorHeight)
                    .padding(12)
            }

            SettingsGroup(title: "Samples of my writing", detail: "\(filled) of \(PromptBuilder.maxSamples)",
                          footnote: "Two or three real messages work best. Mix chat and email if you can. Only kept on this Mac and sent to \(settings.provider.displayName) with each rewrite.") {
                ForEach(0..<PromptBuilder.maxSamples, id: \.self) { i in
                    if i > 0 { GroupDivider() }
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i + 1)").font(.system(size: Theme.small)).foregroundStyle(Theme.text2)
                            .frame(width: 20).padding(.top, 10)
                        PlaceholderEditor(text: $settings.samples[i],
                                          placeholder: "Paste a message or email you've actually sent…",
                                          height: Theme.editorHeight)
                        RemoveButton { settings.samples[i] = "" }
                            .opacity(settings.samples[i].isEmpty ? 0 : 1)
                            .disabled(settings.samples[i].isEmpty)
                            .padding(.top, 6)
                    }
                    .padding(.horizontal, Theme.rowPadH)
                    .padding(.vertical, 12)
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
                .lineSpacing(3)
                .padding(.horizontal, 7)
                .padding(.vertical, 7)
            if text.isEmpty {
                Text(placeholder)
                    .font(.system(size: Theme.body))
                    .foregroundStyle(Theme.text3)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .allowsHitTesting(false)
            }
        }
        .frame(height: height)
        .background(Theme.fieldFill, in: RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous).strokeBorder(Theme.fieldEdge, lineWidth: 0.5))
    }
}

/// The round × that clears a writing sample.
private struct RemoveButton: View {
    let action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark").font(.system(size: Theme.closeIcon, weight: .semibold)).foregroundStyle(Theme.text3)
                .frame(width: Theme.removeSize, height: Theme.removeSize)
                .background(Circle().fill(hovering ? Theme.removeHover : .clear))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help("Remove this sample")
        .onHover { hovering = $0 }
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
        VStack(alignment: .leading, spacing: Theme.groupGap) {
            SettingsGroup(title: "AI") {
                SettingsRow(title: "Rewrite with", help: "Uses the plan you already pay for, through its app on this Mac. No API key.") {
                    ProviderSwitch(selection: $settings.provider)
                }
                GroupDivider()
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
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        (Text("Location of the ") + Text(provider.command).font(.system(size: Theme.body, design: .monospaced)) + Text(" command"))
                            .font(.system(size: Theme.body))
                        Text(settings.activePath.isEmpty
                             ? "Found automatically. Only change this if you installed it somewhere unusual."
                             : "Set by you. Use Find again to go back to finding it automatically.")
                            .font(.system(size: Theme.hint)).foregroundStyle(Theme.text2)
                    }
                    HStack(spacing: 8) {
                        TextField("", text: $settings.activePath, prompt: Text(foundPath ?? "Not found"))
                            .font(.system(size: Theme.mono, design: .monospaced))
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 12)
                            .frame(height: Theme.fieldHeight)
                            .background(Theme.fieldFill, in: RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous)
                                .strokeBorder(Theme.fieldEdge, lineWidth: 0.5))
                            .onSubmit { recheck() }
                        Button("Choose…", action: choose).buttonStyle(.popupLarge)
                        Button("Find again") {
                            settings.activePath = ""
                            recheck()
                        }
                        .buttonStyle(.popupLarge)
                    }
                }
                .padding(.horizontal, Theme.rowPadH)
                .padding(.vertical, Theme.rowPadV)

                GroupDivider()

                HStack(spacing: 8) {
                    if checking {
                        ProgressView().controlSize(.small).scaleEffect(0.7).frame(width: Theme.statusDot, height: Theme.statusDot)
                        Text("Checking…")
                    } else {
                        StatusDot(color: health.color, halo: true)
                        Text(health.text).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Button("Check now") { recheck() }.buttonStyle(.popupLarge).disabled(checking)
                }
                .font(.system(size: Theme.body))
                .padding(.horizontal, Theme.rowPadH)
                .padding(.vertical, Theme.rowPadV)
                .frame(minHeight: Theme.rowMinHeight)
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

/// Claude / ChatGPT as a white pill with the chosen one in blue (design D-101 B).
private struct ProviderSwitch: View {
    @Binding var selection: Provider

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Provider.allCases) { provider in
                let selected = provider == selection
                Button { selection = provider } label: {
                    Text(provider.displayName)
                        .font(.system(size: Theme.body, weight: .medium))
                        .foregroundStyle(selected ? Theme.onAccentText : Theme.text)
                        .padding(.horizontal, Theme.segmentPadH)
                        .frame(height: Theme.segmentHeight)
                        .background {
                            if selected {
                                Capsule().fill(Theme.accent)
                                    .shadow(color: Theme.accent.opacity(Theme.accentShadowOpacity),
                                            radius: Theme.accentShadowRadius, y: Theme.accentShadowY)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(Theme.segmentInset)
        .controlPill(Capsule())
        .fixedSize()
    }
}
