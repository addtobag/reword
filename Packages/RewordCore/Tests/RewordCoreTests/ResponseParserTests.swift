import XCTest
@testable import RewordCore

final class ResponseParserTests: XCTestCase {
    private func envelope(result: String, isError: Bool = false, status: Int? = nil) -> String {
        let obj: [String: Any] = [
            "type": "result", "subtype": "success", "is_error": isError, "result": result,
            "api_error_status": status as Any? ?? NSNull(),
        ]
        let data = try! JSONSerialization.data(withJSONObject: obj)
        return String(decoding: data, as: UTF8.self)
    }

    private let goodVersions = #"{"polished": "Hi Sam, can you send me the file?", "concise": "Can you send the file?", "detailed": "Hi Sam, can you send me the file when you get a sec?"}"#

    func testParsesCleanEnvelope() throws {
        let rewrites = try ResponseParser.parse(stdout: envelope(result: goodVersions))
        XCTAssertEqual(rewrites.polished, "Hi Sam, can you send me the file?")
        XCTAssertEqual(rewrites.concise, "Can you send the file?")
        XCTAssertEqual(rewrites.detailed, "Hi Sam, can you send me the file when you get a sec?")
        XCTAssertEqual(rewrites.all.map(\.style), [.polished, .concise, .detailed])
    }

    func testToleratesCodeFencesAndChatter() throws {
        let wrapped = "Here you go:\n```json\n\(goodVersions)\n```\nHope that helps"
        XCTAssertEqual(try ResponseParser.parse(stdout: envelope(result: wrapped)).concise, "Can you send the file?")
    }

    func testKeepsNewlinesAndBracesInsideStrings() throws {
        let text = #"{"polished": "Hi {team},\n\nCheers", "concise": "a } b", "detailed": "c \"quoted\" d"}"#
        let r = try ResponseParser.parseVersions(text)
        XCTAssertEqual(r.polished, "Hi {team},\n\nCheers")
        XCTAssertEqual(r.concise, "a } b")
        XCTAssertEqual(r.detailed, "c \"quoted\" d")
    }

    func testIgnoresWarningLinesBeforeEnvelope() throws {
        let stdout = "Warning: something\n" + envelope(result: goodVersions) + "\n"
        XCTAssertEqual(try ResponseParser.parse(stdout: stdout).polished, "Hi Sam, can you send me the file?")
    }

    func testNonJSONModelTextIsBadResponse() {
        XCTAssertThrowsError(try ResponseParser.parse(stdout: envelope(result: "Sorry, I can't help with that."))) {
            guard case RewriteError.badResponse = $0 else { return XCTFail("got \($0)") }
        }
    }

    func testMissingVersionIsBadResponse() {
        let partial = #"{"polished": "x", "concise": "  "}"#
        XCTAssertThrowsError(try ResponseParser.parse(stdout: envelope(result: partial))) {
            guard case RewriteError.badResponse = $0 else { return XCTFail("got \($0)") }
        }
    }

    func testGarbageStdoutIsBadResponse() {
        XCTAssertThrowsError(try ResponseParser.parse(stdout: "not json at all")) {
            guard case RewriteError.badResponse = $0 else { return XCTFail("got \($0)") }
        }
    }

    func testEmptyResultIsBadResponse() {
        XCTAssertThrowsError(try ResponseParser.parse(stdout: envelope(result: ""))) {
            guard case RewriteError.badResponse = $0 else { return XCTFail("got \($0)") }
        }
    }

    func testNotLoggedInFromResultText() {
        let out = envelope(result: "Not logged in · Please run /login", isError: true)
        XCTAssertThrowsError(try ResponseParser.parse(stdout: out, exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .notLoggedIn(.claude))
        }
    }

    func testNotLoggedInFrom401() {
        let out = envelope(result: "Something went wrong", isError: true, status: 401)
        XCTAssertThrowsError(try ResponseParser.parse(stdout: out, exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .notLoggedIn(.claude))
        }
    }

    func testNotLoggedInFromStderrOnly() {
        XCTAssertThrowsError(try ResponseParser.parse(stdout: "", stderr: "Invalid API key · Please run /login", exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .notLoggedIn(.claude))
        }
    }

    func testReplyMentioningLoginIsNotALoginError() throws {
        // The owner's own message may talk about logins; a successful reply must never be read as an auth error.
        let versions = #"{"polished": "I'm not logged in to Teams, and it says invalid API key. Please run /login?", "concise": "Not logged in to Teams.", "detailed": "I'm not logged in to Teams. It says invalid API key."}"#
        let r = try ResponseParser.parse(stdout: envelope(result: versions), stderr: "", exitCode: 0)
        XCTAssertEqual(r.concise, "Not logged in to Teams.")
    }

    func testOtherCLIErrorIsReported() {
        let out = envelope(result: "There's an issue with the selected model (sonnet-bogus).", isError: true, status: 404)
        XCTAssertThrowsError(try ResponseParser.parse(stdout: out, exitCode: 1)) {
            XCTAssertEqual($0 as? RewriteError, .failed(.claude, "There's an issue with the selected model (sonnet-bogus)."))
        }
    }

    func testCrashWithNoEnvelopeUsesStderr() {
        XCTAssertThrowsError(try ResponseParser.parse(stdout: "", stderr: "\nboom: segfault\n", exitCode: 2)) {
            XCTAssertEqual($0 as? RewriteError, .failed(.claude, "boom: segfault"))
        }
    }
}
