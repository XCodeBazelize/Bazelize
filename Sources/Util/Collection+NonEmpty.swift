extension Collection {
    /// `nil` rather than an empty collection, for an attribute or key that is
    /// left out when it has nothing to say.
    public var nonEmpty: Self? {
        isEmpty ? nil : self
    }
}
