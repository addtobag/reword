import RewordCore
import SwiftUI

/// Paste text, run the Rewriter, see what comes back. For checking the prompt and voice.
struct DebugView: View {
    let settings: SettingsStore
    @State private var input = ""
    @State private var output = ""
    @State private var running = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Text to rewrite").font(.headline)
            TextEditor(text: $input)
                .font(.body)
                .frame(minHeight: 100)
            HStack {
                Button("Rewrite") { Task { await run() } }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(running)
                if running { ProgressView().controlSize(.small) }
                Spacer()
                Text("\(settings.provider.displayName) · \(settings.activeModel)").foregroundStyle(.secondary)
            }
            Text("Result").font(.headline)
            ScrollView {
                Text(output)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 200)
        }
        .padding()
        .frame(minWidth: 520, minHeight: 480)
    }

    private func run() async {
        running = true
        defer { running = false }
        let start = Date()
        do {
            let r = try await settings.makeRewriter().rewrite(input)
            let took = String(format: "%.1fs", Date().timeIntervalSince(start))
            output = "Took \(took)\n\n" + r.all.map { "\($0.style.title):\n\($0.text)" }.joined(separator: "\n\n")
        } catch {
            output = "Error: \(error.localizedDescription)"
        }
    }
}
