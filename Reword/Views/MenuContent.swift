import RewordCore
import SwiftUI

/// The menu bar menu (design D-92: "ready" and "accessibility missing").
struct MenuContent: View {
    let controller: AppController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 8)

            Divider().padding(.horizontal, 10)

            if !controller.accessibilityTrusted {
                AccessibilityWarning {
                    Accessibility.requestIfNeeded()
                    Accessibility.openSystemSettings()
                    dismiss()
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 5)
                Divider().padding(.horizontal, 10)
            }

            VStack(spacing: 0) {
                MenuRow(title: "Settings…", systemImage: "gearshape", shortcut: "⌘,") {
                    dismiss()
                    controller.openSettings(tab: controller.settingsTab)
                }
                .keyboardShortcut(",", modifiers: .command)
                MenuRow(title: "Debug Rewrite Window…", systemImage: "apple.terminal", shortcut: "⌥⌘D") {
                    dismiss()
                    controller.openWindow(WindowID.debug)
                }
            }
            .padding(.vertical, 4)

            Divider().padding(.horizontal, 10)

            MenuRow(title: "Quit Reword", systemImage: nil, shortcut: "⌘Q") { NSApp.terminate(nil) }
                .keyboardShortcut("q", modifiers: .command)
                .padding(.vertical, 4)
        }
        .padding(.vertical, 2)
        .frame(width: Theme.menuWidth)
        .onAppear {
            controller.refreshAccessibility()
            Task { await controller.refreshHealth() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                RewordGlyphView(size: 16).foregroundStyle(Theme.accent)
                Text("Reword").font(.system(size: Theme.body, weight: .semibold))
                Spacer()
                Text("\(controller.shortcutDescription) to rewrite")
                    .font(.system(size: Theme.small))
                    .foregroundStyle(Theme.text2)
            }
            HStack(spacing: 6) {
                StatusDot(color: status.color)
                Text(status.text).font(.system(size: Theme.small)).foregroundStyle(Theme.text2)
            }
        }
    }

    private var status: (text: String, color: Color) {
        if !controller.accessibilityTrusted { return ("Needs permission", Theme.orange) }
        let tool = controller.settings.provider.toolName
        switch controller.health(for: controller.settings.provider) {
        case .notFound?: return ("\(tool) not found", Theme.orange)
        case .notLoggedIn?: return ("\(tool) not logged in", Theme.orange)
        case .unknown?: return ("Couldn't check \(tool)", Theme.orange)
        case .readyWithAPIKey?: return ("Ready · \(controller.modelDisplayName) · billed to API key", Theme.orange)
        case .ready?, nil: return ("Ready · \(controller.modelDisplayName)", Theme.green)
        }
    }
}

private struct AccessibilityWarning: View {
    let open: () -> Void
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(Theme.orange)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 4) {
                Text("Accessibility access needed").font(.system(size: Theme.body, weight: .semibold))
                Text("Reword can't copy or replace your highlighted text until you allow it in System Settings.")
                    .font(.system(size: Theme.small))
                    .foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open System Settings…", action: open)
                    .buttonStyle(.popup)
                    .padding(.top, 4)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.warningFill, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.orange.opacity(0.25), lineWidth: 0.5))
    }
}

/// A menu-style row with hover highlight, icon and shortcut hint.
private struct MenuRow: View {
    let title: String
    let systemImage: String?
    let shortcut: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Group {
                    if let systemImage { Image(systemName: systemImage).font(.system(size: 12)) } else { Color.clear }
                }
                .frame(width: 16)
                .foregroundStyle(hovering ? Color.white : Theme.text2)
                Text(title).font(.system(size: Theme.body))
                Spacer()
                Text(shortcut).font(.system(size: Theme.small)).foregroundStyle(hovering ? Color.white.opacity(0.8) : Theme.text3)
            }
            .foregroundStyle(hovering ? Color.white : Theme.text)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(hovering ? Theme.accent : Color.clear, in: RoundedRectangle(cornerRadius: 5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 5)
        .onHover { hovering = $0 }
    }
}
