/// Lays out compact JSON the way `JSONEncoder`'s `.prettyPrinted` does.
///
/// `NewJSONEncoder`'s own pretty mode cannot be used for `bazelize dump`: it
/// traps on an empty array (the indent is decremented without having been
/// incremented) and writes an empty object as `{` newline `}`, where Foundation
/// writes a blank line between the brackets. `dump` output is diffed across
/// versions, so the layout has to stay as it was.
package enum PrettyJSON {
    /// `compact` must be valid JSON without any whitespace outside strings.
    package static func format(_ compact: [UInt8]) -> String {
        var output: [UInt8] = []
        output.reserveCapacity(compact.count + compact.count / 2)
        var depth = 0
        var inString = false
        var escaped = false
        var index = 0

        func newline(_ depth: Int) {
            output.append(UInt8(ascii: "\n"))
            output.append(contentsOf: repeatElement(UInt8(ascii: " "), count: depth * 2))
        }

        while index < compact.count {
            let byte = compact[index]
            index += 1

            if inString {
                output.append(byte)
                if escaped {
                    escaped = false
                } else if byte == UInt8(ascii: #"\"#) {
                    escaped = true
                } else if byte == UInt8(ascii: "\"") {
                    inString = false
                }
                continue
            }

            switch byte {
            case UInt8(ascii: "\""):
                inString = true
                output.append(byte)
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                output.append(byte)
                let closer = byte == UInt8(ascii: "{") ? UInt8(ascii: "}") : UInt8(ascii: "]")
                if index < compact.count, compact[index] == closer {
                    // An empty container still spans a blank line.
                    output.append(UInt8(ascii: "\n"))
                    newline(depth)
                    output.append(closer)
                    index += 1
                } else {
                    depth += 1
                    newline(depth)
                }
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                depth -= 1
                newline(depth)
                output.append(byte)
            case UInt8(ascii: ","):
                output.append(byte)
                newline(depth)
            case UInt8(ascii: ":"):
                output.append(contentsOf: [UInt8(ascii: " "), byte, UInt8(ascii: " ")])
            default:
                output.append(byte)
            }
        }

        return String(decoding: output, as: UTF8.self)
    }
}
