import AppKit
import KeyboardShortcuts
import OSLog
import RewordCore
import SwiftUI

extension KeyboardShortcuts.Name {
    static let rewrite = Self("rewrite", default: .init(.r, modifiers: [.control, .option]))
    static let debugWindow = Self("debugWindow", default: .init(.d, modifiers: [.option, .command]))
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case general, voice, ai
    var id: String { rawValue }
    var title: String {
        switch self {
        case .general: "General"
        case .voice: "My Voice"
        case .ai: "AI"
        }
    }
    var systemImage: String {
        switch self {
        case .general: "gearshape"
        case .voice: "text.bubble"
        case .ai: "apple.terminal"
        }
    }
}

enum WindowID {
    static let settings = "settings"
    static let debug = "debug"
}

/// Runs the whole flow: shortcut → grab selection → popup → rewrite → copy or replace.
@MainActor
@Observable
final class AppController {
    /// Screenshot runs use a throwaway store, so they don't touch (or show) the owner's own settings.
    let settings = AppController.isSnapshotRun
        ? SettingsStore(defaults: UserDefaults(suiteName: "reword-snapshot-app") ?? .standard)
        : SettingsStore()
    private(set) var accessibilityTrusted = Accessibility.isTrusted
    /// The last health check for each provider.
    private var healthByProvider: [Provider: ProviderHealth] = [:]
    /// Bumped by each check, so only the latest one for a provider is kept if they finish out of order.
    @ObservationIgnored private var healthCheckCount: [Provider: Int] = [:]
    var settingsTab: SettingsTab = .general

    /// Set by a SwiftUI view that's always alive (the menu bar label), so AppKit code can open windows.
    @ObservationIgnored var openWindowAction: ((String) -> Void)?

    @ObservationIgnored private let log = Logger(subsystem: "local.reword.Reword", category: "app")
    @ObservationIgnored private var panel: PopupPanel?
    @ObservationIgnored private let popup = PopupModel()
    @ObservationIgnored private var rewriteTask: Task<Void, Never>?
    @ObservationIgnored private var sourceApp: NSRunningApplication?
    @ObservationIgnored private var clickMonitor: Any?

    init() {
        // Before the shortcut is registered, so it takes effect at once. Screenshot runs leave settings alone.
        if !Self.isSnapshotRun { ShortcutMigration.run() }
        KeyboardShortcuts.onKeyDown(for: .rewrite) { [weak self] in
            Task { await self?.rewriteSelection() }
        }
        KeyboardShortcuts.onKeyDown(for: .debugWindow) { [weak self] in
            self?.openWindow(WindowID.debug)
        }
        if !Self.isSnapshotRun {
            LaunchAtLogin.enableOnFirstRun()
            if !accessibilityTrusted { Accessibility.requestIfNeeded() }
        }
        wirePopup()
        Task { await refreshHealth() }
        // Notice when the owner grants Accessibility in System Settings, so the menu bar dot goes away
        // without having to open the menu. Cheap check, only while it's missing.
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { timer.invalidate(); return }
                if !self.accessibilityTrusted { self.refreshAccessibility() }
            }
        }
    }

    // MARK: - Status

    func refreshAccessibility() {
        accessibilityTrusted = previewAccessibilityOverride ?? Accessibility.isTrusted
    }

    /// Checks the chosen provider in `store` (the app's own settings unless given).
    func refreshHealth(_ store: SettingsStore? = nil) async {
        let store = store ?? settings
        let provider = store.provider
        let path = store.path(for: provider)
        let ticket = (healthCheckCount[provider] ?? 0) + 1
        healthCheckCount[provider] = ticket
        let result = await ProviderHealth.check(provider, override: path.isEmpty ? nil : path)
        guard healthCheckCount[provider] == ticket else { return }
        healthByProvider[provider] = result
    }

    /// The last check for this provider; nil if it hasn't been checked yet.
    func health(for provider: Provider) -> ProviderHealth? {
        previewHealthOverride[provider] ?? healthByProvider[provider]
    }

    var modelDisplayName: String {
        settings.provider.modelName(settings.activeModel)
    }

    var shortcutDescription: String {
        KeyboardShortcuts.getShortcut(for: .rewrite)?.description ?? "No shortcut"
    }

    // MARK: - Windows

    func openWindow(_ id: String) {
        openWindowAction?(id)
        NSApp.activate()
    }

    func openSettings(tab: SettingsTab) {
        settingsTab = tab
        openWindow(WindowID.settings)
    }

    // MARK: - Flow

    func rewriteSelection() async {
        // A grab or Replace is mid-way through the clipboard: a second run now would save our temporary
        // clipboard as "the owner's" and lose the real one.
        guard !isBusy else {
            log.info("Shortcut ignored: still copying or pasting")
            return
        }
        isBusy = true
        defer { isBusy = false }
        // A new grab replaces whatever popup was showing (and cancels its rewrite).
        closePopup()

        refreshAccessibility()
        let front = NSWorkspace.shared.frontmostApplication
        sourceApp = front?.bundleIdentifier == Bundle.main.bundleIdentifier ? nil : front

        guard accessibilityTrusted else {
            show(.failed(.needsAccessibility), original: "")
            return
        }

        guard let text = await SelectionService.copySelection(),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            show(.failed(.noSelection), original: "")
            return
        }

        show(.loading(started: .now), original: text)
        startRewrite(text)
    }

    /// True while Reword is using the clipboard (grabbing the selection or pasting a version).
    @ObservationIgnored private var isBusy = false

    /// Starts the plain rewrite of `text`, stopping any run still going. Only the latest run may update the popup.
    private func startRewrite(_ text: String) {
        let rewriter = settings.makeRewriter()
        let started = Date()
        popup.resetNote()
        popup.state = .loading(started: started)
        rewriteTask?.cancel()
        rewriteTask = Task { [weak self] in
            do {
                let result = try await rewriter.rewrite(text)
                guard !Task.isCancelled else { return }
                self?.popup.state = .loaded(result, took: Date().timeIntervalSince(started))
            } catch {
                guard !Task.isCancelled else { return }
                self?.log.error("Rewrite failed: \(error.localizedDescription, privacy: .private)")
                self?.popup.state = .failed(PopupModel.Problem(error))
            }
        }
    }

    /// Rewrites the grabbed text again with the owner's note ("make it warmer"), stopping any run still going.
    /// The versions on screen stay until the new ones arrive, and stay if it fails or is stopped.
    /// Blank notes are ignored.
    func steer(_ note: String) {
        // Not while a grab or Replace is using the clipboard (the popup is closed then anyway).
        guard !isBusy, !popup.original.isEmpty, popup.plainRewrites != nil,
              let note = PromptBuilder.instruction(note) else { return }
        let rewriter = settings.makeRewriter()
        let text = popup.original
        let started = Date()
        popup.closeNoteField()
        popup.noteRun = .running(note: note, started: started)
        rewriteTask?.cancel()
        rewriteTask = Task { [weak self] in
            do {
                let result = try await rewriter.rewrite(text, instruction: note)
                guard !Task.isCancelled, let self else { return }
                popup.noted = .init(note: note, rewrites: result, took: Date().timeIntervalSince(started))
                popup.noteRun = .idle
            } catch {
                guard !Task.isCancelled, let self else { return }
                log.error("Rewrite with note failed: \(error.localizedDescription, privacy: .private)")
                popup.noteRun = .failed(note: note, PopupModel.Problem(error))
            }
        }
    }

    /// Esc while rewriting with a note: stop, and keep the versions already showing.
    func stopNoteRun() {
        guard popup.isNoteRunning else { return }
        rewriteTask?.cancel()
        rewriteTask = nil
        popup.noteRun = .idle
    }

    func copy(_ style: RewriteStyle) {
        guard !isBusy, let text = popup.rewrites?[style] else { return }
        SelectionService.copyToClipboard(text)
        closePopup()
    }

    func replace(_ style: RewriteStyle) {
        // Ignored while a grab or another Replace is using the clipboard.
        guard !isBusy, let text = popup.rewrites?[style] else { return }
        let app = sourceApp
        closePopup()
        isBusy = true
        Task {
            let result = await SelectionService.replaceSelection(with: text, in: app)
            isBusy = false
            if case .notPasted(let name) = result {
                show(.failed(.couldNotPaste(appName: name)), original: "")
            }
        }
    }

    // MARK: - Popup

    private func wirePopup() {
        popup.onCopy = { [weak self] in self?.copy($0) }
        popup.onReplace = { [weak self] in self?.replace($0) }
        popup.onClose = { [weak self] in self?.closePopup() }
        popup.onRetry = { [weak self] in
            guard let self, !popup.original.isEmpty else { return }
            startRewrite(popup.original)
        }
        popup.onSteer = { [weak self] in self?.steer($0) }
        popup.onOpenAccessibilitySettings = { [weak self] in
            Accessibility.requestIfNeeded()
            Accessibility.openSystemSettings()
            self?.closePopup()
        }
        popup.onOpenTerminal = {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") {
                NSWorkspace.shared.openApplication(at: url, configuration: .init())
            }
        }
        popup.onOpenAISettings = { [weak self] in
            self?.closePopup()
            self?.openSettings(tab: .ai)
        }
    }

    private func show(_ state: PopupModel.State, original: String) {
        popup.state = state
        popup.original = original
        popup.resetNote()
        let mouse = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main {
            popup.maxTextHeight = max(Theme.cardTextMaxFloor, (screen.visibleFrame.height - Theme.popupChrome) / 3)
        }

        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.showNearMouse()

        if clickMonitor == nil {
            clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                Task { @MainActor in self?.closePopup() }
            }
        }
    }

    private func makePanel() -> PopupPanel {
        let panel = PopupPanel(rootView: PopupView(model: popup))
        panel.onKey = { [weak self, unowned panel] event in
            guard let self else { return false }
            // While the owner is typing a note, Return, 1–3, / and Esc belong to the text field.
            if panel.isEditingText { return false }
            if PopupKey.isEscape(event) {
                if popup.isNoteRunning { stopNoteRun() }
                else if popup.noteFieldOpen { popup.closeNoteField() }
                else { closePopup() }
                return true
            }
            // The note field is open but has lost the keyboard (a click elsewhere, Full Keyboard Access):
            // never paste. Return sends the note if there is one; Return, 1–3 and / put the keyboard back in it.
            if popup.noteFieldOpen {
                if PopupKey.isReturn(event), PromptBuilder.instruction(popup.noteDraft) != nil {
                    steer(popup.noteDraft)
                    return true
                }
                if PopupKey.isReturn(event) || PopupKey.style(for: event) != nil || PopupKey.isSlash(event) {
                    popup.openNoteField()
                    return true
                }
                return false
            }
            // The dimmed versions can't be used while a note run is going.
            guard popup.rewrites != nil, !popup.isNoteRunning else { return false }
            if PopupKey.isSlash(event) {
                popup.openNoteField(prefill: popup.noted?.note)
                return true
            }
            if PopupKey.isReturn(event) { replace(.polished); return true }
            if let index = PopupKey.style(for: event) { replace(RewriteStyle.allCases[index]); return true }
            return false
        }
        return panel
    }

    func closePopup() {
        rewriteTask?.cancel()
        rewriteTask = nil
        // The owner's text is only kept while the popup is up.
        popup.original = ""
        popup.resetNote()
        panel?.orderOut(nil)
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
    }

    // MARK: - Screenshots

    static var isSnapshotRun: Bool { CommandLine.arguments.contains("--snapshot") }

    /// For `--snapshot` only: pretend the permission is or isn't granted (nil = use the real check).
    @ObservationIgnored private var previewAccessibilityOverride: Bool?

    /// For `--snapshot` only: show a health state Reword can't reach on this Mac (e.g. Codex signed in with an API key).
    private var previewHealthOverride: [Provider: ProviderHealth] = [:]

    func previewHealth(_ health: ProviderHealth?, for provider: Provider) {
        previewHealthOverride[provider] = health
    }

    func previewAccessibility(_ trusted: Bool?) {
        previewAccessibilityOverride = trusted
        refreshAccessibility()
    }
}
