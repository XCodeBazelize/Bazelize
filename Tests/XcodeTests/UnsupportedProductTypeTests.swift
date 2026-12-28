import Foundation
import PathKit
import Testing
import Xcode
import XcodeLoader
@testable import BazelizeKit

/// What a project holding a product type bazelize deliberately does not convert
/// says, whichever way Xcode stored the project.
struct UnsupportedProductTypeTests {
    enum Format: CaseIterable {
        /// `project.pbxproj`, the property list every Xcode writes.
        case pbxproj
        /// `project.xcproj`, the JSON Xcode 27 can write instead.
        case xcproj
    }

    struct Scenario: CustomTestStringConvertible {
        enum Kind { case kernelExtension, instrumentsPackage }

        let format: Format
        let productType: String
        let kind: Kind
        let hasSources: Bool

        var testDescription: String { "\(format) \(productType) \(hasSources ? "with" : "without") sources" }
    }

    static let types: [(String, Scenario.Kind)] = [
        ("com.apple.product-type.kernel-extension", .kernelExtension),
        ("com.apple.product-type.kernel-extension.iokit", .kernelExtension),
        ("com.apple.product-type.instruments-package", .instrumentsPackage),
    ]

    static let scenarios: [Scenario] = Format.allCases.flatMap { format in
        types.flatMap { type, kind in
            [true, false].map { Scenario(format: format, productType: type, kind: kind, hasSources: $0) }
        }
    }

    @Test(arguments: scenarios)
    func loadingStopsNamingTheTargetAndItsType(_ scenario: Scenario) async throws {
        let root = try fixture(scenario)
        defer { try? root.delete() }

        let error = await #expect(throws: Xcode.UnsupportedProductType.self) {
            _ = try await Xcode.Project.load(path: root + "Probe.xcodeproj", preferConfig: "Debug")
        }

        try Self.expectDiagnostic(#require(error), for: scenario)
    }

    @Test(arguments: scenarios)
    func generationStopsWithTheSameDiagnostic(_ scenario: Scenario) async throws {
        let root = try fixture(scenario)
        defer { try? root.delete() }

        let error = await #expect(throws: Xcode.UnsupportedProductType.self) {
            let kit = try await Kit(root + "Probe.xcodeproj", "Debug", outputPath: root + "Out")
            kit.runsBuildToolPlugins = false
            try await kit.run()
        }

        try Self.expectDiagnostic(#require(error), for: scenario)
        #expect(!(root + "Out/Targets/Probe/BUILD").exists)
    }

    private static func expectDiagnostic(_ error: Xcode.UnsupportedProductType, for scenario: Scenario) {
        let message = error.description
        #expect(error.target == "Probe")
        #expect(error.productType == scenario.productType)
        #expect(message.contains("Probe"))
        #expect(message.contains(scenario.productType))
        switch scenario.kind {
        case .kernelExtension:
            #expect(message.contains("bazelize does not currently support kernel extensions"))
            #expect(!message.contains("rules_apple"))
        case .instrumentsPackage:
            #expect(message.contains("rules_apple has no corresponding rule"))
            #expect(!message.lowercased().contains("deprecat"))
            #expect(!message.lowercased().contains("removed"))
        }
    }

    // MARK: Fixtures

    private func fixture(_ scenario: Scenario) throws -> Path {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString
        let project = root + "Probe.xcodeproj"
        try project.mkpath()
        try (root + "Probe.swift").write("let probe = 1\n")
        switch scenario.format {
        case .pbxproj:
            try (project + "project.pbxproj").write(Self.pbxproj(scenario))
        case .xcproj:
            try (project + "project.xcproj").write(Self.xcproj(scenario))
        }
        return root
    }

    private static func pbxproj(_ scenario: Scenario) -> String {
        let buildPhases = scenario.hasSources ? "(S1 /* Sources */,)" : "()"
        return """
        // !$*UTF8*$!
        {
        \tarchiveVersion = 1;
        \tclasses = {
        \t};
        \tobjectVersion = 56;
        \tobjects = {
        \t\tA1 /* Probe */ = {
        \t\t\tisa = PBXNativeTarget;
        \t\t\tbuildConfigurationList = L1 /* Build configuration list for PBXNativeTarget "Probe" */;
        \t\t\tbuildPhases = \(buildPhases);
        \t\t\tbuildRules = (
        \t\t\t);
        \t\t\tdependencies = (
        \t\t\t);
        \t\t\tname = Probe;
        \t\t\tproductName = Probe;
        \t\t\tproductType = "\(scenario.productType)";
        \t\t};
        \t\tS1 /* Sources */ = {
        \t\t\tisa = PBXSourcesBuildPhase;
        \t\t\tbuildActionMask = 2147483647;
        \t\t\tfiles = (
        \t\t\t\tB1 /* Probe.swift in Sources */,
        \t\t\t);
        \t\t\trunOnlyForDeploymentPostprocessing = 0;
        \t\t};
        \t\tB1 /* Probe.swift in Sources */ = {
        \t\t\tisa = PBXBuildFile;
        \t\t\tfileRef = F1 /* Probe.swift */;
        \t\t};
        \t\tF1 /* Probe.swift */ = {
        \t\t\tisa = PBXFileReference;
        \t\t\tlastKnownFileType = sourcecode.swift;
        \t\t\tpath = Probe.swift;
        \t\t\tsourceTree = "<group>";
        \t\t};
        \t\tG1 = {
        \t\t\tisa = PBXGroup;
        \t\t\tchildren = (
        \t\t\t\tF1 /* Probe.swift */,
        \t\t\t);
        \t\t\tsourceTree = "<group>";
        \t\t};
        \t\tP1 /* Project object */ = {
        \t\t\tisa = PBXProject;
        \t\t\tbuildConfigurationList = L0 /* Build configuration list for PBXProject "Probe" */;
        \t\t\tcompatibilityVersion = "Xcode 14.0";
        \t\t\tmainGroup = G1;
        \t\t\tprojectDirPath = "";
        \t\t\tprojectRoot = "";
        \t\t\ttargets = (
        \t\t\t\tA1 /* Probe */,
        \t\t\t);
        \t\t};
        \t\tD0 /* Debug */ = {
        \t\t\tisa = XCBuildConfiguration;
        \t\t\tbuildSettings = {
        \t\t\t\tSDKROOT = macosx;
        \t\t\t};
        \t\t\tname = Debug;
        \t\t};
        \t\tD1 /* Debug */ = {
        \t\t\tisa = XCBuildConfiguration;
        \t\t\tbuildSettings = {
        \t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
        \t\t\t};
        \t\t\tname = Debug;
        \t\t};
        \t\tL0 /* Build configuration list for PBXProject "Probe" */ = {
        \t\t\tisa = XCConfigurationList;
        \t\t\tbuildConfigurations = (
        \t\t\t\tD0 /* Debug */,
        \t\t\t);
        \t\t\tdefaultConfigurationName = Debug;
        \t\t};
        \t\tL1 /* Build configuration list for PBXNativeTarget "Probe" */ = {
        \t\t\tisa = XCConfigurationList;
        \t\t\tbuildConfigurations = (
        \t\t\t\tD1 /* Debug */,
        \t\t\t);
        \t\t\tdefaultConfigurationName = Debug;
        \t\t};
        \t};
        \trootObject = P1 /* Project object */;
        }
        """
    }

    private static func xcproj(_ scenario: Scenario) throws -> Data {
        let files: [[String: Any]] = scenario.hasSources
            ? [["path": "Probe.swift", "target-membership": ["Probe/compile-sources"]]]
            : []
        let json: [String: Any] = [
            "default-configuration": "Debug", "configurations": ["Debug"],
            "localizations": ["development": "en", "supported": ["en"]],
            "packages": [],
            "files": files,
            "targets": [[
                "name": "Probe",
                "id": String(format: "%024X", 100),
                /// As Xcode writes it: without the `com.apple.product-type.` prefix.
                "product-type": scenario.productType.replacingOccurrences(of: "com.apple.product-type.", with: ""),
                "build-phases": ["compile-sources"],
                "dependencies": [],
                "build-settings": [:],
            ] as [String: Any]],
            "build-settings": ["SDKROOT": "macosx"],
        ]
        return try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
    }
}
