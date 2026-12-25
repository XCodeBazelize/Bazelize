import Foundation
import PathKit
import Testing
@testable import BazelizeKit

/// Whether an XCFramework's binary links statically, read from its bytes: the
/// manifest does not say, and a static archive handed to the dynamic import rule
/// fails in the bitcode stripper.
struct MachOStaticTests {
    private let object: UInt32 = 1
    private let executable: UInt32 = 2
    private let dylib: UInt32 = 6

    private func big(_ values: UInt32...) -> [UInt8] {
        values.flatMap { value in (0 ..< 4).map { UInt8((value >> (24 - 8 * $0)) & 0xFF) } }
    }

    private func little(_ values: UInt32...) -> [UInt8] {
        values.flatMap { value in (0 ..< 4).map { UInt8((value >> (8 * $0)) & 0xFF) } }
    }

    /// A Mach-O header's first four words: magic, CPU type, subtype, file type.
    private func machO(magic: UInt32, fileType: UInt32, littleEndian: Bool) -> [UInt8] {
        littleEndian
            ? big(magic) + little(7, 0, fileType)
            : big(magic, 7, 0, fileType)
    }

    private func isStatic(_ bytes: [UInt8], at offset: Int = 0) -> Bool {
        BinaryLinkage.isStatic(binary: Data(bytes), offset: offset)
    }

    @Test
    func anArchiveIsStatic() {
        #expect(isStatic(Array(("!<arch>" + "\n" + "lib.a/").utf8)))
    }

    @Test(arguments: [0xFEED_FACE, 0xFEED_FACF] as [UInt32])
    func aBigEndianImageIsStaticUnlessItIsADylib(magic: UInt32) {
        #expect(!isStatic(machO(magic: magic, fileType: dylib, littleEndian: false)))
        #expect(isStatic(machO(magic: magic, fileType: object, littleEndian: false)))
        #expect(isStatic(machO(magic: magic, fileType: executable, littleEndian: false)))
    }

    @Test(arguments: [0xCEFA_EDFE, 0xCFFA_EDFE] as [UInt32])
    func aLittleEndianImageIsStaticUnlessItIsADylib(magic: UInt32) {
        #expect(!isStatic(machO(magic: magic, fileType: dylib, littleEndian: true)))
        #expect(isStatic(machO(magic: magic, fileType: object, littleEndian: true)))
        #expect(isStatic(machO(magic: magic, fileType: executable, littleEndian: true)))
    }

    @Test
    func aFatFileIsAsItsFirstSliceIs() {
        for (fileType, expected) in [(dylib, false), (object, true)] {
            let slice = machO(magic: 0xFEED_FACF, fileType: fileType, littleEndian: false)
            /// Header, one 20-byte entry (CPU type, subtype, offset, size, alignment), the slice.
            let fat = big(0xCAFE_BABE, 1) + big(7, 0, 28, UInt32(slice.count), 14) + slice

            #expect(isStatic(fat) == expected)
        }
    }

    @Test
    func aFat64FileReadsTheLowWordOfItsSliceOffset() {
        for (fileType, expected) in [(dylib, false), (object, true)] {
            let slice = machO(magic: 0xFEED_FACF, fileType: fileType, littleEndian: false)
            /// Header, one 32-byte entry (CPU type, subtype, 64-bit offset, 64-bit size, alignment, reserved), the slice.
            let fat = big(0xCAFE_BABF, 1) + big(7, 0, 0, 40, 0, UInt32(slice.count), 14, 0) + slice

            #expect(isStatic(fat) == expected)
        }
    }

    @Test
    func aSliceAtANonZeroOffsetIsReadFromThere() {
        let padding = [UInt8](repeating: 0, count: 5)
        let image = padding + machO(magic: 0xFEED_FACF, fileType: dylib, littleEndian: false)

        #expect(!isStatic(image, at: 5))
    }

    @Test
    func aFatFileWhoseSliceIsPastItsEndIsNotStatic() {
        let fat = big(0xCAFE_BABE, 1) + big(7, 0, 4096, 16, 14)

        #expect(!isStatic(fat))
    }

    @Test(arguments: [[], [0x21], [0x21, 0x3C, 0x61], Array("hello world".utf8), Array("!<arch".utf8)] as [[UInt8]])
    func anythingElseIsNotStatic(bytes: [UInt8]) {
        #expect(!isStatic(bytes))
    }

    @Test(arguments: [false, true])
    func frameworkContainersUseTheirBinaryLinkage(archive: Bool) throws {
        let fixture = FrameworkFixture()
        defer { try? fixture.root.delete() }
        let bytes = archive
            ? Data("!<arch>".utf8)
            : Data(machO(magic: 0xCFFA_EDFE, fileType: dylib, littleEndian: true))
        try fixture.framework.mkpath()
        try fixture.xcframeworkSlice.mkpath()
        try fixture.frameworkBinary.write(bytes)
        try fixture.xcframeworkBinary.write(bytes)
        #expect(try BinaryLinkage.isStatic(framework: fixture.framework) == archive)
        #expect(try BinaryLinkage.isStatic(xcframework: fixture.xcframework) == archive)
    }

    @Test
    func anUnreadableFrameworkBinaryReportsItsReadFailure() throws {
        let fixture = FrameworkFixture()
        defer { try? fixture.root.delete() }
        try fixture.framework.mkpath()
        #expect(throws: CocoaError.self) {
            try BinaryLinkage.isStatic(framework: fixture.framework)
        }
    }

    private struct FrameworkFixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        var framework: Path { root + "Library.framework" }
        var frameworkBinary: Path { framework + "Library" }
        var xcframework: Path { root + "Library.xcframework" }
        var xcframeworkSlice: Path { xcframework + "macos-arm64/Library.framework" }
        var xcframeworkBinary: Path { xcframeworkSlice + "Library" }
    }
}
