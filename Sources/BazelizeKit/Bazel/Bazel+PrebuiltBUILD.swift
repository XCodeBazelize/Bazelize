import BazelRules
import PathKit
import Starlark
import Xcode

extension Bazel {
    struct PrebuiltBuild: BazelFile {
        let path: Path
        public let builder = CodeBuilder()
        init(_ root: Path) {
            path = root + "Prebuilt" + "BUILD"
        }

        var code: String {
            builder.build()
        }

        mutating func setup(_ kit: Kit) throws {
            /// A binary that only exists after a bootstrap script has run is
            /// not importable, and declaring it leaves the workspace
            /// unloadable — iina references dylibs it builds separately. The
            /// layout is what says the file is missing; here it is simply left
            /// out.
            let imported = kit.project.mapTargets { $0.files.frameworks }
                .flatMap { $0 }
                .filter { file in
                    guard file.label?.hasPrefix("//Prebuilt:") == true else { return false }
                    guard let fullPath = file.fullPath else { return false }
                    return Path(fullPath).exists
                }

            let frameworks = imported.filter { file in
                file.fileType == "wrapper.framework"
            }

            let xcframeworks = imported.filter { file in
                file.fileType == "wrapper.xcframework"
            }

            let staticLibraries = imported.filter { file in
                file.fileType == "archive.ar"
            }

            let dynamicLibraries = imported.filter { file in
                file.fileType == "compiled.mach-o.dylib"
            }

            try buildFrameworks(frameworks)
            try buildXCFrameworks(xcframeworks)
            buildLibraries(staticLibraries, dynamicLibraries)
        }

        /// Checked-in `.a`/`.dylib` binaries; `cc_import` is the only rule that takes
        /// a bare library and still exposes it to Swift and Objective-C targets.
        private func buildLibraries(_ staticLibraries: [Xcode.File], _ dynamicLibraries: [Xcode.File]) {
            guard !staticLibraries.isEmpty || !dynamicLibraries.isEmpty else { return }

            for file in unique(staticLibraries) {
                guard let path = file.path, !path.isEmpty else { continue }
                builder.call(
                    Rules.Cc.Rule.cc_import(
                        name: Path(path).lastComponentWithoutExtension,
                        static_library: .named(Path(path).lastComponent),
                        visibility: .public))
            }

            for file in unique(dynamicLibraries) {
                guard let path = file.path, !path.isEmpty else { continue }
                builder.call(
                    Rules.Cc.Rule.cc_import(
                        name: Path(path).lastComponentWithoutExtension,
                        shared_library: .named(Path(path).lastComponent),
                        visibility: .public))
            }
        }

        private func buildXCFrameworks(_ files: [Xcode.File]) throws {
            guard !files.isEmpty else { return }

            for file in unique(files) {
                guard let path = file.path, !path.isEmpty, let fullPath = file.fullPath else { continue }
                let name = Path(path).lastComponentWithoutExtension
                let imports = Starlark.glob(["\(Path(path).lastComponent)/**"])
                if try BinaryLinkage.isStatic(xcframework: Path(fullPath)) {
                    builder.call(
                        Rules.Apple.General.Rule.apple_static_xcframework_import(
                            name: name,
                            xcframework_imports: imports,
                            visibility: .public))
                } else {
                    builder.call(
                        Rules.Apple.General.Rule.apple_dynamic_xcframework_import(
                            name: name,
                            xcframework_imports: imports,
                            visibility: .public))
                }
            }
        }

        private func buildFrameworks(_ files: [Xcode.File]) throws {
            guard !files.isEmpty else { return }

            for file in unique(files) {
                guard let path = file.path, !path.isEmpty, let fullPath = file.fullPath else { continue }
                let name = Path(path).lastComponentWithoutExtension
                let imports = Starlark.glob(["\(Path(path).lastComponent)/**"])
                if try BinaryLinkage.isStatic(framework: Path(fullPath)) {
                    builder.call(
                        Rules.Apple.General.Rule.apple_static_framework_import(
                            name: name,
                            framework_imports: imports,
                            visibility: .public))
                } else {
                    builder.call(
                        Rules.Apple.General.Rule.apple_dynamic_framework_import(
                            name: name,
                            framework_imports: imports,
                            visibility: .public))
                }
            }
        }

        /// Ordered by file name: targets come out of XcodeProj's object
        /// dictionary in no fixed order, so their order cannot decide the output.
        private func unique(_ files: [Xcode.File]) -> [Xcode.File] {
            var seen = Set<String>()
            return files.filter { file in
                guard let path = file.path, !path.isEmpty else { return false }
                return seen.insert(path).inserted
            }
            .sorted { Path($0.path ?? "").lastComponent < Path($1.path ?? "").lastComponent }
        }
    }
}
