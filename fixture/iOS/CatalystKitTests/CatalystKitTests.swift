import CatalystKit
import XCTest

final class CatalystKitTests: XCTestCase {
    /// Compiled for Catalyst, and run by a process that is one.
    func testRunsAsMacCatalyst() {
        XCTAssertEqual(CatalystKit.environment, "Mac Catalyst")
        #if targetEnvironment(macCatalyst)
        XCTAssertTrue(ProcessInfo.processInfo.isMacCatalystApp)
        #endif
    }
}
