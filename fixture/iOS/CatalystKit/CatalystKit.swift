import Foundation

public enum CatalystKit {
    /// What the compiler was told this code is built for: the one thing a
    /// Catalyst build has to change, and an iOS build has to leave alone.
    public static var environment: String {
        #if targetEnvironment(macCatalyst)
        return "Mac Catalyst"
        #elseif os(iOS)
        return "iOS"
        #else
        return "other"
        #endif
    }
}
