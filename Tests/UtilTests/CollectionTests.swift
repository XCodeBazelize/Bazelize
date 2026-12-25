import Foundation
import PathKit
import Testing
@testable import Util

struct CollectionTests {
    @Test
    func uniqueKeepsTheFirstOfEachKeyInOrder() {
        let values = [("a", 1), ("b", 2), ("a", 3), ("c", 4), ("b", 5)]

        #expect(values.unique { $0.0 }.map(\.1) == [1, 2, 4])
    }

    @Test
    func toDictionaryKeepsTheFirstOfADuplicatedKey() {
        let result: [String: Int] = [("a", 1), ("b", 2), ("a", 3)].toDictionary()

        #expect(result == ["a": 1, "b": 2])
    }

    @Test
    func nonEmptyIsNilOnlyForAnEmptyCollection() {
        #expect([Int]().nonEmpty == nil)
        #expect([1].nonEmpty == [1])
        #expect("".nonEmpty == nil)
    }

    @Test
    func unquotedStripsOneMatchingPairOfQuotes() {
        #expect("'a b'".unquoted == "a b")
        #expect(#""a b""#.unquoted == "a b")
        #expect(#"'a""#.unquoted == #"'a""#)
        #expect("'".unquoted == "'")
        #expect("''".unquoted == "")
    }

    @Test
    func realPathKeepsAMissingFileUnderItsResolvedAncestor() throws {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        try root.mkpath()
        defer { try? root.delete() }

        let resolved = (root + "missing/leaf").string.realPath

        #expect(resolved == root.string.realPath + "/missing/leaf")
    }
}
