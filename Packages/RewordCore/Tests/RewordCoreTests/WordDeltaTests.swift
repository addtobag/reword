import XCTest
@testable import RewordCore

final class WordDeltaTests: XCTestCase {
    func testCountsWordsAcrossSpacesAndNewlines() {
        XCTAssertEqual(WordDelta.wordCount("Hey both,\n\nCheers  all"), 4)
        XCTAssertEqual(WordDelta.wordCount("   "), 0)
    }

    func testSameLength() {
        XCTAssertEqual(WordDelta.label(original: "hey both cheers", rewrite: "Hey both, cheers."), "Same length")
    }

    func testFewerAndMore() {
        XCTAssertEqual(WordDelta.label(original: "one two three four", rewrite: "one two"), "2 fewer words")
        XCTAssertEqual(WordDelta.label(original: "one two", rewrite: "one"), "1 fewer word")
        XCTAssertEqual(WordDelta.label(original: "one", rewrite: "one two"), "1 more word")
        XCTAssertEqual(WordDelta.label(original: "one", rewrite: "one two three"), "2 more words")
    }
}
