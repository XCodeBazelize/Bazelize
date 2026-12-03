extension Sequence {
    /// The elements in their original order, with only the first one of each key.
    public func unique<Key: Hashable>(by key: (Element) -> Key) -> [Element] {
        var seen = Set<Key>()
        return filter { seen.insert(key($0)).inserted }
    }
}
