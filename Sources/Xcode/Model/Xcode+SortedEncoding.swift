import NewCodable

extension CommonEncoder where Self: ~Copyable & ~Escapable {
    /// Encodes a dictionary with its keys in sorted order.
    ///
    /// `NewJSONEncoder` has no sorted-keys option and writes a dictionary in the
    /// order it is given, so `bazelize dump` output stays stable only if the keys
    /// are sorted before they are encoded.
    mutating func encodeSortedDictionary<Value: CommonEncodable>(
        _ dictionary: [String: Value]) throws(CodingError.Encoding)
    {
        try encodeDictionary(elementCount: dictionary.count) { d throws(CodingError.Encoding) in
            for (key, value) in dictionary.sorted(by: { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }) {
                try d.encode(key: key, value: value)
            }
        }
    }
}
