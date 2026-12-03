import XCTest
@testable import RewordCore

private struct ScriptedRunner: ProcessRunning {
    var version: String
    var auth: String
    func run(executable: URL, arguments: [String], stdin: String, environment: [String: String],
             workingDirectory: URL, timeout: TimeInterval) async throws -> ProcessResult {
        ProcessResult(stdout: arguments == ["--version"] ? version : auth, stderr: "", exitCode: 0)
    }
}

final class ClaudeHealthTests: XCTestCase {
    private let locator = ClaudeLocator(home: URL(fileURLWithPath: "/Users/t"), pathEnvironment: "",
                                        isExecutable: { $0 == "/Users/t/.local/bin/claude" })

    func testParsesVersionAndLogin() {
        XCTAssertEqual(ClaudeHealth.parseVersion("2.1.329 (Claude Code)\n"), "2.1.329")
        XCTAssertNil(ClaudeHealth.parseVersion("error: boom"))
        XCTAssertEqual(ClaudeHealth.parseLoggedIn(#"{"loggedIn": true, "authMethod": "claude.ai"}"#), true)
        XCTAssertEqual(ClaudeHealth.parseLoggedIn(#"{"loggedIn": false}"#), false)
        XCTAssertNil(ClaudeHealth.parseLoggedIn("Not JSON"))
    }

    func testReady() async {
        let health = await ClaudeHealth.check(locator: locator, runner: ScriptedRunner(version: "2.1.4 (Claude Code)", auth: #"{"loggedIn":true}"#))
        XCTAssertEqual(health, .ready(path: "/Users/t/.local/bin/claude", version: "2.1.4"))
    }

    func testNotLoggedIn() async {
        let health = await ClaudeHealth.check(locator: locator, runner: ScriptedRunner(version: "2.1.4", auth: #"{"loggedIn":false}"#))
        XCTAssertEqual(health, .notLoggedIn(path: "/Users/t/.local/bin/claude", version: "2.1.4"))
    }

    func testNotFound() async {
        let health = await ClaudeHealth.check(override: "/nope", locator: locator, runner: ScriptedRunner(version: "", auth: ""))
        XCTAssertEqual(health, .notFound)
    }
}
