import RewordCore
import SwiftUI

/// The floating popup. Placeholder look: all behaviour lives in PopupModel / AppController.
struct PopupView: View {
    let model: PopupModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch model.state {
            case .loading:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Rewriting…").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 60)

            case .loaded(let rewrites):
                ForEach(Array(rewrites.all.enumerated()), id: \.offset) { index, item in
                    VersionRow(number: index + 1, style: item.style, text: item.text,
                               onCopy: { model.onCopy(item.style) },
                               onReplace: { model.onReplace(item.style) })
                }
                Text("Return replaces with Polished · 1–3 pick one · Esc closes")
                    .font(.caption)
                    .foregroundStyle(.secondary)

            case .failed(let message, let needsAccessibility):
                Text(message)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    if needsAccessibility {
                        Button("Open System Settings") { model.onOpenAccessibilitySettings() }
                    }
                    Spacer()
                    Button("Close") { model.onClose() }
                }
            }
        }
        .padding(14)
        .frame(width: 420)
    }
}

private struct VersionRow: View {
    let number: Int
    let style: RewriteStyle
    let text: String
    let onCopy: () -> Void
    let onReplace: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(number). \(style.title)").font(.headline)
                Spacer()
                Button("Copy", action: onCopy)
                Button("Replace", action: onReplace)
            }
            Text(text)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
