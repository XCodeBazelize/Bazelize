import Foundation

extension Starlark.Statement {
    /// `load(bzl, symbols...)`, for example
    /// `load("@rules_cc//cc:defs.bzl", "cc_library")`.
    public struct Load: Text {
        /// The label of the `.bzl` file the symbols are loaded from, the first
        /// argument of `load(...)`.
        public let bzl: Starlark.Label
        public let symbols: [Starlark.Statement.LoadSymbol]

        public var statemenet: Starlark.Statement {
            .load(self)
        }

        public init(bzl: Starlark.Label, symbols: [Starlark.Statement.LoadSymbol] = []) {
            self.bzl = bzl
            self.symbols = symbols
        }

        public var text: String {
            let renderedSymbols = symbols.map(\.text).joined(separator: ", ")
            if renderedSymbols.isEmpty {
                return "load(\(bzl.text))"
            }
            return "load(\(bzl.text), \(renderedSymbols))"
        }
    }

    public struct LoadSymbol: Hashable, Text {
        public let exported: String
        public let local: String?

        public init(_ exported: String, as local: String? = nil) {
            self.exported = exported
            self.local = local
        }

        public var text: String {
            if let local, local != exported {
                return #"\#(local) = "\#(exported)""#
            }
            return #""\#(exported)""#
        }
    }
}

// MARK: - Starlark.Statement.LoadSymbol + ExpressibleByStringLiteral

extension Starlark.Statement.LoadSymbol: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) {
        self.init(value)
    }
}

// MARK: - Starlark.Statement.Load + Comparable

extension Starlark.Statement.Load: Comparable {
    /// buildifier's order, not the string's: a bzl with a repository leads,
    /// a relative one trails.
    public static func < (lhs: Self, rhs: Self) -> Bool {
        Starlark.Format.loadPrecedes(lhs.bzl.value, rhs.bzl.value)
    }
}
