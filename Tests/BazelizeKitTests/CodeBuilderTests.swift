import BazelRules
import Starlark
import Testing
@testable import BazelizeKit

// MARK: - CodeBuilderTests

struct CodeBuilderTests {
    @Test
    func ruleCallBringsItsLoadOnce() {
        let builder = CodeBuilder()
        builder.call(Rules.Swift.Rule.swift_library(name: "A", srcs: ["A.swift"]))
        builder.call(Rules.Swift.Rule.swift_library(name: "B", srcs: ["B.swift"]))
        builder.call(Rules.Builtin.Rule.alias(name: "C", actual: .named(":A")))

        let output = builder.build()
        let loads = output.split(separator: "\n").filter { $0.hasPrefix("load(") }

        #expect(loads == [#"load("\#(Rules.Swift.swift_library.bzl.value)", "swift_library")"#])
    }
}
