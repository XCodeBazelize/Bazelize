import Foundation
import PathKit

extension Bazel {
    /// The compile and link interface shared by Xcode and SwiftPM dylib products.
    struct DynamicLibrary: BazelFile {
        let path: Path

        init(_ root: Path) {
            path = root + "tools/dynamic_library.bzl"
        }

        var code: String { Bundle.dynamicLibrary }
    }
}
