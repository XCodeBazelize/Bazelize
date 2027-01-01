import Xcode

extension Target {
    /// `generate_linkmap` for the rule that links the target's binary: `True`
    /// when the selected configuration sets `LD_GENERATE_MAP_FILE = YES`,
    /// otherwise left out. The attribute defaults to `False`, and
    /// `--objc_generate_linkmap` turns link maps on for every rule either way.
    var generateLinkmap: Bool? {
        selectedSettings.generatesLinkMap ? true : nil
    }

    /// Names a link map request the workspace cannot honour the way Xcode
    /// does: a product no rules_apple rule links a binary for with
    /// `generate_linkmap`, or a custom `LD_MAP_FILE_PATH` Bazel does not write
    /// to.
    func noteLinkMap(_ kit: Kit) {
        guard generateLinkmap == true else { return }

        if let reason = linkMapUnsupportedReason {
            kit.note("""
            \(name) sets LD_GENERATE_MAP_FILE = YES, which is not translated: \(reason)
            """)
        } else if let path = selectedSettings.customLinkMapPath {
            kit.note("""
            \(name) sets LD_MAP_FILE_PATH = \(path); Bazel writes the link map under bazel-bin instead. \
            Build it with `bazel build //Targets/\(name):all --output_groups=linkmaps`.
            """)
        }
    }

    /// Why the rule written for the product takes no `generate_linkmap`, or
    /// `nil` when it does.
    private var linkMapUnsupportedReason: String? {
        if productType == .staticLibrary || isStaticFramework {
            return "an archive is not linked on its own; its objects are mapped in the binary that links them."
        }
        switch productType {
        case .unitTestBundle, .uiTestBundle:
            return """
            rules_apple's test rules do not forward generate_linkmap \
            (https://github.com/XCodeBazelize/Bazelize/issues/312). \
            `--objc_generate_linkmap` writes link maps for every linked binary.
            """
        case .messagesApplication, .watch2App, .watch2AppContainer, .stickerPack:
            return "the product has no code of its own to link."
        default:
            return nil
        }
    }
}
