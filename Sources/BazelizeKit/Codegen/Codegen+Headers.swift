import Foundation
import PathKit
import Util
import Xcode

/// Headers Xcode resolves through its implicit header map.
///
/// Xcode builds a header map covering every header in the target, so
/// `#import "Other.h"` works no matter which directory the header lives in and
/// whether it belongs to a build phase at all. Bazel resolves includes by path,
/// so those headers have to be declared as inputs and their directories exposed
/// as include paths.
extension Target {
    // MARK: Internal

    /// Headers that belong in the module: Xcode only publishes the ones flagged
    /// `Public` or `Private` in the Headers phase, and modularizing the rest breaks
    /// the module build (project headers routinely pull in C++ or private SDK code).
    func moduleHeaderFiles(project _: borrowing Project) -> [String] {
        let exported = exportedHeaders
        /// Targets that publish nothing still need their headers reachable, so fall
        /// back to treating them all as module headers.
        return exported.isEmpty ? Array(Set(headers)).sorted() : exported.sorted()
    }

    /// The same headers, addressed through the flattened `Headers/<Module>/` tree the
    /// layout materializes.
    ///
    /// Xcode copies a framework's published headers into one flat directory, which is
    /// why `#import <Module/Any.h>` works no matter where the header lives in the
    /// project. Bazel needs that directory to exist for the same imports to resolve.
    func flattenedModuleHeaderFiles(project: borrowing Project) -> [String] {
        moduleHeaderFiles(project: project).map { header in
            "\(Self.moduleHeaderRoot)/\(codegenModuleName)/\(Path(header).lastComponent)"
        }
    }

    static let moduleHeaderRoot = "Headers"

    /// Headers that are compile inputs only.
    func internalHeaderFiles(project: borrowing Project) -> [String] {
        let module = Set(moduleHeaderFiles(project: project))
        let siblings = siblingHeaderPaths(project: project).map { "Sources/\($0)" }
        let searched = searchPathHeaderFiles(project: project)
        return Array(Set(projectHeaders + siblings + searched).subtracting(module)).sorted()
    }

    /// Headers reachable only through `HEADER_SEARCH_PATHS`.
    ///
    /// Bazel sandboxes compile actions, so an include path is useless unless the
    /// headers behind it are declared inputs.
    func searchPathHeaderFiles(project: borrowing Project) -> [String] {
        let workspace = Path(project.workspacePath)

        return headerSearchPaths(project: project).flatMap { directory -> [String] in
            let root = workspace + directory
            guard root.isDirectory, let children = try? root.recursiveChildren() else { return [] }

            return children
                .filter(\.isHeader)
                .compactMap { child -> String? in
                    let absolute = child.absolute().string
                    let prefix = root.absolute().string + "/"
                    guard absolute.hasPrefix(prefix) else { return nil }
                    return "Sources/\(directory)/\(absolute.dropFirst(prefix.count))"
                }
        }
    }

    func headerIncludes(project: borrowing Project) -> [String] {
        let all = moduleHeaderFiles(project: project) + internalHeaderFiles(project: project)
        let directories = all.map { header in
            Path(header).parent().string
        } + headerSearchPaths(project: project).map { path in
            "Sources/\(path)"
        } + [Self.moduleHeaderRoot, "\(Self.moduleHeaderRoot)/\(codegenModuleName)"]

        /// "." keeps a public header reachable by its own relative path.
        /// https://github.com/bazelbuild/bazel/issues/92
        ///
        /// ".." is the `Targets/` root: a package is named after its target, so it
        /// makes `#import <Module/Module-Swift.h>` — the generated Swift header Xcode
        /// publishes inside the framework — and cross-target framework-style imports
        /// resolve, in both the source and the generated file tree.
        return Array(Set(directories + [".", ".."])).sorted()
    }

    /// `GCC_PREPROCESSOR_DEFINITIONS`, split by what survives a command line.
    ///
    /// A plain `NAME=1` goes in as a `-D` copt, because that is the only form a
    /// clang module build sees: a module is compiled in its own clang instance,
    /// which ignores a force-included header but hashes the `-D` flags. UTM's
    /// `#if !defined(WITH_USB)` in a header the mixed target modularizes needs
    /// exactly that.
    ///
    /// Anything else — `ID=@"com.x"` — cannot survive: Bazel re-tokenizes the
    /// rules' `defines` attribute and the rules_swift worker's param files mangle
    /// the quoting of a copt, so those are force-included as a header instead.
    static let definesHeaderPath = "Generated/BazelizeDefines.h"

    /// `NAME`, or `NAME=` followed by characters no shell or param file rewrites.
    private static var plainDefine: Regex<(Substring, Substring?)> {
        #/[A-Za-z_][A-Za-z0-9_]*(=[A-Za-z0-9_./+-]*)?/#
    }

    /// Whether a definition survives as a `-D` flag, rather than needing the header.
    static func isPlainDefine(_ definition: String) -> Bool {
        definition.wholeMatch(of: plainDefine) != nil
    }

    private var definitions: (plain: [String], quoted: [String]) {
        let all = prefer(\.preprocessorDefinitions) ?? []
        return (
            plain: all.filter(Self.isPlainDefine),
            quoted: all.filter { !Self.isPlainDefine($0) })
    }

    var definesHeader: String? {
        definitions.quoted.isEmpty ? nil : Self.definesHeaderPath
    }

    var headerDefinitions: [String] {
        definitions.quoted
    }

    /// `GCC_PREFIX_HEADER`, relative to the target's `Sources/` tree.
    var prefixHeader: String? {
        guard let header = prefer(\.prefixHeader), !header.hasPrefix("/") else { return nil }
        return "Sources/\(Path(header).normalize().string)"
    }

    private var prefixHeaderFlags: [String] {
        guard let prefixHeader else { return [] }
        return ["-include", "Targets/\(name)/\(prefixHeader)"]
    }

    var forceIncludeFlags: [String] {
        let defines = definitions.plain.map { definition in
            "-D\(definition)"
        }
        let header = definesHeader.map { path in
            ["-include", "Targets/\(name)/\(path)"]
        } ?? []
        return defines + header + prefixHeaderFlags
    }

    /// The same header, force-included into `swiftc`'s clang importer so a bridging
    /// or umbrella header can rely on the definitions.
    func forceIncludeCopts() -> [String] {
        forceIncludeFlags.flatMap { flag in
            ["-Xcc", flag]
        }
    }

    /// The same include paths, spelled for `swiftc`'s clang importer.
    ///
    /// Bazel resolves the `includes` attribute relative to the package, raw `-I`
    /// flags relative to the execution root.
    func swiftIncludeCopts(project: borrowing Project) -> [String] {
        headerIncludes(project: project)
            .filter { $0 != "." }
            .flatMap { directory in
                ["-Xcc", "-ITargets/\(name)/\(directory)"]
            }
    }

    /// Workspace-relative `HEADER_SEARCH_PATHS` entries.
    func headerSearchPaths(project: borrowing Project) -> [String] {
        let workspace = Path(project.workspacePath)
        return (prefer(\.headerSearchPaths) ?? []).compactMap { path in
            Self.workspaceRelativeSearchPath(path, workspace: workspace)
        }
    }

    /// A search path as a directory of the workspace.
    ///
    /// Xcode resolves search paths against the project; anything outside the
    /// workspace cannot be materialized into the target tree, and neither can a
    /// path that still carries a `$(SETTING:modifier)` no setting resolved.
    static func workspaceRelativeSearchPath(_ path: String, workspace: Path) -> String? {
        guard !path.contains("$") else { return nil }

        let normalized = Path(path).normalize().string
        guard normalized != "." else { return nil }

        if !normalized.hasPrefix("/") {
            return normalized
        }

        let prefix = workspace.absolute().string + "/"
        guard normalized.hasPrefix(prefix) else { return nil }
        return String(normalized.dropFirst(prefix.count))
    }

    /// Workspace-relative headers that sit next to the target's compiled sources.
    func siblingHeaderPaths(project: borrowing Project) -> [String] {
        let workspace = Path(project.workspacePath)

        return sourceDirectories.flatMap { directory -> [String] in
            let sourceDirectory = directory.isEmpty ? workspace : workspace + directory
            guard sourceDirectory.isDirectory, let children = try? sourceDirectory.children() else {
                return []
            }

            return children
                .filter(\.isHeader)
                .map { child in
                    directory.isEmpty ? child.lastComponent : "\(directory)/\(child.lastComponent)"
                }
        }
    }

    /// Bazel picks the clang dialect from the file extension, Xcode from the
    /// declared file type. When every C-family source in the target is
    /// Objective-C++ but not named `.mm`, the dialect has to be forced.
    var clangDialectCopts: [String] {
        let clangSources = srcs_c + srcs_cpp + srcs_objc + srcs_objcpp
        guard !clangSources.isEmpty else { return [] }
        guard srcs_objcpp.count == clangSources.count else { return [] }
        guard srcs_objcpp.contains(where: { !$0.hasSuffix(FileExtension.mm.suffix) }) else { return [] }

        return ["-x", "objective-c++"]
    }

    /// `OTHER_CFLAGS`, and `OTHER_CPLUSPLUSFLAGS` when the target has nothing
    /// that compiles as C.
    ///
    /// Xcode keeps one flag list per dialect; a Bazel C-family rule has a
    /// single `copts` for all of them, and a C++ dialect flag reaching a C
    /// compile is an error rather than a flag clang ignores. A target that
    /// mixes the two is told what was left out.
    func clangCopts(_ kit: Kit) -> [String] {
        let flags = prefer(\.otherCFlags) ?? []
        let cPlusPlusFlags = prefer(\.otherCPlusPlusFlags) ?? []
        guard !cPlusPlusFlags.isEmpty else { return flags }

        guard srcs_c.isEmpty, srcs_objc.isEmpty else {
            kit.note("""
            Target(\(name)) compiles C as well as C++: \
            OTHER_CPLUSPLUSFLAGS (\(cPlusPlusFlags.joined(separator: " "))) is left out, \
            because one rule compiles both and those flags reject a C file.
            """)
            return flags
        }

        return flags + cPlusPlusFlags
    }

    /// Flags as a C-family rule has to be given them: `objc_library` runs
    /// `copts` and `linkopts` through Bazel's Bourne-shell tokenization, so a
    /// flag Xcode passes as one argument — `-DMESSAGE="two words"` — is quoted
    /// to come out of it as that one argument again. `swift_library` passes
    /// its flags through as they are and takes them unquoted.
    static func tokenized(_ flags: [String]) -> [String] {
        flags.map { flag in
            guard flag.contains(where: { $0.isWhitespace || $0 == "'" || $0 == "\"" || $0 == #"\"# }) else {
                return flag
            }
            return "'" + flag.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
        }
    }

    // MARK: Private

    /// Workspace-relative directories holding the target's compiled sources.
    private var sourceDirectories: Set<String> {
        Set(
            srcs.map { source in
                let relative = source.delete(prefix: "Sources/") ?? source
                let directory = Path(relative).parent().string
                return directory == "." ? "" : directory
            })
    }
}

extension Path {
    var isHeader: Bool {
        guard let ext = FileExtension(caseInsensitivePath: string) else { return false }
        return [FileExtension.h, .hh, .hpp, .hxx].contains(ext)
    }
}
