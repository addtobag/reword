import Foundation
import RewordCore

// Runs the real Rewriter once. Text comes from stdin.
// Usage: echo "hey can u send me that" | swift run reword-smoke [--model sonnet] [--note "UK English, casual"]
var model = Rewriter.defaultModel
var note = ""
var args = Array(CommandLine.arguments.dropFirst())
while !args.isEmpty {
    let flag = args.removeFirst()
    guard let value = args.first else { break }
    args.removeFirst()
    if flag == "--model" { model = value } else if flag == "--note" { note = value }
}

let input = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
let rewriter = Rewriter(model: model, voice: VoiceProfile(styleNote: note))
let start = Date()
do {
    let r = try await rewriter.rewrite(input)
    print(String(format: "Took %.1fs\n", Date().timeIntervalSince(start)))
    for (style, text) in r.all { print("== \(style.title)\n\(text)\n") }
} catch {
    FileHandle.standardError.write(Data("Error: \(error.localizedDescription)\n".utf8))
    exit(1)
}
