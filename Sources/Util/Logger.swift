//
//  Logger.swift
//
//
//  Created by Yume on 2022/10/10.
//

import Foundation
#if canImport(os)
import os
#endif

// MARK: - Log

public enum Log {
    private static let domain = "com.xcode.bazelize"

    public static let codeGenerate = Logger(subsystem: domain, category: "code generate")
    public static let dump = Logger(subsystem: domain, category: "dump")
}

#if !canImport(os)
/// Where unified logging does not exist, the same calls write to standard
/// error: Linux has no `os.Logger`, and the messages are diagnostics either way.
public struct Logger: Sendable {
    private let category: String

    public init(subsystem _: String, category: String) {
        self.category = category
    }

    public func info(_ message: LogMessage) {
        write("info", message)
    }

    public func warning(_ message: LogMessage) {
        write("warning", message)
    }

    public func error(_ message: LogMessage) {
        write("error", message)
    }

    private func write(_ level: String, _ message: LogMessage) {
        FileHandle.standardError.write(Data(("[\(category)] \(level): \(message.text)" + "\n").utf8))
    }
}

/// The privacy levels `os.Logger` interpolation accepts. Standard error has no
/// redaction, so every level prints the value.
public enum LogPrivacy: Sendable {
    case `public`
    case `private`
    case auto
}

public struct LogMessage: ExpressibleByStringInterpolation, Sendable {
    public struct StringInterpolation: StringInterpolationProtocol {
        fileprivate var text = ""

        public init(literalCapacity: Int, interpolationCount _: Int) {
            text.reserveCapacity(literalCapacity)
        }

        public mutating func appendLiteral(_ literal: String) {
            text += literal
        }

        public mutating func appendInterpolation(_ value: some Any, privacy _: LogPrivacy = .auto) {
            text += "\(value)"
        }
    }

    fileprivate let text: String

    public init(stringLiteral value: String) {
        text = value
    }

    public init(stringInterpolation: StringInterpolation) {
        text = stringInterpolation.text
    }
}
#endif
