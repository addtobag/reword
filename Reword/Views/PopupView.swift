import AppKit
import RewordCore
import SwiftUI

/// The floating popup (design D-92: loading, three versions, errors). Behaviour lives in PopupModel / AppController.
struct PopupView: View {
    let model: PopupModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, Theme.pad)
                .padding(.top, 11)
                .padding(.bottom, 9)

            if !model.original.isEmpty {
                OriginalStrip(text: model.originalPreview)
                    .padding(.horizontal, Theme.pad)
            }

            content
        }
        .frame(width: Theme.popupWidth)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: Theme.popupRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.popupRadius).strokeBorder(Theme.separator, lineWidth: 0.5))
    }

    @ViewBuilder private var header: some View {
        HStack(spacing: 7) {
            switch model.state {
            case .loading(let started):
                ProgressView().controlSize(.small).scaleEffect(0.8).frame(width: 16, height: 16)
                Text("Rewording…").font(.system(size: Theme.body, weight: .semibold))
                TimelineView(.periodic(from: started, by: 1)) { context in
                    Text("\(max(0, Int(context.date.timeIntervalSince(started))))s")
                        .font(.system(size: Theme.small).monospacedDigit())
                        .foregroundStyle(Theme.text2)
                }
            case .loaded(_, let took):
                RewordGlyphView(size: 15).foregroundStyle(Theme.accent)
                Text("Reword").font(.system(size: Theme.body, weight: .semibold))
                Text("3 versions · \(String(format: "%.1f", took))s")
                    .font(.system(size: Theme.small)).foregroundStyle(Theme.text2)
            case .failed:
                RewordGlyphView(size: 15).foregroundStyle(Theme.accent)
                Text("Reword").font(.system(size: Theme.body, weight: .semibold))
            }
            Spacer()
            Button(action: model.onClose) {
                Image(systemName: "xmark").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.text2)
                    .frame(width: 16, height: 16).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Close (esc)")
        }
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .loading:
            VStack(spacing: 6) {
                ForEach(Array(RewriteStyle.allCases.enumerated()), id: \.offset) { index, style in
                    VersionCard(number: index + 1, style: style, highlighted: index == 0) {
                        SkeletonLines(count: [3, 2, 4][index])
                    } actions: { EmptyView() }
                }
            }
            .padding(Theme.pad - 4)
            .padding(.top, 2)
            Divider().opacity(0.6)
            HStack {
                Text("Usually takes 3 to 8 seconds").font(.system(size: Theme.small)).foregroundStyle(Theme.text2)
                Spacer()
                KeyCap(label: "esc")
                Text("Cancel").font(.system(size: Theme.small)).foregroundStyle(Theme.text2)
            }
            .padding(.horizontal, Theme.pad)
            .padding(.vertical, 8)

        case .loaded(let rewrites, _):
            VStack(spacing: 6) {
                ForEach(Array(rewrites.all.enumerated()), id: \.offset) { index, item in
                    VersionCard(number: index + 1, style: item.style, highlighted: index == 0) {
                        Text(item.text)
                            .font(.system(size: Theme.body))
                            .lineSpacing(2)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } actions: {
                        Button { model.onCopy(item.style) } label: {
                            Label("Copy", systemImage: "doc.on.doc").labelStyle(CompactLabelStyle())
                        }
                        .buttonStyle(.popup)
                        Button("Replace") { model.onReplace(item.style) }
                            .buttonStyle(PopupButtonStyle(prominent: index == 0))
                    }
                }
            }
            .padding(Theme.pad - 4)
            .padding(.top, 2)
            Divider().opacity(0.6)
            HStack(spacing: 5) {
                KeyCap(label: "↩")
                Text("Replace with Polished")
                KeyCap(label: "1").padding(.leading, 8)
                KeyCap(label: "2")
                KeyCap(label: "3")
                Text("Replace with that one")
                Spacer(minLength: 4)
                KeyCap(label: "esc")
                Text("Close")
            }
            .font(.system(size: Theme.caption))
            .foregroundStyle(Theme.text2)
            .lineLimit(1)
            .padding(.horizontal, Theme.pad)
            .padding(.vertical, 8)

        case .failed(let problem):
            ProblemView(problem: problem, model: model)
        }
    }
}

private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.font(.system(size: 10))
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
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.kbd, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
    }
}

private struct VersionCard<Body: View, Actions: View>: View {
    let number: Int
    let style: RewriteStyle
    let highlighted: Bool
    @ViewBuilder var content: Body
    @ViewBuilder var actions: Actions

    private var subtitle: String {
        switch style {
        case .polished: "Closest to yours"
        case .concise: "Shorter"
        case .detailed: "A bit fuller"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                NumberBadge(number: number, highlighted: highlighted)
                Text(style.title).font(.system(size: Theme.body, weight: .semibold))
                Text(subtitle).font(.system(size: Theme.caption)).foregroundStyle(Theme.text3)
                Spacer(minLength: 4)
                actions
            }
            .frame(minHeight: 22)
            content
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(highlighted ? Theme.selectedFill : Theme.card, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius)
                .strokeBorder(highlighted ? Theme.accent.opacity(0.55) : Theme.separator.opacity(0.5),
                              lineWidth: highlighted ? 1 : 0.5)
        )
    }
}

private struct SkeletonLines: View {
    let count: Int
    private let widths: [CGFloat] = [0.95, 0.87, 0.55, 0.42]

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(0..<count, id: \.self) { i in
                GeometryReader { geo in
                    Capsule().fill(Theme.skeleton)
                        .frame(width: geo.size.width * (i == count - 1 ? widths[min(i, 3)] * 0.5 : widths[i % 2]))
                }
                .frame(height: 6)
            }
        }
        .padding(.vertical, 3)
    }
}

/// Error messages, with what to do next.
private struct ProblemView: View {
    let problem: PopupModel.Problem
    let model: PopupModel
    @State private var copiedCommand = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                ErrorIcon(systemName: icon.name, color: icon.color)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 14, weight: .semibold))
                    Text(explanation).font(.system(size: 12.5)).foregroundStyle(Theme.text2).lineSpacing(1.5)
                        .fixedSize(horizontal: false, vertical: true)
                    nextSteps.padding(.top, 8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            HStack(spacing: 8) {
                if problem != .needsAccessibility && problem != .noSelection {
                    HStack(alignment: .top, spacing: 5) {
                        Image(systemName: "checkmark").font(.system(size: 9, weight: .semibold)).padding(.top, 3)
                        Text("Your text hasn't been changed").fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.system(size: Theme.small))
                    .foregroundStyle(Theme.text2)
                }
                Spacer(minLength: 4)
                Button("Close", action: model.onClose).buttonStyle(.popupLarge)
                switch problem {
                case .claudeNotFound:
                    Button("Set location…", action: model.onSetClaudeLocation).buttonStyle(.popupLarge)
                case .notLoggedIn:
                    Button("Open Terminal", action: model.onOpenTerminal).buttonStyle(.popupLarge)
                case .needsAccessibility:
                    Button("Open System Settings…", action: model.onOpenAccessibilitySettings)
                        .buttonStyle(.popupLargeProminent)
                default:
                    EmptyView()
                }
                if problem != .needsAccessibility && problem != .noSelection {
                    Button("Try again", action: model.onRetry).buttonStyle(.popupLargeProminent)
                }
            }
            .padding(.horizontal, Theme.pad + 4)
            .padding(.bottom, 12)
        }
    }

    private var icon: (name: String, color: Color) {
        switch problem {
        case .timedOut: ("clock", Theme.red)
        case .other: ("exclamationmark.circle", Theme.red)
        case .noSelection: ("text.cursor", Theme.accent)
        default: ("exclamationmark.triangle.fill", Theme.orange)
        }
    }

    private var title: String {
        switch problem {
        case .claudeNotFound: "Claude Code isn't installed"
        case .notLoggedIn: "Claude Code isn't logged in"
        case .timedOut: "That took too long"
        case .needsAccessibility: "Accessibility access needed"
        case .noSelection: "No text selected"
        case .other: "Something went wrong"
        }
    }

    private var explanation: AttributedString {
        switch problem {
        case .claudeNotFound:
            try! AttributedString(markdown: "Reword uses Claude Code on this Mac to do the rewriting, but couldn't find the `claude` command in the usual places.")
        case .notLoggedIn:
            "Claude Code is installed, but it isn't signed in to your account yet."
        case .timedOut(let seconds):
            AttributedString("Claude didn't reply within \(seconds) seconds. It might be busy, or your connection dropped for a moment.")
        case .needsAccessibility:
            "Reword can't copy or replace your highlighted text until you allow it in System Settings."
        case .noSelection:
            "Highlight some text first, then press the shortcut."
        case .other(let message):
            AttributedString(message)
        }
    }

    @ViewBuilder private var nextSteps: some View {
        switch problem {
        case .claudeNotFound:
            VStack(alignment: .leading, spacing: 5) {
                Text("1.  Install Claude Code, then try again.")
                Text("2.  Already installed somewhere else? Set where it is in Settings.")
            }
            .font(.system(size: Theme.body))
            .fixedSize(horizontal: false, vertical: true)
        case .notLoggedIn:
            VStack(alignment: .leading, spacing: 8) {
                Text("Open Terminal, run this and sign in. Then come back and try again.")
                    .font(.system(size: Theme.body))
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text("claude").font(.system(size: Theme.body, design: .monospaced))
                    Spacer()
                    Button {
                        SelectionService.copyToClipboard("claude")
                        copiedCommand = true
                    } label: {
                        Label(copiedCommand ? "Copied" : "Copy", systemImage: copiedCommand ? "checkmark" : "doc.on.doc")
                            .labelStyle(CompactLabelStyle())
                    }
                    .buttonStyle(.popup)
                }
                .padding(.leading, 8)
                .padding(.trailing, 4)
                .padding(.vertical, 4)
                .background(Theme.kbd, in: RoundedRectangle(cornerRadius: 6))
            }
        case .timedOut:
            Text("Try again. If it keeps happening, check you're online.")
                .font(.system(size: Theme.body))
        default:
            EmptyView()
        }
    }
}
