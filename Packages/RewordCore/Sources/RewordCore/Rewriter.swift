import Foundation

/// Rewrites text in the owner's voice by running `claude -p` (or `codex exec` for ChatGPT) once for all three versions.
public struct Rewriter: Sendable {
    public static let defaultTimeout: TimeInterval = 25

    public var provider: Provider
    public var model: String
    public var voice: VoiceProfile
    /// Path to `claude` / `codex` from Settings; nil means find it automatically.
    public var pathOverride: String?
    public var timeout: TimeInterval
    public var locator: BinaryLocator
    public var runner: ProcessRunning

    public init(provider: Provider = .claude,
                model: String? = nil,
                voice: VoiceProfile = VoiceProfile(),
                pathOverride: String? = nil,
                timeout: TimeInterval = Rewriter.defaultTimeout,
                locator: BinaryLocator = BinaryLocator(),
                runner: ProcessRunning = ProcessRunner()) {
        self.provider = provider
        self.model = model ?? provider.defaultModel
        self.voice = voice
        self.pathOverride = pathOverride
        self.timeout = timeout
        self.locator = locator
        self.runner = runner
    }

    private var resolvedModel: String {
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? provider.defaultModel : trimmed
    }

    /// Arguments for the command. The message (and any instruction) goes in on stdin, so the owner's
    /// text never shows in the process list.
    public func arguments(instruction: String? = nil) -> [String] {
        switch provider {
        case .claude:
            // No tools, no MCP servers, no skills: this keeps each call small and quick (about 2s plus the reply).
            [
                "-p",
                "--output-format", "json",
                "--model", resolvedModel,
                "--system-prompt", PromptBuilder.systemPrompt(voice: voice, instruction: instruction),
                "--tools", "",
                "--strict-mcp-config",
                "--disable-slash-commands",
                "--no-session-persistence",
                // Load no user/project/local settings: no hooks see the owner's text, and no CLAUDE.md
                // changes the voice. Login still works (it isn't a setting).
                "--setting-sources=",
            ]
        case .chatgpt:
            CodexCLI.arguments(model: resolvedModel)
        }
    }

    /// What goes in on stdin. `codex exec` has no system prompt flag, so for ChatGPT the instructions
    /// and the message go in together.
    public func input(for text: String, instruction: String? = nil) -> String {
        switch provider {
        case .claude:
            PromptBuilder.userMessage(text: text, instruction: instruction)
        case .chatgpt:
            PromptBuilder.systemPrompt(voice: voice, instruction: instruction) + "\n\n"
                + PromptBuilder.userMessage(text: text, instruction: instruction)
        }
    }

    /// `instruction`: the owner's own steer for this run ("make it warmer"); nil or blank for a plain rewrite.
    public func rewrite(_ text: String, instruction: String? = nil) async throws -> Rewrites {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RewriteError.emptyInput
        }
        guard let binary = locator.locate(provider, override: pathOverride) else {
            throw RewriteError.notFound(provider)
        }

        var env = ProcessInfo.processInfo.environment
        env["PATH"] = locator.childPath(for: binary)
        env["HOME"] = env["HOME"] ?? locator.home.path

        let result: ProcessResult
        do {
            result = try await runner.run(
                executable: binary,
                arguments: arguments(instruction: instruction),
                stdin: input(for: text, instruction: instruction),
                environment: env,
                // Run outside any project so no CLAUDE.md / AGENTS.md is picked up.
                workingDirectory: FileManager.default.temporaryDirectory,
                timeout: timeout)
        } catch is ProcessTimedOut {
            throw RewriteError.timedOut(provider, seconds: Int(timeout))
        } catch let error as RewriteError {
            throw error
        } catch let error as ProcessLaunchFailed where error.code == ENOENT || error.code == EACCES {
            throw RewriteError.notFound(provider)
        } catch {
            throw RewriteError.failed(provider, error.localizedDescription)
        }

        switch provider {
        case .claude:
            return try ResponseParser.parse(stdout: result.stdout, stderr: result.stderr, exitCode: result.exitCode)
        case .chatgpt:
            return try CodexCLI.parse(stdout: result.stdout, stderr: result.stderr, exitCode: result.exitCode)
        }
    }
}
