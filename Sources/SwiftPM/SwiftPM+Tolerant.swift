import NewCodable

// MARK: - TolerantValue

/// A value read out of whatever the dump holds under a key.
///
/// The dump spans every tools version, and a key that does not apply is simply
/// missing, so a field that is absent, null or of another shape than expected
/// means "not there" rather than a failure of the whole manifest. A decoder
/// cannot be told to carry on after an error, so a value is never decoded
/// into a shape it may not have: each one is read by what it turns out to be
/// (`decodeAny`), and every shape a type does not take is consumed and
/// answered with `nil`.
protocol TolerantValue {
    static func string(_ value: String) -> Self?
    static func null() -> Self?
    /// A number, a boolean or bytes.
    static func scalar() -> Self?
    static func elements(from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding) -> Self?
    static func fields(from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding) -> Self?
}

extension TolerantValue {
    static func string(_: String) -> Self? { nil }
    static func null() -> Self? { nil }
    static func scalar() -> Self? { nil }

    static func elements(
        from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
        -> Self?
    {
        try decoder.skipElements()
        return nil
    }

    static func fields(
        from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
        -> Self?
    {
        try decoder.eachField { (_: String, value) throws(CodingError.Decoding) in
            try value.skip()
        }
        return nil
    }
}

// MARK: - TolerantModel

/// A part of the dump that is an object, and is a model when it is decoded on
/// its own: one that is not an object, or lacks what it needs, is an error.
protocol TolerantModel: TolerantValue, CommonDecodable { }

extension TolerantModel {
    package static func decode(
        from decoder: inout some(CommonDecoder & ~Escapable)) throws(CodingError.Decoding)
        -> Self
    {
        let model = try decoder.decodeStruct { fields throws(CodingError.Decoding) in
            try Self.fields(from: &fields)
        }
        guard let model else {
            throw CodingError.dataCorrupted(debugDescription: "Not a \(Self.self)")
        }
        return model
    }
}

// MARK: - CommonStructDecoder + eachField

extension CommonStructDecoder where Self: ~Escapable {
    /// Every field of the object, read to its end.
    ///
    /// `decodeEachKeyAndValue` is overloaded on a closure that returns `Bool` to
    /// stop early; a multi-statement closure without an explicit `-> Void`
    /// picks that one and fails to compile. Only this name is used here, so no
    /// spelling of the closure can select the wrong overload.
    mutating func eachField(
        _ body: (String, inout ValueDecoder) throws(CodingError.Decoding) -> Void) throws(CodingError.Decoding)
    {
        try decodeEachKeyAndValue { key, value throws(CodingError.Decoding) in
            try body(key, &value)
            return false
        }
    }
}

// MARK: - Tolerant

/// What `T` makes of a value, or `nil` when the value is not one.
struct Tolerant<Value: TolerantValue>: CommonDecodable {
    let value: Value?

    static func decode(
        from decoder: inout some(CommonDecoder & ~Escapable)) throws(CodingError.Decoding)
        -> Tolerant
    {
        try decoder.decodeAny(TolerantVisitor<Value>())
    }
}

// MARK: - TolerantVisitor

private struct TolerantVisitor<Value: TolerantValue>: CommonDecodingVisitor {
    typealias DecodedValue = Tolerant<Value>

    func visit(_: Bool) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visit(_: Int64) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visit(_: UInt64) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visit(_: Int128) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visit(_: UInt128) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visit(_: Double) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visitBytes(_: [UInt8]) throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.scalar()) }
    func visitNone() throws(CodingError.Decoding) -> Tolerant<Value> { Tolerant(value: Value.null()) }

    func visitString(_ string: String) throws(CodingError.Decoding) -> Tolerant<Value> {
        Tolerant(value: Value.string(string))
    }

    func visitUTF8Bytes(_ buffer: UTF8Span) throws(CodingError.Decoding) -> Tolerant<Value> {
        Tolerant(value: Value.string(String(copying: buffer)))
    }

    func visit(decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding) -> Tolerant<Value> {
        Tolerant(value: try Value.fields(from: &decoder))
    }

    func visit(decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding) -> Tolerant<Value> {
        Tolerant(value: try Value.elements(from: &decoder))
    }
}

extension CommonDecoder where Self: ~Escapable {
    /// Reads a value to get past it.
    mutating func skip() throws(CodingError.Decoding) {
        _ = try decode(Tolerant<Ignored>.self)
    }
}

extension CommonArrayDecoder where Self: ~Escapable {
    mutating func skipElements() throws(CodingError.Decoding) {
        try decodeEachElement { element throws(CodingError.Decoding) in
            try element.skip()
        }
    }
}

// MARK: - Ignored

/// A value that is read only to be passed over.
private struct Ignored: TolerantValue { }

// MARK: - Nullable

/// `null`, or a `Wrapped`: for a field that is allowed to be null but not to
/// be something else.
struct Nullable<Wrapped: TolerantValue>: TolerantValue {
    let wrapped: Wrapped?

    static func null() -> Nullable? { Nullable(wrapped: nil) }
    static func string(_ value: String) -> Nullable? { Wrapped.string(value).map { Nullable(wrapped: $0) } }
    static func scalar() -> Nullable? { Wrapped.scalar().map { Nullable(wrapped: $0) } }

    static func elements(
        from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
        -> Nullable?
    {
        try Wrapped.elements(from: &decoder).map { Nullable(wrapped: $0) }
    }

    static func fields(
        from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
        -> Nullable?
    {
        try Wrapped.fields(from: &decoder).map { Nullable(wrapped: $0) }
    }
}

// MARK: - StringOrStrings

/// A string, a list of strings, or anything else: the shapes the value of a
/// setting or of a condition takes.
enum StringOrStrings: TolerantValue {
    case text(String)
    case list([String])
    case other

    var strings: [String]? {
        if case .list(let strings) = self { strings } else { nil }
    }

    static func string(_ value: String) -> StringOrStrings? { .text(value) }
    static func null() -> StringOrStrings? { .other }
    static func scalar() -> StringOrStrings? { .other }

    static func elements(
        from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
        -> StringOrStrings?
    {
        var strings: [String] = []
        var allStrings = true

        try decoder.decodeEachElement { element throws(CodingError.Decoding) in
            if let string = try element.decode(Tolerant<String>.self).value {
                strings.append(string)
            } else {
                allStrings = false
            }
        }

        return allStrings ? .list(strings) : .other
    }

    static func fields(
        from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
        -> StringOrStrings?
    {
        try decoder.eachField { (_: String, value) throws(CodingError.Decoding) in
            try value.skip()
        }
        return .other
    }
}

// MARK: - String + TolerantValue

extension String: TolerantValue {
    static func string(_ value: String) -> String? { value }
}

// MARK: - Array + TolerantValue

extension Array: TolerantValue where Element: TolerantValue {
    /// A list is only believed whole: one element that is not an `Element`
    /// makes the rest as good as nothing.
    static func elements(
        from decoder: inout some CommonArrayDecoder & ~Escapable) throws(CodingError.Decoding)
        -> [Element]?
    {
        var result: [Element] = []
        var wellFormed = true

        try decoder.decodeEachElement { element throws(CodingError.Decoding) in
            if let value = try element.decode(Tolerant<Element>.self).value {
                result.append(value)
            } else {
                wellFormed = false
            }
        }

        return wellFormed ? result : nil
    }
}

// MARK: - Dictionary + TolerantValue

extension Dictionary: TolerantValue where Key == String, Value: TolerantValue {
    static func fields(
        from decoder: inout some CommonStructDecoder & ~Escapable) throws(CodingError.Decoding)
        -> [String: Value]?
    {
        var result: [String: Value] = [:]
        var wellFormed = true

        try decoder.eachField { (key: String, value) throws(CodingError.Decoding) in
            if let element = try value.decode(Tolerant<Value>.self).value {
                result[key] = element
            } else {
                wellFormed = false
            }
        }

        return wellFormed ? result : nil
    }
}
