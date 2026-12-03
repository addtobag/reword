import AppKit
import RewordCore
import SwiftUI

/// The floating popup (design D-101 B "Float": separate glass pieces — header pill, version cards,
/// keyboard hint). Behaviour lives in PopupModel / AppController.
struct PopupView: View {
    let model: PopupModel

    var body: some View {
        // Spacing 0 so the pieces never melt into each other.
        GlassGroup { stack }
        // Clear room round the pieces so their shadows aren't clipped by the panel.
        .padding(Theme.popupShadowRoom)
    }

    private var stack: some View {
        VStack(alignment: .leading, spacing: Theme.stackGap) {
            header
            if showsOriginal {
                OriginalStrip(text: model.originalPreview)
            }
            noteBar
            content
        }
        .frame(width: Theme.popupWidth)
    }

    /// The "Your text" strip helps while waiting and on errors; the design leaves it off the finished versions.
    private var showsOriginal: Bool {
        if model.original.isEmpty { return false }
        switch model.state {
        case .loaded: return false
        case .failed(let problem): return !problem.hidesOriginal
        case .loading: return true
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            switch model.state {
            case .loading(let started):
                LoadingRing()
                Text("Rewording…").fontWeight(.semibold)
                Seconds(since: started)
            case .loaded:
                switch model.noteRun {
                case .running(_, let started):
                    LoadingRing()
                    Text("Rewriting with your note…").fontWeight(.semibold)
                    Seconds(since: started)
                case .failed:
                    RewordGlyphView(size: Theme.glyphSize).foregroundStyle(Theme.accent)
                    Text("Reword").fontWeight(.semibold)
                case .idle:
                    RewordGlyphView(size: Theme.glyphSize).foregroundStyle(Theme.accent)
                    Text("Reword").fontWeight(.semibold)
                    if let took = model.took {
                        Text("3 versions in \(String(format: "%.1f", took))s").foregroundStyle(Theme.text2)
                    }
                    if model.noted == nil {
                        AddNoteButton(active: model.noteFieldOpen) {
                            if model.noteFieldOpen { model.closeNoteField() } else { model.openNoteField() }
                        }
                        .padding(.leading, Theme.notePillLeading)
                    }
                }
            case .failed:
                RewordGlyphView(size: Theme.glyphSize).foregroundStyle(Theme.accent)
                Text("Reword").fontWeight(.semibold)
            }
            CloseButton(action: model.onClose)
                .padding(.leading, 4)
        }
        .font(.system(size: Theme.pill))
        .padding(.leading, Theme.headerPadLeading)
        .padding(.trailing, Theme.headerPadTrailing)
        .frame(height: Theme.headerHeight)
        .glassCard(Capsule())
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .loading:
            ForEach(Array(RewriteStyle.allCases.enumerated()), id: \.offset) { index, style in
                VersionCard(number: index + 1, style: style, highlighted: index == 0, delta: nil) {
                    SkeletonLines(count: [3, 2, 4][index])
                } actions: { EmptyView() }
            }
            HintPill {
                Text("Usually takes 3 to 8 seconds")
                KeyCap(label: "esc", fill: Theme.hintKey, ink: Theme.hintText).padding(.leading, Theme.hintGap)
                Text("cancel")
            }

        case .loaded(let plain, _):
            let rewrites = model.rewrites ?? plain
            let running = model.isNoteRunning
            ForEach(Array(rewrites.all.enumerated()), id: \.offset) { index, item in
                // The Polished outline goes while typing a note or rewriting with one.
                VersionCard(number: index + 1, style: item.style,
                            highlighted: index == 0 && !running && !model.noteFieldFocused,
                            delta: model.original.isEmpty ? nil : WordDelta.label(original: model.original, rewrite: item.text),
                            onCopy: { model.onCopy(item.style) }, onReplace: { model.onReplace(item.style) }) {
                    CardText(text: item.text, maxHeight: model.maxTextHeight)
                } actions: {
                    Button { model.onCopy(item.style) } label: {
                        Label("Copy", systemImage: "doc.on.doc").labelStyle(CompactLabelStyle())
                    }
                    .buttonStyle(.popup)
                    Button { model.onReplace(item.style) } label: {
                        HStack(spacing: 7) {
                            Text("Replace")
                            KeyCap(label: index == 0 ? "↩" : "\(index + 1)", fill: Theme.onAccentKey, ink: Theme.onAccentText, compact: true)
                        }
                    }
                    .buttonStyle(.popupProminent)
                    .accessibilityLabel("Replace")
                    .help(index == 0 ? "Replace (↩ or 1)" : "Replace (\(index + 1))")
                }
                .dimmedWhileRewriting(running)
            }
            loadedHint

        case .failed(let problem):
            ProblemView(problem: problem, model: model)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
    }

    /// Under the header: the note field, the note being used, or why the note run failed.
    @ViewBuilder private var noteBar: some View {
        if case .loaded = model.state {
            if model.noteFieldOpen {
                NoteField(model: model)
            } else {
                switch model.noteRun {
                case .running(let note, _):
                    NoteStrip(note: note, finished: false)
                case .failed(let note, let problem):
                    ProblemView(problem: problem, model: model, note: note)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                case .idle:
                    if let noted = model.noted {
                        NoteStrip(note: noted.note, finished: true,
                                  onChange: { model.openNoteField(prefill: noted.note) },
                                  onRemove: model.removeNote)
                    }
                }
            }
        }
    }

    @ViewBuilder private var loadedHint: some View {
        if model.noteFieldOpen {
            HintPill {
                if model.noteDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("Type what to change")
                } else {
                    KeyCap(label: "↩", fill: Theme.hintKey, ink: Theme.hintText)
                    Text("rewrite all 3")
                }
                KeyCap(label: "esc", fill: Theme.hintKey, ink: Theme.hintText).padding(.leading, Theme.hintGap)
                Text("cancel note")
            }
        } else if model.isNoteRunning {
            HintPill {
                Text("Usually takes 3 to 8 seconds")
                KeyCap(label: "esc", fill: Theme.hintKey, ink: Theme.hintText).padding(.leading, Theme.hintGap)
                Text("stop and keep these")
            }
        } else {
            HintPill {
                KeyCap(label: "1", fill: Theme.hintKey, ink: Theme.hintText)
                KeyCap(label: "2", fill: Theme.hintKey, ink: Theme.hintText)
                KeyCap(label: "3", fill: Theme.hintKey, ink: Theme.hintText)
                Text("replace")
                KeyCap(label: "↩", fill: Theme.hintKey, ink: Theme.hintText).padding(.leading, Theme.hintGap)
                Text("Polished")
                KeyCap(label: "/", fill: Theme.hintKey, ink: Theme.hintText).padding(.leading, Theme.hintGap)
                Text(model.noted == nil ? "add a note" : "change note")
                KeyCap(label: "esc", fill: Theme.hintKey, ink: Theme.hintText).padding(.leading, Theme.hintGap)
                Text("close")
            }
        }
    }
}

/// "2s", counting up.
private struct Seconds: View {
    let since: Date
    var body: some View {
        TimelineView(.periodic(from: since, by: 1)) { context in
            Text("\(max(0, Int(context.date.timeIntervalSince(since))))s")
                .monospacedDigit()
                .foregroundStyle(Theme.text2)
        }
    }
}

/// "Add a note /" in the header: a white pill, blue while the note field is open.
private struct AddNoteButton: View {
    let active: Bool
    let action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.notePillGap) {
                Image(systemName: "pencil").font(.system(size: Theme.noteIcon, weight: .semibold))
                    .foregroundStyle(active ? Theme.onAccentText : Theme.accent)
                Text("Add a note").fontWeight(.medium)
                KeyCap(label: "/", fill: active ? Theme.onAccentKey : Theme.kbd,
                       ink: active ? Theme.onAccentText : Theme.text2, compact: true)
            }
            .foregroundStyle(active ? Theme.onAccentText : Theme.text)
            .padding(.horizontal, Theme.notePillPadH)
            .frame(height: Theme.notePillHeight)
            .background { if active { Capsule().fill(Theme.accent) } }
            .modifier(WhitePill(on: !active, hovering: hovering))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Add a note (/)")
    }
}

private struct WhitePill: ViewModifier {
    let on: Bool
    let hovering: Bool
    func body(content: Content) -> some View {
        if on {
            content.controlPill(Capsule(), fill: hovering ? Theme.controlFillHover : Theme.controlFill)
        } else {
            content
        }
    }
}

/// The glass field for the owner's note. Return sends, Esc closes only the field.
private struct NoteField: View {
    @Bindable var model: PopupModel
    @FocusState private var focused: Bool

    private var hasText: Bool { !model.noteDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        HStack(spacing: Theme.noteFieldGap) {
            Image(systemName: "pencil").font(.system(size: Theme.noteIcon, weight: .semibold)).foregroundStyle(Theme.accent)
            TextField("Note", text: $model.noteDraft,
                      prompt: Text("What should change? e.g. make it warmer, mention the deadline"))
                .textFieldStyle(.plain)
                .font(.system(size: Theme.cardText))
                .lineLimit(1)
                .focused($focused)
                .focusEffectDisabled()
                .onSubmit(send)
                .onExitCommand(perform: model.closeNoteField)
                .accessibilityLabel("Note: what should change?")
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: Theme.sendIcon, weight: .bold))
                    .foregroundStyle(hasText ? Theme.onAccentText : Theme.text3)
                    .frame(width: Theme.sendButtonSize, height: Theme.sendButtonSize)
                    .background(Circle().fill(hasText ? Theme.accent : Theme.kbd))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!hasText)
            .help("Rewrite all 3 with this note (↩)")
            .accessibilityLabel("Rewrite with note")
        }
        .padding(.leading, Theme.noteFieldPadLeading)
        .padding(.trailing, Theme.noteFieldPadTrailing)
        .frame(maxWidth: .infinity, minHeight: Theme.noteFieldHeight, maxHeight: Theme.noteFieldHeight)
        .focusEffectDisabled()   // the glass outline is the focus ring
        .glassCard(Capsule(), selected: model.noteFieldFocused)
        // "Change" / "Edit note" fill the field in: put the cursor at the end instead of selecting it all.
        .background(CursorToEnd(trigger: model.noteFocusRequest))
        .onAppear { focused = true }
        .onChange(of: model.noteFocusRequest) { focused = true }
        .onChange(of: focused) { _, now in model.noteFieldFocused = now }
    }

    private func send() {
        guard hasText else { return }
        model.onSteer(model.noteDraft)
    }
}

/// Once the note field has the keyboard, puts the cursor after the text (AppKit selects it all on focus).
/// Runs when the field appears and again whenever `trigger` changes (the keyboard put back in the field).
/// Works on the field's own editor, found through this view's window, so the panel needn't be the app's
/// key window (Reword never becomes the active app).
private struct CursorToEnd: NSViewRepresentable {
    var trigger = 0

    func makeNSView(context: Context) -> Probe {
        let probe = Probe()
        probe.trigger = trigger
        return probe
    }

    func updateNSView(_ probe: Probe, context: Context) {
        guard probe.trigger != trigger else { return }
        probe.trigger = trigger
        // Let SwiftUI move the focus first, so the old editor isn't the one changed.
        DispatchQueue.main.async { probe.moveWhenFocused(triesLeft: Theme.cursorToEndTries) }
    }

    final class Probe: NSView {
        var trigger = 0

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil else { return }
            moveWhenFocused(triesLeft: Theme.cursorToEndTries)
        }

        /// SwiftUI hands the field the keyboard a moment after it appears; wait for that.
        /// Keeps going until the cursor has stayed at the end for three turns in a row: AppKit may select it all
        /// a moment after focus, later still when the Mac is busy.
        func moveWhenFocused(triesLeft: Int, settled: Int = 0) {
            var settled = settled
            if let editor = window?.firstResponder as? NSTextView {
                let end = NSRange(location: (editor.string as NSString).length, length: 0)
                if editor.selectedRange() == end {
                    settled += 1
                    if settled >= 3 { return }
                } else {
                    settled = 0
                    editor.setSelectedRange(end)
                }
            }
            guard triesLeft > 0, window != nil else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + Theme.cursorToEndInterval) { [weak self] in
                self?.moveWhenFocused(triesLeft: triesLeft - 1, settled: settled)
            }
        }
    }
}

/// "Your note [make it warmer]": grey while rewriting, blue with Change and × once the versions are in.
private struct NoteStrip: View {
    let note: String
    let finished: Bool
    var onChange: () -> Void = {}
    var onRemove: () -> Void = {}

    var body: some View {
        HStack(spacing: Theme.noteStripGap) {
            Image(systemName: "pencil").font(.system(size: Theme.noteIcon, weight: .semibold)).foregroundStyle(Theme.accent)
            Text("Your note").foregroundStyle(Theme.text2)
            Text(note.split(whereSeparator: \.isNewline).joined(separator: " "))
                .fontWeight(.medium)
                .foregroundStyle(finished ? Theme.accent : Theme.text)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.horizontal, Theme.chipPadH)
                .padding(.vertical, Theme.chipPadV)
                .background(finished ? Theme.noteChip : Theme.chip, in: Capsule())
            Spacer(minLength: 4)
            if finished {
                Button("Change", action: onChange).buttonStyle(.popupSmall)
                CloseButton(help: "Remove note", action: onRemove)
            }
        }
        .font(.system(size: Theme.body))
        .padding(.leading, Theme.noteStripPadLeading)
        .padding(.trailing, Theme.headerPadTrailing)
        .frame(height: Theme.headerHeight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Your note: \(note)")
    }
}

extension View {
    /// While rewriting with a note, the old versions stay, dimmed, with a light band sweeping across.
    fileprivate func dimmedWhileRewriting(_ on: Bool) -> some View {
        modifier(DimmedWhileRewriting(on: on))
    }
}

private struct DimmedWhileRewriting: ViewModifier {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(on ? Theme.dimmedCardOpacity : 1)
            .allowsHitTesting(!on)
            .accessibilityHidden(on)
            .overlay {
                if on && !reduceMotion {
                    Sweep().clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                        .allowsHitTesting(false)
                }
            }
    }
}

private struct Sweep: View {
    @State private var moving = false
    var body: some View {
        GeometryReader { geo in
            let band = geo.size.width * Theme.sweepWidth
            LinearGradient(colors: [.clear, Theme.sweep, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: band)
                .offset(x: moving ? geo.size.width : -band)
                .animation(.linear(duration: Theme.sweepDuration).repeatForever(autoreverses: false), value: moving)
        }
        .onAppear { moving = true }
    }
}

private struct CloseButton: View {
    var help = "Close (esc)"
    let action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark").font(.system(size: Theme.closeIcon, weight: .semibold)).foregroundStyle(Theme.text2)
                .frame(width: Theme.closeSize, height: Theme.closeSize)
                .background(Circle().fill(hovering ? Theme.removeHover : .clear))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
        .onHover { hovering = $0 }
    }
}

/// The dark keyboard-hint pill centred under the cards.
private struct HintPill<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: Theme.hintGap) { content }
            .font(.system(size: Theme.hint))
            .foregroundStyle(Theme.hintText)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .glassHint(Capsule())
            .frame(maxWidth: .infinity)
    }
}

private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.system(size: Theme.small))
            configuration.title
        }
    }
}

private struct OriginalStrip: View {
    let text: String
    var body: some View {
        (Text("Your text: ").fontWeight(.medium) + Text(text))
            .font(.system(size: Theme.small))
            .foregroundStyle(Theme.text2)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, 14)
            .frame(height: Theme.headerHeight)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(Capsule())
    }
}

/// A version's text: as tall as it needs up to `maxHeight`, then it scrolls inside the card.
private struct CardText: View {
    let text: String
    let maxHeight: CGFloat
    @State private var naturalHeight: CGFloat = 0

    private var scrolls: Bool { naturalHeight > maxHeight }

    private var label: some View {
        Text(text)
            .font(.system(size: Theme.cardText))
            .lineSpacing(Theme.cardLineSpacing)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        CappedHeight(maxHeight: maxHeight) {
            // Measures the full text; never drawn.
            label.hidden().accessibilityHidden(true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { naturalHeight = $0 }
            ScrollView(.vertical) {
                label.textSelection(.enabled)
                    .padding(.bottom, scrolls ? Theme.cardTextFade : 0)
            }
            .scrollBounceBehavior(.basedOnSize)
            // A soft edge at the bottom when there's more to scroll to.
            .mask {
                VStack(spacing: 0) {
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: scrolls ? Theme.cardTextFade : 0)
                }
            }
        }
    }
}

/// Sizes to the first subview's natural height, capped; shows the second subview in that space.
private struct CappedHeight: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? Theme.popupWidth - 2 * Theme.cardPadH
        let natural = subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: nil)).height ?? 0
        return CGSize(width: width, height: min(natural, maxHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let size = ProposedViewSize(width: bounds.width, height: bounds.height)
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: size)
        }
    }
}

private struct VersionCard<Body: View, Actions: View>: View {
    let number: Int
    let style: RewriteStyle
    let highlighted: Bool
    let delta: String?
    /// Set on finished versions: the Copy / Replace buttons and the matching VoiceOver actions.
    var onCopy: (() -> Void)? = nil
    var onReplace: (() -> Void)? = nil
    @ViewBuilder var content: Body
    @ViewBuilder var actions: Actions
    @State private var hovering = false
    @State private var assistiveTech = VersionCardAccess.isOn

    private var subtitle: String {
        switch style {
        case .polished: "Closest to yours"
        case .concise: "Shorter"
        case .detailed: "A bit fuller"
        }
    }

    private var hasActions: Bool { onCopy != nil }

    /// Copy / Replace show on the default card, on the others while the pointer is over them,
    /// and on every card when VoiceOver or Full Keyboard Access is on.
    private var showsActions: Bool { highlighted || hovering || assistiveTech }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                NumberBadge(number: number, highlighted: highlighted)
                Text(style.title).font(.system(size: Theme.cardTitle, weight: .semibold))
                Text(subtitle).font(.system(size: Theme.hint)).foregroundStyle(Theme.text3)
                Spacer(minLength: 4)
                if let delta {
                    Text(delta)
                        .font(.system(size: Theme.caption, weight: .medium))
                        .foregroundStyle(Theme.text2)
                        .padding(.horizontal, Theme.chipPadH)
                        .padding(.vertical, Theme.chipPadV)
                        .background(Theme.chip, in: Capsule())
                }
            }
            .padding(.bottom, Theme.cardRowGap)
            content
            if hasActions {
                // Always laid out, only faded in, so the card (and the popup) doesn't change size on hover.
                HStack(spacing: Theme.hintGap) {
                    Spacer()
                    actions
                }
                .padding(.top, Theme.actionsTop)
                .opacity(showsActions ? 1 : 0)
                .allowsHitTesting(showsActions)
                .accessibilityHidden(!showsActions)
                .animation(.easeOut(duration: Theme.actionsFade), value: showsActions)
            }
        }
        .padding(.horizontal, Theme.cardPadH)
        .padding(.vertical, Theme.cardPadV)
        .glassCard(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous), selected: highlighted)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(style.title), \(subtitle)")
        .modifier(CardActions(onCopy: onCopy, onReplace: onReplace))
        .onAppear { assistiveTech = VersionCardAccess.isOn }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)) { _ in
            assistiveTech = VersionCardAccess.isOn
        }
    }
}

/// Named "Copy" and "Replace" actions on each card, so VoiceOver can use any version without hovering.
private struct CardActions: ViewModifier {
    let onCopy: (() -> Void)?
    let onReplace: (() -> Void)?

    func body(content: Content) -> some View {
        if let onCopy, let onReplace {
            content
                .accessibilityAction(named: "Copy", onCopy)
                .accessibilityAction(named: "Replace", onReplace)
        } else {
            content
        }
    }
}

private enum VersionCardAccess {
    /// VoiceOver or Full Keyboard Access (Tab moves between all controls) is on.
    static var isOn: Bool {
        NSWorkspace.shared.isVoiceOverEnabled || NSApp.isFullKeyboardAccessEnabled
    }
}

private struct SkeletonLines: View {
    let count: Int
    private let widths: [CGFloat] = [0.95, 0.87, 0.55, 0.42]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.skeletonGap) {
            ForEach(0..<count, id: \.self) { i in
                GeometryReader { geo in
                    Capsule().fill(Theme.skeleton)
                        .frame(width: geo.size.width * (i == count - 1 ? widths[min(i, 3)] * 0.5 : widths[i % 2]))
                }
                .frame(height: Theme.skeletonHeight)
            }
        }
        .padding(.vertical, Theme.skeletonPadV)
    }
}

/// Error messages, with what to do next.
private struct ProblemView: View {
    let problem: PopupModel.Problem
    let model: PopupModel
    /// Set when a rewrite with this note failed: the versions already made are still below.
    var note: String? = nil
    @State private var copiedCommand = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                ErrorIcon(systemName: icon.name, color: icon.color)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: Theme.errorTitle, weight: .semibold))
                    Text(explanation).font(.system(size: Theme.errorBody)).foregroundStyle(Theme.text2).lineSpacing(1.5)
                        .fixedSize(horizontal: false, vertical: true)
                    if note == nil || hasFix { nextSteps.padding(.top, 8) }
                }
            }
            .padding(.horizontal, Theme.cardPadH + 2)
            .padding(.top, Theme.cardPadV + 4)
            .padding(.bottom, 12)

            HStack(spacing: 8) {
                if canRetry {
                    HStack(alignment: .top, spacing: 5) {
                        Image(systemName: "checkmark").font(.system(size: 9, weight: .semibold)).padding(.top, 3)
                        Text("Your text hasn't been changed").fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.system(size: Theme.small))
                    .foregroundStyle(Theme.text2)
                }
                Spacer(minLength: 4)
                if let note {
                    // A tool problem (not installed, not logged in) isn't fixed by changing the note.
                    if hasFix {
                        fixButton
                    } else {
                        Button("Edit note") { model.openNoteField(prefill: note) }.buttonStyle(.popupLarge)
                    }
                    Button("Try again") { model.onSteer(note) }.buttonStyle(.popupLargeProminent)
                } else {
                    buttons
                }
            }
            .padding(.horizontal, Theme.cardPadH)
            .padding(.bottom, Theme.cardPadV)
        }
    }

    @ViewBuilder private var buttons: some View {
        Button("Close", action: model.onClose).buttonStyle(.popupLarge)
        if hasFix {
            fixButton
        } else if case .needsAccessibility = problem {
            Button("Open System Settings…", action: model.onOpenAccessibilitySettings)
                .buttonStyle(.popupLargeProminent)
        }
        if canRetry {
            Button("Try again", action: model.onRetry).buttonStyle(.popupLargeProminent)
        }
    }

    /// Problems with the AI tool itself, which have their own fix.
    private var hasFix: Bool {
        switch problem {
        case .notFound, .notLoggedIn, .usageLimit(.chatgpt): true
        default: false
        }
    }

    @ViewBuilder private var fixButton: some View {
        switch problem {
        case .notFound:
            Button("Set location…", action: model.onOpenAISettings).buttonStyle(.popupLargeTinted)
        case .usageLimit(.chatgpt):
            Button("Settings…", action: model.onOpenAISettings).buttonStyle(.popupLarge)
        case .notLoggedIn:
            Button("Open Terminal", action: model.onOpenTerminal).buttonStyle(.popupLarge)
        default:
            EmptyView()
        }
    }

    private var canRetry: Bool {
        switch problem {
        case .needsAccessibility, .noSelection, .couldNotPaste: false
        default: true
        }
    }

    private var icon: (name: String, color: Color) {
        switch problem {
        case .couldNotPaste: ("doc.on.clipboard", Theme.accent)
        case .timedOut: ("clock", Theme.red)
        case .usageLimit: ("hourglass", Theme.orange)
        case .other: ("exclamationmark.circle", Theme.red)
        case .noSelection: ("text.cursor", Theme.accent)
        default: ("exclamationmark.triangle.fill", Theme.orange)
        }
    }

    private var title: String {
        if note != nil { return "Couldn't rewrite with your note" }
        return switch problem {
        case .notFound(let p): "\(p.toolName) isn't installed"
        case .notLoggedIn(let p): "\(p.toolName) isn't logged in"
        case .usageLimit(let p): "You've hit your \(p.displayName) usage limit"
        case .timedOut: "That took too long"
        case .needsAccessibility: "Accessibility access needed"
        case .noSelection: "No text selected"
        case .couldNotPaste(let name): "Couldn't paste into \(name ?? "that app")"
        case .other: "Something went wrong"
        }
    }

    private var explanation: AttributedString {
        guard note == nil else {
            return problemExplanation + AttributedString(model.noted == nil
                ? " Your first versions are still below."
                : " Your versions are still below.")
        }
        return problemExplanation
    }

    private var problemExplanation: AttributedString {
        switch problem {
        case .notFound(let p):
            try! AttributedString(markdown: "Reword uses \(p.toolName) on this Mac to do the rewriting, but couldn't find the `\(p.command)` command in the usual places.")
        case .notLoggedIn(.claude):
            "Claude Code is installed, but it isn't signed in to your account yet."
        case .notLoggedIn(.chatgpt):
            "Codex is installed, but it isn't signed in to your ChatGPT account yet."
        case .usageLimit(let p):
            AttributedString("Your \(p.displayName) plan has run out of usage for now, so \(p.toolName) can't rewrite this.")
        case .timedOut(let p, let seconds):
            AttributedString("\(p.displayName) didn't reply within \(seconds) seconds. It might be busy, or your connection dropped for a moment.")
        case .needsAccessibility:
            "Reword can't copy or replace your highlighted text until you allow it in System Settings."
        case .noSelection:
            "Highlight some text first, then press the shortcut."
        case .couldNotPaste(let name):
            AttributedString("\(name ?? "The app") isn't open any more or couldn't be brought to the front, so Reword didn't paste. The new version is on your clipboard: press ⌘V where you want it.")
        case .other(let message):
            AttributedString(message)
        }
    }

    @ViewBuilder private var nextSteps: some View {
        switch problem {
        case .notFound(.claude):
            VStack(alignment: .leading, spacing: 5) {
                NumberedStep(number: 1, text: "Install Claude Code, then try again.")
                NumberedStep(number: 2, text: "Already installed somewhere else? Set where it is in Settings.")
            }
        case .notFound(.chatgpt):
            VStack(alignment: .leading, spacing: 5) {
                NumberedStep(number: 1, text: "Install OpenAI's Codex, then run codex login in Terminal and choose Sign in with ChatGPT.")
                NumberedStep(number: 2, text: "Already installed somewhere else? Set where it is in Settings.")
            }
        case .notLoggedIn(let p):
            VStack(alignment: .leading, spacing: 8) {
                Text(p == .chatgpt
                     ? "Open Terminal, run this and choose Sign in with ChatGPT. Then come back and try again."
                     : "Open Terminal, run this and sign in. Then come back and try again.")
                    .font(.system(size: Theme.body))
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text(p.loginCommand).font(.system(size: Theme.body, design: .monospaced))
                    Spacer()
                    Button {
                        SelectionService.copyToClipboard(p.loginCommand)
                        copiedCommand = true
                    } label: {
                        Label(copiedCommand ? "Copied" : "Copy", systemImage: copiedCommand ? "checkmark" : "doc.on.doc")
                            .labelStyle(CompactLabelStyle())
                    }
                    .buttonStyle(.popup)
                }
                .padding(.leading, 12)
                .padding(.trailing, 4)
                .padding(.vertical, 4)
                .background(Theme.kbd, in: RoundedRectangle(cornerRadius: Theme.commandRadius, style: .continuous))
            }
        case .timedOut:
            Text("Try again. If it keeps happening, check you're online.")
                .font(.system(size: Theme.body))
        case .usageLimit(let p):
            Text(p == .chatgpt
                 ? "Try again when your limit resets, or switch to Claude in Settings."
                 : "Try again when your limit resets.")
                .font(.system(size: Theme.body))
                .fixedSize(horizontal: false, vertical: true)
        default:
            EmptyView()
        }
    }
}

/// "1.  text" with the text wrapping under itself, not under the number.
private struct NumberedStep: View {
    let number: Int
    let text: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(number).").monospacedDigit()
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: Theme.body))
    }
}

/// The blue spinning ring from the loading design.
private struct LoadingRing: View {
    @State private var spinning = false
    var body: some View {
        ZStack {
            Circle().stroke(Theme.kbd, lineWidth: Theme.ringWidth)
            Circle()
                .trim(from: 0, to: 0.3)
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: Theme.ringWidth, lineCap: .round))
                .rotationEffect(.degrees(spinning ? 360 : 0))
                .animation(.linear(duration: 0.9).repeatForever(autoreverses: false), value: spinning)
        }
        .frame(width: Theme.ringSize, height: Theme.ringSize)
        .onAppear { spinning = true }
    }
}
