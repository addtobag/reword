import XCTest
@testable import RewordCore

final class ShortcutMigrationTests: XCTestCase {
    private let key = ShortcutMigration.shortcutKey
    private let oldDefault = #"{"carbonKeyCode":15,"carbonModifiers":2304}"#
    private let newDefault = #"{"carbonKeyCode":15,"carbonModifiers":6144}"#
    private var defaults: UserDefaults!
    private var suite = ""

    override func setUp() {
        suite = "reword-tests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
    }

    override func tearDown() { defaults.removePersistentDomain(forName: suite) }

    func testMovesOldDefaultToControlOptionR() {
        defaults.set(oldDefault, forKey: key)
        XCTAssertTrue(ShortcutMigration.run(defaults: defaults))
        XCTAssertEqual(defaults.string(forKey: key), newDefault)
    }

    func testOldDefaultWithKeysInOtherOrderStillMoves() {
        defaults.set(#"{"carbonModifiers":2304,"carbonKeyCode":15}"#, forKey: key)
        XCTAssertTrue(ShortcutMigration.run(defaults: defaults))
        XCTAssertEqual(defaults.string(forKey: key), newDefault)
    }

    func testLeavesOtherShortcutsAlone() {
        for other in [#"{"carbonKeyCode":15,"carbonModifiers":768}"#,      // ⇧⌘R
                      #"{"carbonKeyCode":2,"carbonModifiers":2304}"#,      // ⌥⌘D
                      newDefault] {
            tearDown(); setUp()
            defaults.set(other, forKey: key)
            XCTAssertFalse(ShortcutMigration.run(defaults: defaults))
            XCTAssertEqual(defaults.string(forKey: key), other)
            XCTAssertTrue(defaults.bool(forKey: ShortcutMigration.flagKey))
        }
    }

    func testLeavesClearedOrMissingShortcutAlone() {
        defaults.set(false, forKey: key)   // what KeyboardShortcuts saves when the owner clears it
        XCTAssertFalse(ShortcutMigration.run(defaults: defaults))
        XCTAssertEqual(defaults.object(forKey: key) as? Bool, false)

        tearDown(); setUp()
        XCTAssertFalse(ShortcutMigration.run(defaults: defaults))
        XCTAssertNil(defaults.object(forKey: key))
        XCTAssertTrue(defaults.bool(forKey: ShortcutMigration.flagKey))
    }

    func testRunsOnlyOnce() {
        defaults.set(oldDefault, forKey: key)
        ShortcutMigration.run(defaults: defaults)
        defaults.set(oldDefault, forKey: key)   // the owner picks ⌥⌘R again
        XCTAssertFalse(ShortcutMigration.run(defaults: defaults))
        XCTAssertEqual(defaults.string(forKey: key), oldDefault)
    }
}
