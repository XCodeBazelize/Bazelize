import Foundation
import PathKit

// MARK: - BinaryLinkage

/// Whether a prebuilt binary is linked into its consumer rather than embedded.
enum BinaryLinkage {
    static func isStatic(framework: Path) throws -> Bool {
        let binary = framework + framework.lastComponentWithoutExtension
        return try isStatic(binary: Data(contentsOf: binary.url, options: .mappedIfSafe), offset: 0)
    }

    static func isStatic(xcframework: Path) throws -> Bool {
        for slice in try xcframework.children() where slice.isDirectory {
            let entries = try slice.children()
            if entries.contains(where: { $0.extension == "a" }) { return true }
            if let framework = entries.first(where: { $0.extension == "framework" }) {
                return try isStatic(framework: framework)
            }
        }
        return false
    }

    /// Archives, universal files containing archives, and non-dylib Mach-O images
    /// link statically. Every architecture in a universal file has the same kind.
    static func isStatic(binary: Data, offset: Int) -> Bool {
        guard let magic = binary.word(at: offset, littleEndian: false) else { return false }
        switch magic {
        case fat32, fat64:
            let field = magic == fat64 ? offset + 20 : offset + 16
            guard let slice = binary.word(at: field, littleEndian: false) else { return false }
            return isStatic(binary: binary, offset: Int(slice))
        case machOBigEndian32, machOBigEndian64:
            return binary.word(at: offset + 12, littleEndian: false) != dylib
        case machOLittleEndian32, machOLittleEndian64:
            return binary.word(at: offset + 12, littleEndian: true) != dylib
        default:
            return binary.dropFirst(offset).starts(with: "!<arch>".utf8)
        }
    }

    private static let fat32: UInt32 = 0xCAFE_BABE
    private static let fat64: UInt32 = 0xCAFE_BABF
    private static let machOBigEndian32: UInt32 = 0xFEED_FACE
    private static let machOBigEndian64: UInt32 = 0xFEED_FACF
    private static let machOLittleEndian32: UInt32 = 0xCEFA_EDFE
    private static let machOLittleEndian64: UInt32 = 0xCFFA_EDFE
    /// `MH_DYLIB`.
    private static let dylib: UInt32 = 6
}

extension Data {
    fileprivate func word(at offset: Int, littleEndian: Bool) -> UInt32? {
        guard offset >= 0, offset <= count, count - offset >= 4 else { return nil }
        return withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            let value = bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
            return littleEndian ? UInt32(littleEndian: value) : UInt32(bigEndian: value)
        }
    }
}
