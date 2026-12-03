import AppKit
import RewordCore
import SwiftUI

/// `Reword.app/Contents/MacOS/Reword --snapshot <folder>` renders every screen state to PNGs and quits.
/// Uses the real views in real windows, with sample text and a throwaway settings store
/// (your own settings are not touched). Handy for design checks without Screen Recording permission.
@MainActor
enum Snapshotter {
    static func run(controller: AppController) async {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--snapshot") else { return }
        let folder = URL(fileURLWithPath: i + 1 < args.count ? args[i + 1] : NSTemporaryDirectory() + "reword-snapshots")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let original = "hey both, just a heads up i wont be able to make the call tomorow, ive got the dentist at 10 and its proberly going to run over. can we move it to thurs or i can just send my notes over if thats easier. cheers"
        let sample = Rewrites(
            polished: "Hey both, just a heads up, I won't be able to make the call tomorrow. I've got the dentist at 10 and it's probably going to run over. Can we move it to Thursday? Or I can just send my notes over if that's easier. Cheers",
            concise: "Hey both, I can't make tomorrow's call, I've got the dentist at 10. Can we move it to Thursday? Or I can send my notes over. Cheers",
            detailed: "Hey both, just a heads up, I won't be able to make the call tomorrow. I've got the dentist at 10 and it's probably going to run over, so I'd rather not hold you up. Can we move it to Thursday instead? If that doesn't work, I'm happy to send my notes over beforehand so you can crack on without me. Cheers")

        let model = PopupModel()
        model.original = original
        func popup(_ name: String, _ state: PopupModel.State, dark: Bool = false) async {
            model.state = state
            // On a wallpaper-like backdrop inside the window, so the glass has something to show through.
            await render(PopupView(model: model).background(wallpaper(dark: dark)), name: name, dark: dark, folder: folder, transparent: true)
        }
        await popup("popup-loading", .loading(started: Date().addingTimeInterval(-2)))
        await popup("popup-three-versions", .loaded(sample, took: 4.1))
        await popup("popup-three-versions-dark", .loaded(sample, took: 4.1), dark: true)

        // "Add a note" (D-108).
        let warmer = Rewrites(
            polished: "Hey both, really sorry, I won't be able to make the call tomorrow. I've got the dentist at 10 and it's probably going to run over. Could we move it to Thursday? Or I can just send my notes over if that's easier for you. Cheers",
            concise: "Hey both, sorry, I can't make tomorrow's call as I've got the dentist at 10. Could we move it to Thursday? Or I'll send my notes over. Cheers",
            detailed: "Hey both, really sorry for the short notice, I won't be able to make the call tomorrow. I've got the dentist at 10 and it's probably going to run over. Could we move it to Thursday instead? If that's tricky, I'm happy to send my notes over beforehand so you're not held up. Cheers")
        func note(_ name: String, dark: Bool = false, _ setUp: () -> Void) async {
            model.resetNote()
            setUp()
            await popup(name, .loaded(sample, took: 2.8), dark: dark)
        }
        await note("popup-note-2-field-open") { model.noteFieldOpen = true; model.noteFieldFocused = true }
        await note("popup-note-3-typing") {
            model.noteFieldOpen = true; model.noteFieldFocused = true; model.noteDraft = "make it warmer"
        }
        await note("popup-note-4-rewriting") { model.noteRun = .running(note: "make it warmer", started: Date().addingTimeInterval(-2)) }
        await note("popup-note-5-new-versions") { model.noted = .init(note: "make it warmer", rewrites: warmer, took: 3.4) }
        await note("popup-note-5-new-versions-dark", dark: true) { model.noted = .init(note: "make it warmer", rewrites: warmer, took: 3.4) }
        await note("popup-note-6-changing-the-note") {
            model.noted = .init(note: "make it warmer", rewrites: warmer, took: 3.4)
            model.noteFieldOpen = true; model.noteFieldFocused = true
            model.noteDraft = "make it warmer, and mention I'll send notes by 5"
        }
        await note("popup-note-7-failed") { model.noteRun = .failed(note: "make it warmer", .timedOut(.claude, seconds: 25)) }
        await note("popup-note-7-failed-not-logged-in") { model.noteRun = .failed(note: "make it warmer", .notLoggedIn(.claude)) }
        model.resetNote()

        // Long text on a 1440×900 screen: each version scrolls inside its card so the popup fits.
        let long = (1...9).map { "Paragraph \($0): we started this to fix something I'd watched for years, teams retyping order spreadsheets by hand, line by line, into their systems." }
            .joined(separator: "\n\n")
        model.maxTextHeight = max(Theme.cardTextMaxFloor, (875 - Theme.popupChrome) / 3)
        await popup("popup-long-text", .loaded(Rewrites(polished: long, concise: long, detailed: long), took: 9.3))
        model.maxTextHeight = Theme.cardTextMaxDefault
        await popup("popup-error-claude-code-not-found", .failed(.notFound(.claude)))
        await popup("popup-error-not-logged-in", .failed(.notLoggedIn(.claude)))
        await popup("popup-error-timed-out", .failed(.timedOut(.claude, seconds: 25)))
        await popup("popup-error-chatgpt-codex-not-found", .failed(.notFound(.chatgpt)))
        await popup("popup-error-chatgpt-not-logged-in", .failed(.notLoggedIn(.chatgpt)))
        await popup("popup-error-chatgpt-timed-out", .failed(.timedOut(.chatgpt, seconds: 25)))
        await popup("popup-error-chatgpt-usage-limit", .failed(.usageLimit(.chatgpt)))
        model.original = ""
        await popup("popup-error-no-selection", .failed(.noSelection))
        await popup("popup-error-could-not-paste", .failed(.couldNotPaste(appName: "Teams")))

        // The controller's store is a throwaway one in snapshot runs; start it from the defaults.
        controller.settings.provider = .claude
        controller.settings.model = Provider.claude.defaultModel
        controller.settings.chatgptModel = Provider.chatgpt.defaultModel
        controller.previewAccessibility(true)
        await render(menu(controller), name: "menu-bar-menu-ready", folder: folder)
        // ChatGPT chosen. Shows the real check on this Mac (e.g. "Codex not found" if it isn't installed).
        controller.settings.provider = .chatgpt
        await controller.refreshHealth()
        await render(menu(controller), name: "menu-bar-menu-chatgpt", folder: folder)
        let apiKey = ProviderHealth.readyWithAPIKey(path: "/opt/homebrew/bin/codex", version: "0.173.0")
        controller.previewHealth(apiKey, for: .chatgpt)
        await render(menu(controller), name: "menu-bar-menu-chatgpt-api-key", folder: folder)
        controller.previewHealth(nil, for: .chatgpt)
        controller.settings.provider = .claude
        controller.previewAccessibility(false)
        await render(menu(controller), name: "menu-bar-menu-accessibility-missing", folder: folder)

        saveMenuBarIcons(folder: folder)

        // Settings with sample voice data in a throwaway store.
        let suite = "reword-snapshot"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = SettingsStore(defaults: defaults)
        store.styleNote = "UK English, casual. Short sentences. I say \"cheers\" not \"thanks\" and \"crack on\" a lot. Lowercase \"hey\" is fine in chat but fix it in emails. No emojis, no exclamation marks unless I used one."
        store.samples = [
            "Hi Sam, cheers for sending that over. Had a quick look and it mostly makes sense, just not sure about the timings on the second bit. Can we chat Monday?",
            "Morning all, quick one. The client's moved the deadline to the 14th so we've got a bit more breathing room. I'd still like the first draft by Friday if poss though. Shout if that's a problem.",
            "",
        ]
        await controller.refreshHealth(store)

        controller.previewAccessibility(false)
        controller.settingsTab = .general
        await renderWindow(SettingsView(controller: controller, settings: store), title: "General",
                           name: "settings-general-permission-missing", folder: folder)
        controller.previewAccessibility(true)
        await renderWindow(SettingsView(controller: controller, settings: store), title: "General",
                           name: "settings-general-permission-allowed", folder: folder)
        controller.settingsTab = .voice
        await renderWindow(SettingsView(controller: controller, settings: store), title: "My Voice",
                           name: "settings-my-voice", folder: folder)
        controller.settingsTab = .ai
        await renderWindow(SettingsView(controller: controller, settings: store), title: "AI",
                           name: "settings-ai-claude", folder: folder)
        store.provider = .chatgpt
        await controller.refreshHealth(store)
        await renderWindow(SettingsView(controller: controller, settings: store), title: "AI",
                           name: "settings-ai-chatgpt", folder: folder)
        controller.previewHealth(apiKey, for: .chatgpt)
        await renderWindow(SettingsView(controller: controller, settings: store), title: "AI",
                           name: "settings-ai-chatgpt-api-key", folder: folder)
        controller.previewHealth(nil, for: .chatgpt)

        defaults.removePersistentDomain(forName: suite)
        controller.previewAccessibility(nil)
        controller.settingsTab = .general
        print("Snapshots written to \(folder.path)")
        NSApp.terminate(nil)
    }

    /// The template menu bar icon as macOS tints it: black on a light bar, white on a dark one, with and without the dot.
    private static func saveMenuBarIcons(folder: URL) {
        let scale: CGFloat = 4
        let cell = NSSize(width: 40, height: 24)
        let out = NSImage(size: NSSize(width: cell.width * 2, height: cell.height * 2))
        out.lockFocus()
        for (row, dark) in [false, true].enumerated() {
            let bar = dark ? NSColor(white: 0.16, alpha: 1) : NSColor(white: 0.93, alpha: 1)
            let ink = dark ? NSColor.white : NSColor.black
            for (col, attention) in [false, true].enumerated() {
                let rect = NSRect(x: CGFloat(col) * cell.width, y: CGFloat(1 - row) * cell.height, width: cell.width, height: cell.height)
                bar.setFill(); rect.fill()
                let icon = MenuBarIcon.image(needsAttention: attention)
                let tinted = NSImage(size: icon.size, flipped: false) { r in
                    icon.draw(in: r)
                    ink.set()
                    r.fill(using: .sourceAtop)
                    return true
                }
                tinted.draw(in: NSRect(x: rect.midX - icon.size.width / 2, y: rect.midY - icon.size.height / 2,
                                       width: icon.size.width, height: icon.size.height))
            }
        }
        out.unlockFocus()
        let big = NSImage(size: NSSize(width: out.size.width * scale, height: out.size.height * scale))
        big.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        out.draw(in: NSRect(origin: .zero, size: big.size))
        big.unlockFocus()
        if let tiff = big.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: folder.appendingPathComponent("menu-bar-icon.png"))
        }
    }

    /// Snapshot-only stand-in for the desktop (the design's blue-to-peach wallpaper).
    private static func wallpaper(dark: Bool) -> some View {
        LinearGradient(colors: dark
                       ? [Color(red: 0.04, green: 0.08, blue: 0.19), Color(red: 0.10, green: 0.12, blue: 0.30), Color(red: 0.35, green: 0.15, blue: 0.25)]
                       : [Color(red: 0.23, green: 0.44, blue: 0.85), Color(red: 0.60, green: 0.72, blue: 0.96), Color(red: 0.94, green: 0.72, blue: 0.60)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private static var wallpaperGradient: NSGradient {
        NSGradient(colors: [NSColor(red: 0.23, green: 0.44, blue: 0.85, alpha: 1),
                            NSColor(red: 0.60, green: 0.72, blue: 0.96, alpha: 1),
                            NSColor(red: 0.94, green: 0.72, blue: 0.60, alpha: 1)])!
    }

    private static func menu(_ controller: AppController) -> some View {
        MenuContent(controller: controller)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .padding(24)
    }

    /// Borderless window, transparent around the view.
    private static func render<V: View>(_ view: V, name: String, dark: Bool = false, folder: URL, transparent: Bool = true) async {
        let window = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let hosting = NSHostingView(rootView: view.environment(\.colorScheme, dark ? .dark : .light).environment(\.glassFallback, true))
        window.contentView = hosting
        window.setContentSize(hosting.fittingSize)
        window.setFrameOrigin(NSPoint(x: -10_000, y: -10_000))
        window.orderFrontRegardless()
        try? await Task.sleep(for: .milliseconds(400))
        save(hosting, name: name, folder: folder, background: dark ? NSColor(white: 0.12, alpha: 1) : NSColor(calibratedRed: 0.83, green: 0.87, blue: 0.84, alpha: 1))
        window.orderOut(nil)
    }

    /// Titled window, so the title bar is included.
    private static func renderWindow<V: View>(_ view: V, title: String, name: String, folder: URL) async {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = title
        window.titleVisibility = .hidden   // as the real Settings window (.hiddenTitleBar)
        window.appearance = NSAppearance(named: .aqua)
        let hosting = NSHostingView(rootView: view.environment(\.glassFallback, true).environment(\.behindWindowBlur, false))
        window.contentView = hosting
        window.setContentSize(hosting.fittingSize)
        window.setFrameOrigin(NSPoint(x: -10_000, y: -10_000))
        window.orderFrontRegardless()
        try? await Task.sleep(for: .milliseconds(500))
        window.setContentSize(hosting.fittingSize)
        try? await Task.sleep(for: .milliseconds(200))
        if let frameView = hosting.superview {
            // The window is see-through; the snapshot can't capture the real desktop, so put a wallpaper behind it.
            save(frameView, name: name, folder: folder, background: .windowBackgroundColor, gradient: wallpaperGradient)
        }
        window.orderOut(nil)
    }

    private static func save(_ view: NSView, name: String, folder: URL, background: NSColor, gradient: NSGradient? = nil) {
        let bounds = view.bounds
        guard let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else { return }
        view.cacheDisplay(in: bounds, to: rep)
        // Flatten onto a plain backdrop so translucent areas are readable in the PNG.
        let image = NSImage(size: bounds.size)
        image.addRepresentation(rep)
        let out = NSImage(size: bounds.size)
        out.lockFocus()
        if let gradient {
            gradient.draw(in: NSRect(origin: .zero, size: bounds.size), angle: -30)
        } else {
            background.setFill()
            NSRect(origin: .zero, size: bounds.size).fill()
        }
        image.draw(in: NSRect(origin: .zero, size: bounds.size))
        out.unlockFocus()
        guard let tiff = out.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: folder.appendingPathComponent("\(name).png"))
    }
}
