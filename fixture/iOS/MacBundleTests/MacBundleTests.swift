import XCTest

/// The fixture's test that runs on the host: a macOS test bundle loads into
/// `xctest` on the machine that builds it, so it needs no Simulator. Every other
/// test target of the fixture is an iOS one.
final class MacBundleTests: XCTestCase {
    func testRunsOnMacOS() {
        #if os(macOS)
        XCTAssertTrue(Bundle(for: Self.self).bundlePath.hasSuffix(".xctest"))
        #else
        XCTFail("This test bundle is built for macOS")
        #endif
    }
}
