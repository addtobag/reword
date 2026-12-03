import XCTest
@testable import RewordCore

/// ChatGPT through `codex exec`. Codex isn't installed on the build Mac, so these use sample output
/// in the shape codex 0.173.0 prints with `--json`.
final class CodexArgumentsTests: XCTestCase {
    func testArgumentsAreLockedDownAndPromptComesFromStdin() {
        let args = Rewriter(provider: .chatgpt).arguments()
        XCTAssertEqual(args.first, "exec")
        XCTAssertEqual(args.last, "-", "prompt must be read from stdin")
        XCTAssertEqual(value(after: "-m", in: args), "gpt-6.2-sol", "default model")
        XCTAssertEqual(value(after: "--sandbox", in: args), "read-only")
        XCTAssertEqual(value(after: "--color", in: args), "never")
        for flag in ["--ephemeral", "--skip-git-repo-check", "--ignore-user-config", "--ignore-rules", "--json"] {
            XCTAssertTrue(args.contains(flag), "missing \(flag)")
        }
        let configs = args.indices.filter { args[$0] == "-c" }.map { args[$0 + 1] }
        XCTAssertEqual(Set(configs), [
            #"model_reasoning_effort="low""#, "project_root_markers=[]", "project_doc_max_bytes=0",
            #"web_search="disabled""#, "features.shell_tool=false", "features.view_image_tool=false",
            #"history.persistence="none""#,
        ])
        XCTAssertFalse(args.contains { $0.contains("CODEX_HOME") })
        XCTAssertFalse(args.contains("--system-prompt"), "Claude flags must not leak into codex")
    }

    func testModelChoiceAndBlankFallback() {
        XCTAssertEqual(value(after: "-m", in: Rewriter(provider: .chatgpt, model: "gpt-6-luna").arguments()), "gpt-6-luna")
        XCTAssertEqual(value(after: "-m", in: Rewriter(provider: .chatgpt, model: "  ").arguments()), "gpt-6.2-sol")
    }

    func testModelLists() {
        XCTAssertEqual(Provider.chatgpt.models.map(\.id), ["gpt-6.2-sol", "gpt-6-luna", "gpt-6.2-astra"])
        XCTAssertEqual(Provider.claude.models.map(\.id), ["sonnet", "opus", "haiku"])
        XCTAssertEqual(Provider.claude.defaultModel, "sonnet")
        XCTAssertEqual(Provider.claude.modelName("sonnet"), "Sonnet")
        XCTAssertEqual(Provider.claude.modelName("claude-x"), "Claude-x")
        XCTAssertEqual(Provider.chatgpt.modelName("gpt-6-luna"), "GPT-6 Luna")
    }

    private func value(after flag: String, in args: [String]) -> String? {
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}

final class CodexParseTests: XCTestCase {
    private let versions = #"{"polished": "Hi Sam, can you send me the file?", "concise": "Send the file?", "detailed": "Hi Sam, can you send me the file today?"}"#

    private func line(_ obj: [String: Any]) -> String {
        String(decoding: try! JSONSerialization.data(withJSONObject: obj), as: UTF8.self)
    }

    private func agentMessage(_ text: String, id: String = "item_1") -> String {
        line(["type": "item.completed", "item": ["id": id, "type": "agent_message", "text": text]])
    }

    private var preamble: [String] {
        [line(["type": "thread.started", "thread_id": "abc"]), line(["type": "turn.started"])]
    }

    private let turnCompleted = #"{"type":"turn.completed","usage":{"input_tokens":1200,"cached_input_tokens":0,"output_tokens":80}}"#

    func testNormalRun() throws {
        let stdout = (preamble + [
            line(["type": "item.completed", "item": ["id": "item_0", "type": "reasoning", "text": "**Tidying**"]]),
            agentMessage(versions),
            turnCompleted,
        ]).joined(separator: "\n") + "\n"
        let r = try CodexCLI.parse(stdout: stdout, stderr: "Reading prompt from stdin...\n", exitCode: 0)
        XCTAssertEqual(r, Rewrites(polished: "Hi Sam, can you send me the file?", concise: "Send the file?",
                                   detailed: "Hi Sam, can you send me the file today?"))
    }

    func testLastAgentMessageWins() throws {
        let stdout = (preamble + [agentMessage("Working on it", id: "item_0"), agentMessage(versions), turnCompleted])
            .joined(separator: "\n")
        XCTAssertEqual(try CodexCLI.parse(stdout: stdout).concise, "Send the file?")
    }

    func testIgnoresNonJSONLines() throws {
        let stdout = "WARNING: something\n" + agentMessage(versions) + "\n"
        XCTAssertEqual(try CodexCLI.parse(stdout: stdout).concise, "Send the file?")
    }

    func testErrorEventFails() {
        let stdout = (preamble + [line(["type": "error", "message": "stream disconnected before completion"])]).joined(separator: "\n")
        XCTAssertThrowsError(try CodexCLI.parse(stdout: stdout, exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .failed(.chatgpt, "stream disconnected before completion"))
        }
    }

    func testTurnFailedFailsEvenWithExitZero() {
        let stdout = (preamble + [
            agentMessage(versions),
            line(["type": "turn.failed", "error": ["message": "The model `gpt-bogus` does not exist"]]),
        ]).joined(separator: "\n")
        XCTAssertThrowsError(try CodexCLI.parse(stdout: stdout, exitCode: 0)) {
            XCTAssertEqual($0 as? RewriteError, .failed(.chatgpt, "The model `gpt-bogus` does not exist"))
        }
    }

    func testEmptyOutputIsBadResponse() {
        XCTAssertThrowsError(try CodexCLI.parse(stdout: "", exitCode: 0)) {
            guard case RewriteError.badResponse(.chatgpt, _) = $0 else { return XCTFail("got \($0)") }
        }
        let noMessage = (preamble + [turnCompleted]).joined(separator: "\n")
        XCTAssertThrowsError(try CodexCLI.parse(stdout: noMessage, exitCode: 0)) {
            XCTAssertEqual($0 as? RewriteError, .badResponse(.chatgpt, "The reply was empty."))
        }
        XCTAssertThrowsError(try CodexCLI.parse(stdout: agentMessage("   "), exitCode: 0)) {
            XCTAssertEqual($0 as? RewriteError, .badResponse(.chatgpt, "The reply was empty."))
        }
    }

    func testProseReplyIsBadResponse() {
        XCTAssertThrowsError(try CodexCLI.parse(stdout: agentMessage("Sure! Here are three versions..."))) {
            guard case RewriteError.badResponse(.chatgpt, _) = $0 else { return XCTFail("got \($0)") }
        }
    }

    func testExitOneWithOnlyStderrFails() {
        XCTAssertThrowsError(try CodexCLI.parse(stdout: "", stderr: "\nError: something broke\n", exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .failed(.chatgpt, "Error: something broke"))
        }
    }

    // MARK: - Usage limit

    func testUsageLimitWithCurlyApostrophe() {
        let stdout = (preamble + [line(["type": "turn.failed", "error": ["message":
            "You\u{2019}ve hit your usage limit. Upgrade to Pro or try again in 2 hours."]])]).joined(separator: "\n")
        XCTAssertThrowsError(try CodexCLI.parse(stdout: stdout, exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .usageLimit(.chatgpt))
        }
    }

    func testSpendCapInErrorEvent() {
        let stdout = line(["type": "error", "message": "You hit your spend cap. Raise it in settings."])
        XCTAssertThrowsError(try CodexCLI.parse(stdout: stdout, exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .usageLimit(.chatgpt))
        }
    }

    func testUsageLimitInStderr() {
        XCTAssertThrowsError(try CodexCLI.parse(stdout: "", stderr: "ERROR: You've hit your usage limit.", exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .usageLimit(.chatgpt))
        }
    }

    // MARK: - Login

    func testNotLoggedInFromStderr() {
        XCTAssertThrowsError(try CodexCLI.parse(stdout: "", stderr: "Not logged in. Run `codex login`.", exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .notLoggedIn(.chatgpt))
        }
    }

    func testUnauthorizedTurnFailedIsNotLoggedIn() {
        let stdout = line(["type": "turn.failed", "error": ["message": "unexpected status 401 Unauthorized: token expired"]])
        XCTAssertThrowsError(try CodexCLI.parse(stdout: stdout, exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .notLoggedIn(.chatgpt))
        }
    }

    func testReplyMentioningLimitsOrLoginIsNotAnError() throws {
        let text = #"{"polished": "You've hit your usage limit and you're not logged in.", "concise": "Not logged in.", "detailed": "Run codex login, you hit your spend cap."}"#
        let r = try CodexCLI.parse(stdout: agentMessage(text), stderr: "", exitCode: 0)
        XCTAssertEqual(r.concise, "Not logged in.")
    }

    func testLoginStatusParsing() {
        XCTAssertEqual(CodexCLI.parseLoginStatus(stdout: "", stderr: "Logged in using ChatGPT\n", exitCode: 0), .chatGPT)
        XCTAssertEqual(CodexCLI.parseLoginStatus(stdout: "", stderr: "API key configured - sk-proj-***ABCD\n", exitCode: 0), .apiKey)
        XCTAssertEqual(CodexCLI.parseLoginStatus(stdout: "", stderr: "Not logged in\n", exitCode: 1), .notLoggedIn)
        XCTAssertNil(CodexCLI.parseLoginStatus(stdout: "", stderr: "Error: unknown subcommand", exitCode: 2))
    }

    func testErrorMessagesNameTheRightTool() {
        XCTAssertEqual(RewriteError.notFound(.chatgpt).localizedDescription,
                       "Couldn't find Codex. Install it, or set the path to `codex` in Settings.")
        XCTAssertEqual(RewriteError.notLoggedIn(.chatgpt).localizedDescription,
                       "Codex isn't logged in. Open Terminal, run `codex login`, and log in.")
        XCTAssertEqual(RewriteError.notFound(.claude).localizedDescription,
                       "Couldn't find Claude Code. Install it, or set the path to `claude` in Settings.")
        XCTAssertTrue(RewriteError.usageLimit(.chatgpt).localizedDescription.contains("ChatGPT usage limit"))
    }
}

private struct StatusRunner: ProcessRunning {
    var version: String
    var status: ProcessResult
    func run(executable: URL, arguments: [String], stdin: String, environment: [String: String],
             workingDirectory: URL, timeout: TimeInterval) async throws -> ProcessResult {
        if arguments == ["--version"] { return ProcessResult(stdout: version, stderr: "", exitCode: 0) }
        XCTAssertEqual(arguments, ["login", "status"])
        return status
    }
}

final class CodexHealthTests: XCTestCase {
    private let locator = BinaryLocator(home: URL(fileURLWithPath: "/Users/t"), pathEnvironment: "",
                                        isExecutable: { $0 == "/opt/homebrew/bin/codex" })

    func testReadyWithChatGPT() async {
        let runner = StatusRunner(version: "codex-cli 0.173.0\n",
                                  status: ProcessResult(stdout: "", stderr: "Logged in using ChatGPT\n", exitCode: 0))
        let health = await ProviderHealth.check(.chatgpt, locator: locator, runner: runner)
        XCTAssertEqual(health, .ready(path: "/opt/homebrew/bin/codex", version: "0.173.0"))
    }

    func testAPIKeyIsReadyButFlagged() async {
        let runner = StatusRunner(version: "codex-cli 0.173.0\n",
                                  status: ProcessResult(stdout: "", stderr: "API key configured - sk-proj-***ABCD\n", exitCode: 0))
        let health = await ProviderHealth.check(.chatgpt, locator: locator, runner: runner)
        XCTAssertEqual(health, .readyWithAPIKey(path: "/opt/homebrew/bin/codex", version: "0.173.0"))
        XCTAssertTrue(health.isReady, "an API key still works; it's a warning, not a block")
    }

    func testNotLoggedIn() async {
        let runner = StatusRunner(version: "codex-cli 0.173.0",
                                  status: ProcessResult(stdout: "", stderr: "Not logged in\n", exitCode: 1))
        let health = await ProviderHealth.check(.chatgpt, locator: locator, runner: runner)
        XCTAssertEqual(health, .notLoggedIn(path: "/opt/homebrew/bin/codex", version: "0.173.0"))
    }

    func testClaudeBinaryDoesNotCountForChatGPT() async {
        let onlyClaude = BinaryLocator(home: URL(fileURLWithPath: "/Users/t"), pathEnvironment: "/usr/local/bin",
                                       isExecutable: { $0.hasSuffix("/claude") })
        let health = await ProviderHealth.check(.chatgpt, locator: onlyClaude,
                                                runner: StatusRunner(version: "", status: ProcessResult(stdout: "", stderr: "", exitCode: 0)))
        XCTAssertEqual(health, .notFound)
    }
}

final class CodexLocatorTests: XCTestCase {
    func testSearchOrderAndPATH() {
        let loc = BinaryLocator(home: URL(fileURLWithPath: "/Users/t"), pathEnvironment: "/custom/bin")
        let c = loc.candidates(for: .chatgpt)
        XCTAssertEqual(Array(c.prefix(4)), ["/Users/t/.local/bin/codex", "/opt/homebrew/bin/codex",
                                            "/usr/local/bin/codex", "/Users/t/.npm-global/bin/codex"])
        XCTAssertEqual(c.last, "/custom/bin/codex")
        XCTAssertFalse(c.contains { $0.hasSuffix("/claude") })
    }

    func testFindsCodexUnderNvmNewestFirst() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("reword-nvm-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        for v in ["v18.20.0", "v22.11.0", "v9.0.0"] {
            try FileManager.default.createDirectory(at: home.appendingPathComponent(".nvm/versions/node/\(v)/bin"),
                                                    withIntermediateDirectories: true)
        }
        let root = home.path + "/.nvm/versions/node"
        let loc = BinaryLocator(home: home, pathEnvironment: "",
                                isExecutable: { [root] in $0 == "\(root)/v18.20.0/bin/codex" || $0 == "\(root)/v22.11.0/bin/codex" })
        let nvm = loc.candidates(for: .chatgpt).filter { $0.contains(".nvm") }
        XCTAssertEqual(nvm, ["\(root)/v22.11.0/bin/codex", "\(root)/v18.20.0/bin/codex", "\(root)/v9.0.0/bin/codex"])
        XCTAssertEqual(loc.locate(.chatgpt)?.path, "\(root)/v22.11.0/bin/codex")
    }
}

final class SettingsMigrationTests: XCTestCase {
    private func freshDefaults() -> (UserDefaults, String) {
        let suite = "reword-tests-\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }

    func testDefaultsAreClaude() {
        let (defaults, suite) = freshDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.provider, .claude)
        XCTAssertEqual(store.model, "sonnet")
        XCTAssertEqual(store.chatgptModel, "gpt-6.2-sol")
        XCTAssertEqual(store.codexPath, "")
        XCTAssertEqual(store.makeRewriter().provider, .claude)
    }

    func testExistingClaudeSettingsCarryOver() {
        // What an earlier version of Reword saved: no provider key.
        let (defaults, suite) = freshDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("opus", forKey: "model")
        defaults.set("/x/claude", forKey: "claudePath")

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.provider, .claude)
        XCTAssertEqual(store.activeModel, "opus")
        let rewriter = store.makeRewriter()
        XCTAssertEqual(rewriter.provider, .claude)
        XCTAssertEqual(rewriter.model, "opus")
        XCTAssertEqual(rewriter.pathOverride, "/x/claude")
    }

    func testEachProviderKeepsItsOwnModelAndPath() {
        let (defaults, suite) = freshDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SettingsStore(defaults: defaults)
        store.activeModel = "haiku"
        store.activePath = "/x/claude"
        store.provider = .chatgpt
        XCTAssertEqual(store.activeModel, "gpt-6.2-sol")
        XCTAssertEqual(store.activePath, "")
        store.activeModel = "gpt-6-luna"
        store.activePath = "~/bin/codex"

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.provider, .chatgpt)
        XCTAssertEqual(reloaded.makeRewriter().model, "gpt-6-luna")
        XCTAssertEqual(reloaded.makeRewriter().pathOverride, "~/bin/codex")
        XCTAssertEqual(defaults.string(forKey: "model"), "haiku", "Claude keeps its original key")
        XCTAssertEqual(defaults.string(forKey: "claudePath"), "/x/claude")
        reloaded.provider = .claude
        XCTAssertEqual(reloaded.makeRewriter().model, "haiku")
    }

    func testUnknownProviderFallsBackToClaude() {
        let (defaults, suite) = freshDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("gemini", forKey: "provider")
        XCTAssertEqual(SettingsStore(defaults: defaults).provider, .claude)
    }
}

/// Real Rewriter + real ProcessRunner with a shell script standing in for `codex`.
final class CodexEndToEndTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("reword-codex-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func fakeCodex(_ body: String) throws -> String {
        let url = dir.appendingPathComponent("codex")
        try ("#!/bin/sh\n" + body + "\n").write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return url.path
    }

    private func rewriter(_ path: String, timeout: TimeInterval = 10) -> Rewriter {
        Rewriter(provider: .chatgpt, voice: VoiceProfile(styleNote: "I say cheers"), pathOverride: path,
                 timeout: timeout, locator: BinaryLocator(home: dir, pathEnvironment: ""))
    }

    func testSuccessPassesPromptOnStdinAndRunsFromTemp() async throws {
        let argsFile = dir.appendingPathComponent("args.txt").path
        let stdinFile = dir.appendingPathComponent("stdin.txt").path
        let path = try fakeCodex("""
        for a in "$@"; do printf '%s\\n' "$a"; done > '\(argsFile)'
        cat > '\(stdinFile)'
        pwd >> '\(argsFile)'
        echo 'Reading prompt from stdin...' >&2
        echo '{"type":"thread.started","thread_id":"t"}'
        echo '{"type":"turn.started"}'
        printf '%s\\n' '{"type":"item.completed","item":{"id":"item_0","type":"agent_message","text":"{\\"polished\\":\\"P\\",\\"concise\\":\\"C\\",\\"detailed\\":\\"D\\"}"}}'
        echo '{"type":"turn.completed","usage":{}}'
        """)
        let r = try await rewriter(path).rewrite("hiya mate")
        XCTAssertEqual(r, Rewrites(polished: "P", concise: "C", detailed: "D"))

        let stdin = try String(contentsOfFile: stdinFile, encoding: .utf8)
        XCTAssertTrue(stdin.hasSuffix("<message>\nhiya mate\n</message>"))
        XCTAssertTrue(stdin.contains("I say cheers"))
        let args = try String(contentsOfFile: argsFile, encoding: .utf8)
        XCTAssertTrue(args.hasPrefix("exec\n"))
        XCTAssertTrue(args.contains("\n-\n"), "prompt from stdin")
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path
        XCTAssertTrue(args.contains(tmp.hasSuffix("/") ? String(tmp.dropLast()) : tmp), "not run from temp folder: \(args)")
    }

    func testUsageLimitThroughRealProcess() async throws {
        let path = try fakeCodex(#"cat >/dev/null; printf '%s\n' '{"type":"turn.failed","error":{"message":"You’ve hit your usage limit."}}'; exit 1"#)
        do {
            _ = try await rewriter(path).rewrite("hello")
            XCTFail("should fail")
        } catch {
            XCTAssertEqual(error as? RewriteError, .usageLimit(.chatgpt))
        }
    }

    func testTimeoutNamesChatGPT() async throws {
        let path = try fakeCodex("cat >/dev/null; sleep 20")
        do {
            _ = try await rewriter(path, timeout: 1).rewrite("hello")
            XCTFail("should time out")
        } catch {
            XCTAssertEqual(error as? RewriteError, .timedOut(.chatgpt, seconds: 1))
        }
    }

    func testMissingCodexIsNotFound() async {
        do {
            _ = try await rewriter(dir.appendingPathComponent("nope/codex").path).rewrite("hello")
            XCTFail("should fail")
        } catch {
            XCTAssertEqual(error as? RewriteError, .notFound(.chatgpt))
        }
    }
}
