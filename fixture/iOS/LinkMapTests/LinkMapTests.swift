import XCTest

/// A test bundle that asks for a link map, which rules_apple's test rules have
/// no attribute for: generation names it instead.
final class LinkMapTests: XCTestCase {
    func testRuns() {
        XCTAssertEqual(1 + 1, 2)
    }
}
