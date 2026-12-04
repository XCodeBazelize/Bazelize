import Greeter
import XCTest

final class DynamicLibraryTests: XCTestCase {
    func testGreeting() {
        XCTAssertEqual(Greeter.greeting(for: "tests"), "Hello, tests")
    }

    /// The module lives in `libGreeterKit.dylib`, not in the test bundle.
    func testModuleIsADynamicLibrary() {
        XCTAssertTrue(
            Greeter.isLoadedDynamically,
            "the module was compiled into the test bundle")
    }
}
