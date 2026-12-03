import Foundation

/// Whether Claude Code or Codex is installed and logged in, for the AI settings tab and the menu status line.
public enum ProviderHealth: Equatable, Sendable {
    case notFound
    case notLoggedIn(path: String, version: String?)
    case ready(path: String, version: String?)
    case unknown(path: String, detail: String)

    public var isReady: Bool { if case .ready = self { true } else { false } }

    /// Runs `<command> --version`, then `claude auth status` or `codex login status`. Takes about a second.
    public static func check(_ provider: Provider,
                             override: String? = nil,
                             locator: BinaryLocator = BinaryLocator(),
                             runner: ProcessRunning = ProcessRunner()) async -> ProviderHealth {
        guard let binary = locator.locate(provider, override: override) else { return .notFound }
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = locator.childPath(for: binary)
        let cwd = FileManager.default.temporaryDirectory

        let versionOut = try? await runner.run(executable: binary, arguments: ["--version"], stdin: "",
                                               environment: env, workingDirectory: cwd, timeout: 10)
        let version = versionOut.flatMap { parseVersion($0.stdout) }

        do {
            let loggedIn: Bool?
            switch provider {
            case .claude:
                let auth = try await runner.run(executable: binary, arguments: ["auth", "status"], stdin: "",
                                                environment: env, workingDirectory: cwd, timeout: 10)
                loggedIn = parseLoggedIn(auth.stdout)
            case .chatgpt:
                let status = try await runner.run(executable: binary, arguments: ["login", "status"], stdin: "",
                                                  environment: env, workingDirectory: cwd, timeout: 10)
                loggedIn = CodexCLI.parseLoginStatus(stdout: status.stdout, stderr: status.stderr, exitCode: status.exitCode)
            }
            switch loggedIn {
            case true?: return .ready(path: binary.path, version: version)
            case false?: return .notLoggedIn(path: binary.path, version: version)
            case nil: return .unknown(path: binary.path, detail: "Couldn't read the login status.")
            }
        } catch {
            return .unknown(path: binary.path, detail: "\(provider.toolName) didn't answer.")
        }
    }

    /// "2.1.329 (Claude Code)" → "2.1.329"; "codex-cli 0.173.0" → "0.173.0". The first word that starts with a digit.
    static func parseVersion(_ output: String) -> String? {
        let firstLine = output.split(separator: "\n").first ?? ""
        return firstLine.split(separator: " ").map(String.init).first { $0.first?.isNumber == true }
    }

    /// Reads `"loggedIn": true/false` from `claude auth status` JSON.
    static func parseLoggedIn(_ output: String) -> Bool? {
        guard let json = ResponseParser.extractJSONObject(from: output),
              let obj = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        else { return nil }
        return obj["loggedIn"] as? Bool
    }
}
