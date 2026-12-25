//
//  RemovedLinker.swift
//
//
//  Linker flags that select ld64, which Xcode 27 removed.
//

/// Xcode 15 replaced ld64 and kept it behind `-ld_classic`; Xcode 27 removed
/// it, and the option with it (Xcode 27 release notes, Linking, 165165518). A
/// project that still selects it links nowhere, so a run names every place it
/// does. The flags are passed through unchanged: dropping one the project sets
/// is the project's decision.
enum RemovedLinker {
    private static let selectors: Set = ["-ld_classic", "-ld64"]

    /// The flags that select ld64, as the project wrote them: alone, as the
    /// argument of `-Xlinker`, or inside a `-Wl,` list.
    static func flags(in flags: [String]) -> [String] {
        flags.indices.compactMap { index in
            let flag = flags[index]
            if selectors.contains(flag) {
                return index > flags.startIndex && flags[index - 1] == "-Xlinker" ? "-Xlinker \(flag)" : flag
            }
            guard flag.hasPrefix("-Wl,") else { return nil }
            return flag.split(separator: ",").dropFirst().contains { selectors.contains(String($0)) } ? flag : nil
        }
    }

    /// What a run tells the user about one such flag in `owner`'s `setting`.
    static func note(_ owner: String, flag: String, setting: String) -> String {
        """
        \(owner) sets \(flag) in \(setting): ld64 was removed in Xcode 27 and the option is \
        no longer supported, so the link fails. Remove it from the project.
        """
    }
}
