import BazelRules
import Starlark
import Xcode

extension Target {
    /// Whether a multiplatform target also builds for visionOS
    /// (`SUPPORTED_PLATFORMS` lists `xros`) and sets a visionOS deployment target.
    var supportsVisionOS: Bool {
        platformSDK != .visionOS
            && (prefer(\.platform.supportedPlatforms)?.contains(.visionOS) ?? false)
            && prefer(\.platform.visionOS) != nil
    }

    /// `<name>_visionos`: the application built the way a multiplatform target
    /// builds for visionOS, next to the iOS rule.
    ///
    /// It is a `visionos_application` over the target's own library, so it has
    /// the sources and resources the iOS rule has; what it leaves out is what
    /// rules_apple only embeds in an iOS bundle, since a visionOS bundle takes
    /// no iOS extension or framework.
    func generateVisionApplication(_ builder: CodeBuilder, _ kit: Kit) {
        guard supportsVisionOS else { return }

        let embedded = embeddedExtensions(project: kit.project) + embeddedFrameworks(project: kit.project)
        if !embedded.isEmpty {
            kit.note("""
            \(name)_visionos leaves out what \(name) embeds (\(embedded.count) extension or framework \
            products): rules_apple embeds an iOS framework or extension only in an iOS bundle.
            """)
        }
        buildVision(builder, kit, name: "\(name)_visionos")
    }
}
