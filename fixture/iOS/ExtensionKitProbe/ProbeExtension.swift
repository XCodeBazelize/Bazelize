import ExtensionFoundation
import Foundation

// MARK: - ProbeConfiguration

/// Refuses every connection: the fixture checks where the extension lands,
/// not what it serves.
struct ProbeConfiguration: AppExtensionConfiguration {
    func accept(connection _: NSXPCConnection) -> Bool {
        false
    }
}

// MARK: - ProbeExtension

@main
struct ProbeExtension: AppExtension {
    var configuration: ProbeConfiguration {
        ProbeConfiguration()
    }

    init() { }
}
