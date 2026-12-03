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

final class ProviderHealthTests: XCTestCase {
    private let locator = BinaryLocator(home: URL(fileURLWithPath: "/Users/t"), pathEnvironment: "",
                                        isExecutable: { $0 == "/Users/t/.local/bin/claude" })

    func testParsesVersionAndLogin() {
        XCTAssertEqual(ProviderHealth.parseVersion("2.1.329 (Claude Code)\n"), "2.1.329")
        XCTAssertNil(ProviderHealth.parseVersion("error: boom"))
        XCTAssertEqual(ProviderHealth.parseLoggedIn(#"{"loggedIn": true, "authMethod": "claude.ai"}"#), true)
        XCTAssertEqual(ProviderHealth.parseLoggedIn(#"{"loggedIn": false}"#), false)
        XCTAssertNil(ProviderHealth.parseLoggedIn("Not JSON"))
    }

    func testReady() async {
        let health = await ProviderHealth.check(.claude, locator: locator, runner: ScriptedRunner(version: "2.1.4 (Claude Code)", auth: #"{"loggedIn":true}"#))
        XCTAssertEqual(health, .ready(path: "/Users/t/.local/bin/claude", version: "2.1.4"))
    }

    func testNotLoggedIn() async {
        let health = await ProviderHealth.check(.claude, locator: locator, runner: ScriptedRunner(version: "2.1.4", auth: #"{"loggedIn":false}"#))
        XCTAssertEqual(health, .notLoggedIn(path: "/Users/t/.local/bin/claude", version: "2.1.4"))
    }

    func testNotFound() async {
        let health = await ProviderHealth.check(.claude, override: "/nope", locator: locator, runner: ScriptedRunner(version: "", auth: ""))
        XCTAssertEqual(health, .notFound)
    }
}
