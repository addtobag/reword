import XCTest
@testable import RewordCore

private struct FakeRunner: ProcessRunning {
    var result: Result<ProcessResult, Error>
    var onRun: (@Sendable (URL, [String], String, URL) -> Void)?

    func run(executable: URL, arguments: [String], stdin: String, environment: [String: String],
             workingDirectory: URL, timeout: TimeInterval) async throws -> ProcessResult {
        onRun?(executable, arguments, stdin, workingDirectory)
        return try result.get()
    }
}

final class RewriterTests: XCTestCase {
    private let home = URL(fileURLWithPath: "/Users/test")

    private func locator(existing: Set<String>) -> BinaryLocator {
        BinaryLocator(home: home, pathEnvironment: "/usr/bin", isExecutable: { existing.contains($0) })
    }

    private let okStdout = #"{"type":"result","is_error":false,"result":"{\"polished\":\"P\",\"concise\":\"C\",\"detailed\":\"D\"}"}"#

    func testRewritesUsingFoundBinaryAndStdin() async throws {
        let seen = Captured()
        let runner = FakeRunner(result: .success(ProcessResult(stdout: okStdout, stderr: "", exitCode: 0))) { exe, _, stdin, _ in
            seen.set(exe.path, stdin)
        }
        let rewriter = Rewriter(locator: locator(existing: ["/opt/homebrew/bin/claude"]), runner: runner)
        let r = try await rewriter.rewrite("hiya")
        XCTAssertEqual(r, Rewrites(polished: "P", concise: "C", detailed: "D"))
        XCTAssertEqual(seen.exe, "/opt/homebrew/bin/claude")
        XCTAssertEqual(seen.stdin, "<message>\nhiya\n</message>")
    }

    func testRewriteSendsInstructionOnStdin() async throws {
        let seen = Captured()
        let runner = FakeRunner(result: .success(ProcessResult(stdout: okStdout, stderr: "", exitCode: 0))) { exe, _, stdin, _ in
            seen.set(exe.path, stdin)
        }
        let rewriter = Rewriter(locator: locator(existing: ["/opt/homebrew/bin/claude"]), runner: runner)
        _ = try await rewriter.rewrite("hiya", instruction: " make it warmer ")
        XCTAssertEqual(seen.stdin, "<instruction>\nmake it warmer\n</instruction>\n\n<message>\nhiya\n</message>")
    }

    func testEmptyInput() async {
        let rewriter = Rewriter(locator: locator(existing: []), runner: FakeRunner(result: .failure(ProcessTimedOut())))
        await assertThrows(.emptyInput) { try await rewriter.rewrite("  \n ") }
    }

    func testBinaryNotFound() async {
        let rewriter = Rewriter(locator: locator(existing: []), runner: FakeRunner(result: .failure(ProcessTimedOut())))
        await assertThrows(.notFound(.claude)) { try await rewriter.rewrite("hello") }
    }

    func testOverridePathThatDoesNotExistIsNotFound() async {
        let rewriter = Rewriter(pathOverride: "/nope/claude",
                                locator: locator(existing: ["/opt/homebrew/bin/claude"]),
                                runner: FakeRunner(result: .failure(ProcessTimedOut())))
        await assertThrows(.notFound(.claude)) { try await rewriter.rewrite("hello") }
    }

    func testTimeoutMapsToTimedOut() async {
        let rewriter = Rewriter(locator: locator(existing: ["/usr/local/bin/claude"]),
                                runner: FakeRunner(result: .failure(ProcessTimedOut())))
        await assertThrows(.timedOut(.claude, seconds: 25)) { try await rewriter.rewrite("hello") }
    }

    func testRealTimeoutKillsSlowProcess() async throws {
        // Uses the real ProcessRunner with /bin/sleep standing in for a stuck `claude`.
        let start = Date()
        do {
            _ = try await ProcessRunner().run(executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["5"], stdin: "",
                                              environment: [:], workingDirectory: URL(fileURLWithPath: "/tmp"), timeout: 0.5)
            XCTFail("should time out")
        } catch is ProcessTimedOut {
            XCTAssertLessThan(Date().timeIntervalSince(start), 3)
        }
    }

    func testTimeoutKillsTheWholeProcessGroup() async throws {
        // A child that ignores SIGTERM and has a grandchild; both must be gone after the force-kill.
        let pidFile = FileManager.default.temporaryDirectory.appendingPathComponent("reword-pg-\(UUID().uuidString)").path
        let script = "trap '' TERM; sleep 30 & echo $! > '\(pidFile)'; wait"
        var runner = ProcessRunner()
        runner.killGrace = 0.5
        do {
            _ = try await runner.run(executable: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", script], stdin: "",
                                     environment: [:], workingDirectory: URL(fileURLWithPath: "/tmp"), timeout: 0.5)
            XCTFail("should time out")
        } catch is ProcessTimedOut {}
        try await Task.sleep(for: .milliseconds(1500))
        let grandchild = try XCTUnwrap(Int32(String(contentsOfFile: pidFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)))
        XCTAssertNotEqual(kill(grandchild, 0), 0, "grandchild \(grandchild) still running")
    }

    func testLeftoverChildDoesNotHoldOutputOpenAfterExit() async throws {
        // claude exits but leaves a background child holding stdout: the result must come back promptly
        // and the leftover must be killed.
        let pidFile = FileManager.default.temporaryDirectory.appendingPathComponent("reword-left-\(UUID().uuidString)").path
        let script = "sleep 30 & echo $! > '\(pidFile)'; echo done"
        let start = Date()
        let result = try await ProcessRunner().run(executable: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", script], stdin: "",
                                                   environment: [:], workingDirectory: URL(fileURLWithPath: "/tmp"), timeout: 10)
        XCTAssertLessThan(Date().timeIntervalSince(start), 3)
        XCTAssertEqual(result.stdout, "done\n")
        let leftover = try XCTUnwrap(Int32(String(contentsOfFile: pidFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)))
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertNotEqual(kill(leftover, 0), 0, "leftover child \(leftover) still running")
    }

    func testChildThatNeverReadsStdinStillTimesOutAndDoesNotCrash() async throws {
        // 1 MB of stdin to a child that exits without reading: the write gets EPIPE, not a crash.
        let big = String(repeating: "x", count: 1_000_000)
        let quick = try await ProcessRunner().run(executable: URL(fileURLWithPath: "/usr/bin/true"), arguments: [], stdin: big,
                                                  environment: [:], workingDirectory: URL(fileURLWithPath: "/tmp"), timeout: 5)
        XCTAssertEqual(quick.exitCode, 0)
        // And one that never reads and never exits still hits the timeout.
        let start = Date()
        do {
            _ = try await ProcessRunner().run(executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["10"], stdin: big,
                                              environment: [:], workingDirectory: URL(fileURLWithPath: "/tmp"), timeout: 0.5)
            XCTFail("should time out")
        } catch is ProcessTimedOut {
            XCTAssertLessThan(Date().timeIntervalSince(start), 3)
        }
    }

    func testRealRunnerPassesStdin() async throws {
        let result = try await ProcessRunner().run(executable: URL(fileURLWithPath: "/bin/cat"), arguments: [], stdin: "hello there",
                                                   environment: [:], workingDirectory: URL(fileURLWithPath: "/tmp"), timeout: 5)
        XCTAssertEqual(result.stdout, "hello there")
        XCTAssertEqual(result.exitCode, 0)
    }

    private func assertThrows(_ expected: RewriteError, _ body: () async throws -> Rewrites,
                              file: StaticString = #filePath, line: UInt = #line) async {
        do {
            _ = try await body()
            XCTFail("expected \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? RewriteError, expected, file: file, line: line)
        }
    }
}

private final class Captured: @unchecked Sendable {
    var exe: String?
    var stdin: String?
    func set(_ e: String, _ s: String) { exe = e; stdin = s }
}

final class BinaryLocatorTests: XCTestCase {
    func testPrefersLocalBinThenHomebrew() {
        let loc = BinaryLocator(home: URL(fileURLWithPath: "/Users/t"), pathEnvironment: "",
                                isExecutable: { ["/Users/t/.local/bin/claude", "/opt/homebrew/bin/claude"].contains($0) })
        XCTAssertEqual(loc.locate(.claude)?.path, "/Users/t/.local/bin/claude")
    }

    func testFallsBackToPATH() {
        let loc = BinaryLocator(home: URL(fileURLWithPath: "/Users/t"), pathEnvironment: "/custom/bin:/usr/bin",
                                isExecutable: { $0 == "/custom/bin/claude" })
        XCTAssertEqual(loc.locate(.claude)?.path, "/custom/bin/claude")
    }

    func testOverrideExpandsTilde() {
        let loc = BinaryLocator(home: URL(fileURLWithPath: "/Users/t"), pathEnvironment: "",
                                isExecutable: { $0 == "/Users/t/tools/claude" })
        XCTAssertEqual(loc.locate(.claude, override: "~/tools/claude")?.path, "/Users/t/tools/claude")
    }

    func testChildPathStartsWithBinaryFolder() {
        let loc = BinaryLocator(home: URL(fileURLWithPath: "/Users/t"), pathEnvironment: "/usr/bin")
        let path = loc.childPath(for: URL(fileURLWithPath: "/x/y/claude"))
        XCTAssertTrue(path.hasPrefix("/x/y:"))
        XCTAssertEqual(path.components(separatedBy: ":").filter { $0 == "/usr/bin" }.count, 1)
    }
}

final class SettingsStoreTests: XCTestCase {
    func testPersistsAndReloads() {
        let suite = "reword-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.model, "sonnet")
        XCTAssertEqual(store.samples, ["", "", ""])

        store.styleNote = "UK English, casual"
        store.samples = ["one", "two", "three", "four"]
        store.model = "opus"
        store.claudePath = "/x/claude"

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.styleNote, "UK English, casual")
        XCTAssertEqual(reloaded.samples, ["one", "two", "three"])
        XCTAssertEqual(reloaded.model, "opus")
        XCTAssertEqual(reloaded.makeRewriter().pathOverride, "/x/claude")
    }
}
