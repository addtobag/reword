import Foundation

/// Turns the output of `claude -p --output-format json` into `Rewrites`. (Codex output: `CodexCLI.parse`.)
///
/// The CLI prints an envelope like `{"type":"result","is_error":false,"result":"<model text>", ...}`.
/// The model text should itself be a JSON object with polished/concise/detailed keys.
public enum ResponseParser {
    struct Envelope: Decodable {
        let type: String?
        let is_error: Bool?
        let result: String?
        let api_error_status: Int?
    }

    struct Versions: Decodable {
        let polished: String?
        let concise: String?
        let detailed: String?
    }

    /// Parses the CLI's stdout (and stderr, used for error detection only).
    public static func parse(stdout: String, stderr: String = "", exitCode: Int32 = 0) throws -> Rewrites {
        let envelope = findEnvelope(in: stdout)

        // Only look for login problems where the CLI reports errors: stderr, a 401, the result text of an
        // error envelope, or plain-text stdout from a failed run. Never in a successful reply, which is the
        // owner's own message rewritten and could well mention "not logged in".
        var errorTexts = [stderr]
        if envelope?.is_error == true { errorTexts.append(envelope?.result ?? "") }
        if envelope == nil && exitCode != 0 { errorTexts.append(stdout) }
        if envelope?.api_error_status == 401 || looksLikeNotLoggedIn(errorTexts) {
            throw RewriteError.notLoggedIn(.claude)
        }

        guard let envelope else {
            if exitCode != 0 {
                throw RewriteError.failed(.claude, firstLine(of: stderr.isEmpty ? stdout : stderr) ?? "exit code \(exitCode)")
            }
            throw RewriteError.badResponse(.claude, "The reply wasn't in the expected format.")
        }

        if envelope.is_error == true || exitCode != 0 {
            let detail = firstLine(of: envelope.result ?? "") ?? firstLine(of: stderr) ?? "exit code \(exitCode)"
            throw RewriteError.failed(.claude, detail)
        }

        guard let result = envelope.result, !result.isEmpty else {
            throw RewriteError.badResponse(.claude, "The reply was empty.")
        }
        return try parseVersions(result, provider: .claude)
    }

    /// Parses the model's own text, tolerating code fences or a sentence around the JSON.
    public static func parseVersions(_ text: String, provider: Provider = .claude) throws -> Rewrites {
        guard let json = extractJSONObject(from: text),
              let data = json.data(using: .utf8),
              let versions = try? JSONDecoder().decode(Versions.self, from: data)
        else {
            throw RewriteError.badResponse(provider, "The versions weren't valid JSON.")
        }

        func clean(_ value: String?) -> String? {
            guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
            return trimmed
        }

        guard let polished = clean(versions.polished),
              let concise = clean(versions.concise),
              let detailed = clean(versions.detailed)
        else {
            throw RewriteError.badResponse(provider, "One or more versions were missing.")
        }
        return Rewrites(polished: polished, concise: concise, detailed: detailed)
    }

    /// Returns the outermost `{ ... }` in the text, skipping braces inside JSON strings.
    static func extractJSONObject(from text: String) -> String? {
        let chars = Array(text)
        guard let start = chars.firstIndex(of: "{") else { return nil }
        var depth = 0
        var inString = false
        var escaped = false
        for i in start..<chars.count {
            let c = chars[i]
            if inString {
                if escaped { escaped = false }
                else if c == "\\" { escaped = true }
                else if c == "\"" { inString = false }
                continue
            }
            switch c {
            case "\"": inString = true
            case "{": depth += 1
            case "}":
                depth -= 1
                if depth == 0 { return String(chars[start...i]) }
            default: break
            }
        }
        return nil
    }

    /// The CLI may print warnings before the envelope, so try each line from the end.
    static func findEnvelope(in stdout: String) -> Envelope? {
        let decoder = JSONDecoder()
        let trimmed = stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        if let data = trimmed.data(using: .utf8),
           let env = try? decoder.decode(Envelope.self, from: data), env.type != nil || env.result != nil {
            return env
        }
        for line in trimmed.split(separator: "\n").reversed() where line.hasPrefix("{") {
            if let data = line.data(using: .utf8),
               let env = try? decoder.decode(Envelope.self, from: data), env.type != nil || env.result != nil {
                return env
            }
        }
        return nil
    }

    static func looksLikeNotLoggedIn(_ texts: [String]) -> Bool {
        let haystack = texts.joined(separator: "\n").lowercased()
        let markers = ["not logged in", "please run /login", "invalid api key", "oauth token has expired",
                       "authentication_error", "login required"]
        return markers.contains { haystack.contains($0) }
    }

    static func firstLine(of text: String) -> String? {
        text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }
    }
}
