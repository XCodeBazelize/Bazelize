import Commands
import Foundation
import PathKit
import Util
import Xcode

extension Target {
    /// What the rule declares: the frameworks the project links plus the ones its
    /// Objective-C sources import.
    func sdkFrameworks(project: borrowing Project, available: Set<String>) -> [String]? {
        let all = Set(frameworksSDK).union(autolinkedFrameworks(project: project, available: available))
            .subtracting(weakFrameworksSDK)
        return all.isEmpty ? nil : all.sorted()
    }

    /// SDK frameworks the Objective-C half imports as modules.
    ///
    /// Xcode links them without anyone declaring them: clang records an autolink
    /// directive for every framework module it imports. Bazel compiles with
    /// `-fno-autolink` — it wants the dependency declared — so the imports are read
    /// out of the sources instead, exactly the set clang would have recorded.
    func autolinkedFrameworks(project: borrowing Project, available: Set<String>) -> [String] {
        guard !available.isEmpty else { return [] }

        let workspace = Path(project.workspacePath)
        let sources = srcs_c + srcs_objc + srcs_cpp + srcs_objcpp
            + moduleHeaderFiles(project: project) + internalHeaderFiles(project: project)

        var result = Set<String>()

        for source in sources {
            let path = workspace + Path(source.delete(prefix: "Sources/") ?? source)
            guard let content: String = try? path.read() else { continue }

            for name in content.importedModuleNames where available.contains(name) {
                result.insert(name)
            }
        }

        return result.sorted()
    }
}

// MARK: - SDKFrameworks

/// The frameworks an SDK ships, which is what makes an import autolinkable.
actor SDKFrameworks {
    private static let shared = SDKFrameworks()
    private var cache: [String: Task<Set<String>, any Error>] = [:]

    static func load(project: borrowing Project) async throws -> [String: Set<String>] {
        var names: Set<String> = []
        project.forEachTarget { target in
            if
                !target.srcs_c.isEmpty || !target.srcs_objc.isEmpty
                || !target.srcs_cpp.isEmpty || !target.srcs_objcpp.isEmpty
            {
                names.insert(sdkName(for: target.platformSDK))
            }
        }
        var result: [String: Set<String>] = [:]
        for sdk in names.sorted() {
            result[sdk] = try await frameworks(of: sdk)
        }
        return result
    }

    /// What `sdk` ships, read once per process.
    static func frameworks(of sdk: String) async throws -> Set<String> {
        try await shared.names(for: sdk)
    }

    private func names(for sdk: String) async throws -> Set<String> {
        if let task = cache[sdk] { return try await task.value }
        // Cache the in-flight query before awaiting it; concurrent generations
        // share discovery without sharing mutable framework sets.
        let task = Task { try await Self.read(sdk: sdk) }
        cache[sdk] = task
        return try await task.value
    }

    static func sdkName(for platform: SDK?) -> String {
        switch platform {
        case .iOS: return "iphoneos"
        case .tvOS: return "appletvos"
        case .watchOS: return "watchos"
        case .visionOS: return "xros"
        default: return "macosx"
        }
    }

    /// An SDK that cannot be found is not an SDK without frameworks: every
    /// import it should have autolinked would surface much later as an
    /// undefined symbol, so the lookup failing stops the run here.
    ///
    /// A framework directory the SDK does not have is skipped: only the macOS
    /// SDK ships `System/iOSSupport`.
    private static func read(sdk: String) async throws -> Set<String> {
        let root: Path
        do {
            root = try await Commands.xcrun.showSDK(sdk: sdk)
        } catch {
            throw SDKLookupError(sdk: sdk, reason: "\(error)")
        }
        let roots = [
            root + "System/Library/Frameworks",
            root + "System/iOSSupport/System/Library/Frameworks",
        ]

        var names = Set<String>()
        for root in roots where root.isDirectory {
            for child in try root.children() where child.extension == "framework" {
                names.insert(child.lastComponentWithoutExtension)
            }
        }

        return names
    }
}

// MARK: - SDKLookupError

struct SDKLookupError: LocalizedError, CustomStringConvertible {
    let sdk: String
    let reason: String

    var description: String {
        "Could not list the frameworks of the \(sdk) SDK, which C-family imports are autolinked against: \(reason)"
    }

    var errorDescription: String? { description }
}

extension String {
    /// `@import Accelerate;`, `#import <Accelerate/Accelerate.h>` and the `#include`
    /// spelling of the same.
    var importedModuleNames: [String] {
        let patterns = [
            /@import\s+([A-Za-z_][A-Za-z0-9_]*)/,
            /#\s*(?:import|include)\s+<([A-Za-z_][A-Za-z0-9_]*)\//,
        ]

        return patterns.flatMap { pattern in
            matches(of: pattern).map { String($0.output.1) }
        }
    }
}
