import StringifyMacros
import SwiftSyntaxMacrosTestSupport
import XCTest

/// The macro's own module, imported rather than loaded: the expansion is the
/// source the test sees, so it passes only if this module was linked.
final class StringifyMacrosTests: XCTestCase {
    func testExpansion() {
        assertMacroExpansion(
            "#stringify(a + b)",
            expandedSource: #"(a + b, "a + b")"#,
            macros: ["stringify": StringifyMacro.self])
    }
}
