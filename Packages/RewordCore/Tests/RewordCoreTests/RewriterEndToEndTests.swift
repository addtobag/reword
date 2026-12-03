import XCTest
@testable import RewordCore

/// Real Rewriter + real ProcessRunner + real BinaryLocator, with small shell scripts standing in for `claude`.
/// Covers the error paths the popup shows: wrong path, timeout, bad JSON, not logged in.
final class RewriterEndToEndTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("reword-e2e-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    /// Writes an executable script named `claude` in its own folder and returns its path.
    private func fakeClaude(_ body: String, executable: Bool = true) throws -> String {
        let folder = dir.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("claude")
        try ("#!/bin/sh\n" + body + "\n").write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: executable ? 0o755 : 0o644], ofItemAtPath: url.path)
        return url.path
    }

    private func rewriter(path: String, timeout: TimeInterval = 10) -> Rewriter {
        // Empty PATH so the locator can't fall back to the real `claude` on this Mac.
        Rewriter(pathOverride: path, timeout: timeout,
                 locator: BinaryLocator(home: dir, pathEnvironment: ""))
    }

    private func error(_ body: () async throws -> Rewrites) async -> RewriteError? {
        do {
            _ = try await body()
            return nil
        } catch {
            return error as? RewriteError
        }
    }

    // MARK: - Happy path through a real process

    func testSuccessThroughRealProcessPassesStdinAndLockedDownFlags() async throws {
        let argsFile = dir.appendingPathComponent("args.txt").path
        let stdinFile = dir.appendingPathComponent("stdin.txt").path
        let path = try fakeClaude("""
        for a in "$@"; do printf '%s\\n' "$a"; done > '\(argsFile)'
        cat > '\(stdinFile)'
        pwd >> '\(argsFile)'
        printf '%s' '{"type":"result","is_error":false,"result":"{\\"polished\\":\\"P\\",\\"concise\\":\\"C\\",\\"detailed\\":\\"D\\"}"}'
        """)
        let r = try await rewriter(path: path).rewrite("hiya mate")
        XCTAssertEqual(r, Rewrites(polished: "P", concise: "C", detailed: "D"))
        XCTAssertEqual(try String(contentsOfFile: stdinFile, encoding: .utf8), "<message>\nhiya mate\n</message>")
        let args = try String(contentsOfFile: argsFile, encoding: .utf8)
        for flag in ["-p", "--strict-mcp-config", "--disable-slash-commands", "--no-session-persistence", "--tools"] {
            XCTAssertTrue(args.contains(flag + "\n"), "missing \(flag)")
        }
        // Runs from the temp folder, not a project folder.
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path
        XCTAssertTrue(args.contains(tmp.hasSuffix("/") ? String(tmp.dropLast()) : tmp), "not run from temp folder: \(args)")
    }

    // MARK: - Wrong path

    func testWrongPathIsNotFound() async {
        let e = await error { try await rewriter(path: dir.appendingPathComponent("nope/claude").path).rewrite("hello") }
        XCTAssertEqual(e, .notFound(.claude))
    }

    func testNonExecutableFileIsNotFound() async throws {
        let path = try fakeClaude("echo hi", executable: false)
        let e = await error { try await rewriter(path: path).rewrite("hello") }
        XCTAssertEqual(e, .notFound(.claude))
    }

    func testFolderInsteadOfFileIsNotFound() async {
        let e = await error { try await rewriter(path: dir.path).rewrite("hello") }
        XCTAssertEqual(e, .notFound(.claude))
    }

    // MARK: - Timeout

    func testHangingClaudeTimesOutOnTime() async throws {
        let path = try fakeClaude("cat >/dev/null; sleep 20")
        let start = Date()
        let e = await error { try await rewriter(path: path, timeout: 1).rewrite("hello") }
        XCTAssertEqual(e, .timedOut(.claude, seconds: 1))
        XCTAssertLessThan(Date().timeIntervalSince(start), 4)
    }

    /// After a timeout the stuck `claude` should not be left running in the background.
    func testTimedOutClaudeIsNotLeftRunning() async throws {
        let pidFile = dir.appendingPathComponent("pid").path
        let path = try fakeClaude("echo $$ > '\(pidFile)'; cat >/dev/null; sleep 20")
        _ = await error { try await rewriter(path: path, timeout: 1).rewrite("hello") }
        try await Task.sleep(for: .milliseconds(500))
        let pid = try XCTUnwrap(Int32(String(contentsOfFile: pidFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)))
        XCTAssertNotEqual(kill(pid, 0), 0, "fake claude (pid \(pid)) still running after timeout")
    }

    // MARK: - Bad output

    func testGarbageOutputIsBadResponse() async throws {
        let path = try fakeClaude("cat >/dev/null; echo 'this is not json at all'")
        let e = await error { try await rewriter(path: path).rewrite("hello") }
        guard case .badResponse = e else { return XCTFail("expected badResponse, got \(String(describing: e))") }
    }

    func testEnvelopeWithProseResultIsBadResponse() async throws {
        let path = try fakeClaude(#"cat >/dev/null; printf '%s' '{"type":"result","is_error":false,"result":"Sure! Here are three versions: ..."}'"#)
        let e = await error { try await rewriter(path: path).rewrite("hello") }
        guard case .badResponse = e else { return XCTFail("expected badResponse, got \(String(describing: e))") }
    }

    func testTruncatedJSONIsBadResponse() async throws {
        let path = try fakeClaude(#"cat >/dev/null; printf '%s' '{"type":"result","is_error":false,"result":"{\"polished\":\"P\",\"conc'"#)
        let e = await error { try await rewriter(path: path).rewrite("hello") }
        guard case .badResponse = e else { return XCTFail("expected badResponse, got \(String(describing: e))") }
    }

    func testEmptyOutputWithZeroExitIsAnError() async throws {
        let path = try fakeClaude("cat >/dev/null; exit 0")
        let e = await error { try await rewriter(path: path).rewrite("hello") }
        XCTAssertNotNil(e)
    }

    // MARK: - Not logged in / crashes

    func testNotLoggedInFromRealProcess() async throws {
        let path = try fakeClaude(#"cat >/dev/null; printf '%s' '{"type":"result","is_error":true,"result":"Invalid API key · Please run /login"}'; exit 1"#)
        let e = await error { try await rewriter(path: path).rewrite("hello") }
        XCTAssertEqual(e, .notLoggedIn(.claude))
    }

    func testCrashIsClaudeFailedWithStderr() async throws {
        let path = try fakeClaude("cat >/dev/null; echo 'node: something exploded' >&2; exit 3")
        let e = await error { try await rewriter(path: path).rewrite("hello") }
        guard case .failed(.claude, let msg) = e else { return XCTFail("expected failed, got \(String(describing: e))") }
        XCTAssertTrue(msg.contains("exploded"), msg)
    }
}
