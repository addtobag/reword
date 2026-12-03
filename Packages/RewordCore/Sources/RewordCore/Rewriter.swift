import Foundation

/// Rewrites text in the owner's voice by running `claude -p` once for all three versions.
public struct Rewriter: Sendable {
    public static let defaultModel = "sonnet"
    public static let defaultTimeout: TimeInterval = 25

    public var model: String
    public var voice: VoiceProfile
    public var claudePathOverride: String?
    public var timeout: TimeInterval
    public var locator: ClaudeLocator
    public var runner: ProcessRunning

    public init(model: String = Rewriter.defaultModel,
                voice: VoiceProfile = VoiceProfile(),
                claudePathOverride: String? = nil,
                timeout: TimeInterval = Rewriter.defaultTimeout,
                locator: ClaudeLocator = ClaudeLocator(),
                runner: ProcessRunning = ProcessRunner()) {
        self.model = model
        self.voice = voice
        self.claudePathOverride = claudePathOverride
        self.timeout = timeout
        self.locator = locator
        self.runner = runner
    }

    /// Arguments for `claude`. The message itself goes in on stdin.
    /// No tools, no MCP servers, no skills: this keeps each call small and quick (about 2s plus the reply).
    public func arguments() -> [String] {
        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        return [
            "-p",
            "--output-format", "json",
            "--model", trimmedModel.isEmpty ? Rewriter.defaultModel : trimmedModel,
            "--system-prompt", PromptBuilder.systemPrompt(voice: voice),
            "--tools", "",
            "--strict-mcp-config",
            "--disable-slash-commands",
            "--no-session-persistence",
            // Load no user/project/local settings: no hooks see the owner's text, and no CLAUDE.md
            // changes the voice. Login still works (it isn't a setting).
            "--setting-sources=",
        ]
    }

    public func rewrite(_ text: String) async throws -> Rewrites {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RewriteError.emptyInput
        }
        guard let binary = locator.locate(override: claudePathOverride) else {
            throw RewriteError.claudeNotFound
        }

        var env = ProcessInfo.processInfo.environment
        env["PATH"] = locator.childPath(for: binary)
        env["HOME"] = env["HOME"] ?? locator.home.path

        let result: ProcessResult
        do {
            result = try await runner.run(
                executable: binary,
                arguments: arguments(),
                stdin: PromptBuilder.userMessage(text: text),
                environment: env,
                // Run outside any project so no CLAUDE.md is picked up.
                workingDirectory: FileManager.default.temporaryDirectory,
                timeout: timeout)
        } catch is ProcessTimedOut {
            throw RewriteError.timedOut(seconds: Int(timeout))
        } catch let error as RewriteError {
            throw error
        } catch let error as ProcessLaunchFailed where error.code == ENOENT || error.code == EACCES {
            throw RewriteError.claudeNotFound
        } catch {
            throw RewriteError.claudeFailed(error.localizedDescription)
        }

        return try ResponseParser.parse(stdout: result.stdout, stderr: result.stderr, exitCode: result.exitCode)
    }
}
