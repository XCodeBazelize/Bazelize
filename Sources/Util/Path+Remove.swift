import Foundation
@preconcurrency import PathKit

extension Path {
    /// Removes the file, directory, or symlink at this path, if there is one.
    ///
    /// A path with nothing at it is already what the caller asked for, and a
    /// dangling symlink counts as something to remove. A removal that fails is
    /// not: whatever survives it is stale output the next build still reads,
    /// so the error names the path rather than leaving a later "file exists"
    /// to explain it.
    public func removeIfPresent() throws {
        guard exists || isSymlink else { return }
        do {
            try delete()
        } catch {
            throw PathRemovalError(path: self, reason: error.localizedDescription)
        }
    }
}

// MARK: - PathRemovalError

public struct PathRemovalError: LocalizedError, CustomStringConvertible {
    public let path: Path
    public let reason: String

    public var description: String {
        "Could not remove \(path.string): \(reason)"
    }

    public var errorDescription: String? { description }
}
