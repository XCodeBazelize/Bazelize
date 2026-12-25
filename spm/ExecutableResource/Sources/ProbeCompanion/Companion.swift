import Foundation

public enum Companion {
    public static func text() throws -> String {
        guard let url = Bundle.module.url(forResource: "companion", withExtension: "txt") else {
            fatalError("missing resource: companion.txt")
        }
        return try String(contentsOf: url, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
