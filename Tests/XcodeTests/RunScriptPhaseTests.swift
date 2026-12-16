import Foundation
import PathKit
import Testing
@testable import BazelizeKit

struct RunScriptPhaseTests {
    @Test(arguments: [false, true])
    func omittedPhasesAreNamedAndNeverExecuted(hasScripts: Bool) async throws {
        let fixture = Fixture()
        defer { try? fixture.root.delete() }
        try fixture.write(hasScripts: hasScripts)
        let kit = try await Kit(fixture.project, "Debug", outputPath: fixture.output)
        kit.runsBuildToolPlugins = false
        try await kit.run()

        if hasScripts {
            #expect(kit.projectTips.count == 4)
            for (target, phase) in [
                ("App", "Generate Version"), ("App", "Check Artifacts"),
                ("App", "ShellScript"), ("Helper", "Generate Version"),
            ] {
                #expect(kit.projectTips.contains {
                    $0.contains(#"\#(target) has Run Script phase "\#(phase)""#)
                        && $0.contains("https://github.com/XCodeBazelize/Bazelize#run-script-build-phases")
                })
            }
        } else {
            #expect(kit.projectTips.isEmpty)
        }
        #expect(!fixture.marker.exists)
        #expect(fixture.appBuild.isFile)
        #expect(fixture.helperBuild.isFile)
    }

    private struct Fixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString

        var project: Path { root + "Probe.xcodeproj" }
        var projectFile: Path { project + "project.xcproj" }
        var source: Path { root + "Sources/main.c" }
        var output: Path { root + "Output" }
        var marker: Path { root + "script-ran" }
        var appBuild: Path { output + "Targets/App/BUILD" }
        var helperBuild: Path { output + "Targets/Helper/BUILD" }

        func write(hasScripts: Bool) throws {
            try project.mkpath()
            try source.parent().mkpath()
            try source.write("int main(void) { return 0; }")
            let script: [String: Any] = [
                "kind": "script", "shell": "/bin/sh",
                "script": #"touch '\#(marker.string)'; exit 97"#,
            ]
            var appPhases: [Any] = ["compile-sources"]
            var helperPhases: [Any] = ["compile-sources"]
            if hasScripts {
                appPhases += [
                    script.merging(["name": "Generate Version"], uniquingKeysWith: { _, value in value }),
                    script.merging(["name": "Check Artifacts"], uniquingKeysWith: { _, value in value }),
                    script,
                ]
                helperPhases.append(
                    script.merging(["name": "Generate Version"], uniquingKeysWith: { _, value in value }))
            }
            let json: [String: Any] = [
                "default-configuration": "Debug", "configurations": ["Debug"],
                "localizations": ["development": "en", "supported": ["en"]],
                "packages": [],
                "files": [
                    ["kind": "folder", "path": "Sources", "target-membership": ["App", "Helper"]],
                    ["kind": "group", "name": "Products", "children": [
                        [
                            "path": "<PRODUCTS>/App.app",
                            "type": "wrapper.application",
                            "id": "000000000000000000000120",
                        ],
                        [
                            "path": "<PRODUCTS>/Helper.app",
                            "type": "wrapper.application",
                            "id": "000000000000000000000121",
                        ],
                    ]],
                ],
                "targets": [
                    [
                        "name": "App",
                        "id": "000000000000000100000000",
                        "product": "Products/App.app",
                        "product-type": "application",
                        "build-phases": appPhases,
                    ],
                    [
                        "name": "Helper",
                        "id": "000000000000000100000001",
                        "product": "Products/Helper.app",
                        "product-type": "application",
                        "build-phases": helperPhases,
                    ],
                ],
                "build-settings": ["SDKROOT": "macosx", "MACOSX_DEPLOYMENT_TARGET": "13.0"],
            ]
            try projectFile.write(JSONSerialization.data(withJSONObject: json))
        }
    }
}
