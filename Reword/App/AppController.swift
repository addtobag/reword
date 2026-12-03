import AppKit
import KeyboardShortcuts
import OSLog
import RewordCore
import SwiftUI

extension KeyboardShortcuts.Name {
    static let rewrite = Self("rewrite", default: .init(.r, modifiers: [.option, .command]))
}

/// Runs the whole flow: shortcut → grab selection → popup → rewrite → copy or replace.
@MainActor
@Observable
final class AppController {
    let settings = SettingsStore()
    private(set) var accessibilityTrusted = Accessibility.isTrusted

    @ObservationIgnored private let log = Logger(subsystem: "local.reword.Reword", category: "app")
    @ObservationIgnored private var panel: PopupPanel?
    @ObservationIgnored private var popup = PopupModel()
    @ObservationIgnored private var rewriteTask: Task<Void, Never>?
    @ObservationIgnored private var sourceApp: NSRunningApplication?
    @ObservationIgnored private var clickMonitor: Any?

    init() {
        KeyboardShortcuts.onKeyDown(for: .rewrite) { [weak self] in
            Task { await self?.rewriteSelection() }
        }
        LaunchAtLogin.enableOnFirstRun()
        if !accessibilityTrusted { Accessibility.requestIfNeeded() }
    }

    func refreshAccessibility() {
        accessibilityTrusted = Accessibility.isTrusted
    }

    // MARK: - Flow

    func rewriteSelection() async {
        refreshAccessibility()
        let front = NSWorkspace.shared.frontmostApplication
        sourceApp = front?.bundleIdentifier == Bundle.main.bundleIdentifier ? nil : front

        guard accessibilityTrusted else {
            show(.failed(message: "Reword needs Accessibility permission to copy and paste in other apps.",
                         needsAccessibility: true), original: "")
            return
        }

        guard let text = await SelectionService.copySelection(),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            show(.failed(message: "No text selected. Highlight some text first, then press the shortcut.",
                         needsAccessibility: false), original: "")
            return
        }

        show(.loading, original: text)
        let rewriter = settings.makeRewriter()
        rewriteTask?.cancel()
        rewriteTask = Task { [weak self] in
            do {
                let result = try await rewriter.rewrite(text)
                guard !Task.isCancelled else { return }
                self?.popup.state = .loaded(result)
            } catch {
                guard !Task.isCancelled else { return }
                self?.log.error("Rewrite failed: \(error.localizedDescription, privacy: .public)")
                self?.popup.state = .failed(message: error.localizedDescription, needsAccessibility: false)
            }
        }
    }

    func copy(_ style: RewriteStyle) {
        guard let text = popup.rewrites?[style] else { return }
        SelectionService.copyToClipboard(text)
        closePopup()
    }

    func replace(_ style: RewriteStyle) {
        guard let text = popup.rewrites?[style] else { return }
        let app = sourceApp
        closePopup()
        Task { await SelectionService.replaceSelection(with: text, in: app) }
    }

    // MARK: - Popup

    private func show(_ state: PopupModel.State, original: String) {
        popup.state = state
        popup.original = original
        popup.onCopy = { [weak self] in self?.copy($0) }
        popup.onReplace = { [weak self] in self?.replace($0) }
        popup.onClose = { [weak self] in self?.closePopup() }
        popup.onOpenAccessibilitySettings = { [weak self] in
            Accessibility.requestIfNeeded()
            Accessibility.openSystemSettings()
            self?.closePopup()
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
        panel.onKey = { [weak self] event in
            guard let self else { return false }
            if PopupKey.isEscape(event) { closePopup(); return true }
            guard popup.rewrites != nil else { return false }
            if PopupKey.isReturn(event) { replace(.polished); return true }
            if let index = PopupKey.style(for: event) { replace(RewriteStyle.allCases[index]); return true }
            return false
        }
        return panel
    }

    func closePopup() {
        rewriteTask?.cancel()
        rewriteTask = nil
        panel?.orderOut(nil)
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
    }
}
