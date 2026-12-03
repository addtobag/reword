import Foundation

/// Whether Claude Code is installed and logged in, for the Claude settings tab and the menu status line.
public enum ClaudeHealth: Equatable, Sendable {
    case notFound
    case notLoggedIn(path: String, version: String?)
    case ready(path: String, version: String?)
    case unknown(path: String, detail: String)

    public var isReady: Bool { if case .ready = self { true } else { false } }

    /// Runs `claude --version` and `claude auth status`. Takes about a second.
    public static func check(override: String? = nil,
                             locator: ClaudeLocator = ClaudeLocator(),
                             runner: ProcessRunning = ProcessRunner()) async -> ClaudeHealth {
        guard let binary = locator.locate(override: override) else { return .notFound }
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = locator.childPath(for: binary)
        let cwd = FileManager.default.temporaryDirectory

        let versionOut = try? await runner.run(executable: binary, arguments: ["--version"], stdin: "",
                                               environment: env, workingDirectory: cwd, timeout: 10)
        let version = versionOut.flatMap { parseVersion($0.stdout) }

        do {
            let auth = try await runner.run(executable: binary, arguments: ["auth", "status"], stdin: "",
                                            environment: env, workingDirectory: cwd, timeout: 10)
            switch parseLoggedIn(auth.stdout) {
            case true?: return .ready(path: binary.path, version: version)
            case false?: return .notLoggedIn(path: binary.path, version: version)
            case nil: return .unknown(path: binary.path, detail: "Couldn't read the login status.")
            }
        } catch {
            return .unknown(path: binary.path, detail: "Claude Code didn't answer.")
        }
    }

    /// "2.1.329 (Claude Code)" → "2.1.329"
    static func parseVersion(_ output: String) -> String? {
        output.split(whereSeparator: { $0 == " " || $0 == "\n" }).first.map(String.init)
            .flatMap { $0.first?.isNumber == true ? $0 : nil }
    }

    /// Reads `"loggedIn": true/false` from `claude auth status` JSON.
    static func parseLoggedIn(_ output: String) -> Bool? {
        guard let json = ResponseParser.extractJSONObject(from: output),
              let obj = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        else { return nil }
        return obj["loggedIn"] as? Bool
    }
}
