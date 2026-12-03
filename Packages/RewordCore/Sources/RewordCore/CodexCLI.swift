import Foundation

/// Everything specific to running OpenAI's Codex CLI (`codex exec`) for ChatGPT rewrites.
///
/// Written against codex 0.173.0 (Dec 2026) and its source; not yet run against a real install.
/// `--ignore-user-config`, `--ignore-rules`, `--ephemeral` and `project_doc_max_bytes` are only
/// confirmed in the source on main, not in that release. Each flag is in `lockdownFlags` below, so it's
/// one line to change. CODEX_HOME is left alone: changing it would lose the ChatGPT login.
public enum CodexCLI {
    /// Flags that keep each call small, private and free of the owner's own Codex setup.
    public static let lockdownFlags: [String] = [
        "--ephemeral",                          // don't save the session to disk
        "--skip-git-repo-check",                // it runs from the temp folder, which isn't a git repo
        "--sandbox", "read-only",               // it never needs to write anything
        "--ignore-user-config",                 // ignore ~/.codex/config.toml (MCP servers, profiles, hooks)
        "--ignore-rules",                       // ignore the owner's exec-policy rules
        "--color", "never",
        "--json",                               // JSONL events on stdout; see `parse`
        "-c", #"model_reasoning_effort="low""#,  // quick: this is tidying text, not solving problems
        "-c", "project_root_markers=[]",        // don't walk up looking for a project
        "-c", "project_doc_max_bytes=0",        // load no AGENTS.md, so nothing changes the voice
        "-c", #"web_search="disabled""#,
        "-c", "features.shell_tool=false",      // no tools: it only needs to write the reply
        "-c", "features.view_image_tool=false",
        "-c", #"history.persistence="none""#,   // keep the owner's text out of ~/.codex/history.jsonl
    ]

    /// `codex exec <flags> -m <model> -`: the prompt goes in on stdin.
    public static func arguments(model: String) -> [String] {
        ["exec"] + lockdownFlags + ["-m", model, "-"]
    }

    // MARK: - Output

    /// One line of `codex exec --json` output. Only the fields Reword reads.
    struct Event: Decodable {
        struct Item: Decodable {
            let type: String?
            let text: String?
        }
        struct Failure: Decodable {
            let message: String?
        }
        let type: String?
        let item: Item?
        let error: Failure?
        let message: String?
    }

    /// Turns `codex exec --json` output into `Rewrites`. The answer is the `text` of the last
    /// `item.completed` agent message. `turn.failed` or `error` events, or a non-zero exit, mean it failed.
    public static func parse(stdout: String, stderr: String = "", exitCode: Int32 = 0) throws -> Rewrites {
        let decoder = JSONDecoder()
        let events = stdout.split(whereSeparator: \.isNewline).compactMap { line -> Event? in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("{") else { return nil }
            return try? decoder.decode(Event.self, from: Data(trimmed.utf8))
        }

        var answer: String?
        var failures: [String] = []
        for event in events {
            switch event.type {
            case "item.completed" where event.item?.type == "agent_message":
                answer = event.item?.text
            case "turn.failed":
                failures.append(event.error?.message ?? event.message ?? "")
            case "error":
                failures.append(event.message ?? event.error?.message ?? "")
            default:
                break
            }
        }

        if !failures.isEmpty || exitCode != 0 {
            // Only look for login or limit problems where Codex reports errors, never in the reply itself
            // (the owner's own message could mention them).
            var errorTexts = failures + [stderr]
            if events.isEmpty { errorTexts.append(stdout) }
            if looksLikeUsageLimit(errorTexts) { throw RewriteError.usageLimit(.chatgpt) }
            if looksLikeNotLoggedIn(errorTexts) { throw RewriteError.notLoggedIn(.chatgpt) }
            let detail = failures.lazy.compactMap { ResponseParser.firstLine(of: $0) }.first
                ?? ResponseParser.firstLine(of: stderr)
                ?? (events.isEmpty ? ResponseParser.firstLine(of: stdout) : nil)
                ?? "exit code \(exitCode)"
            throw RewriteError.failed(.chatgpt, detail)
        }

        guard let answer, !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RewriteError.badResponse(.chatgpt, events.isEmpty ? "The reply wasn't in the expected format." : "The reply was empty.")
        }
        return try ResponseParser.parseVersions(answer, provider: .chatgpt)
    }

    /// "You’ve hit your usage limit" (curly apostrophe in Codex; straight one accepted too) or "You hit your spend cap".
    static func looksLikeUsageLimit(_ texts: [String]) -> Bool {
        let haystack = texts.joined(separator: "\n").lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        return ["you've hit your usage limit", "you hit your spend cap"].contains { haystack.contains($0) }
    }

    static func looksLikeNotLoggedIn(_ texts: [String]) -> Bool {
        let haystack = texts.joined(separator: "\n").lowercased()
        let markers = ["not logged in", "codex login", "unauthorized", "token has expired",
                       "refresh token", "please sign in", "login required"]
        return markers.contains { haystack.contains($0) }
    }

    // MARK: - Health

    enum LoginStatus: Equatable {
        case chatGPT
        /// Works, but rewrites are billed to the API key rather than the ChatGPT plan.
        case apiKey
        case notLoggedIn
    }

    /// Reads `codex login status`, which prints to stderr: "Logged in using ChatGPT" or
    /// "API key configured - …" (exit 0), or "Not logged in" (exit 1). Nil if it says something else.
    static func parseLoginStatus(stdout: String, stderr: String, exitCode: Int32) -> LoginStatus? {
        let text = (stderr + "\n" + stdout).lowercased()
        if text.contains("not logged in") { return .notLoggedIn }
        guard exitCode == 0 else { return text.contains("logged in using") || text.contains("api key configured") ? .notLoggedIn : nil }
        if text.contains("api key configured") { return .apiKey }
        if text.contains("logged in using") { return .chatGPT }
        return nil
    }
}
