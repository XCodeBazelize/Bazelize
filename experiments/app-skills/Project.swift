import ProjectDescription

/// Two iOS apps that differ only in App Skills: `SkillsApp` ships a
/// `Skills.skillsbundle`, `ControlApp` does not. Both declare a real AppIntent
/// in the app's own sources and copy one ordinary resource.
func app(_ name: String, resources: ResourceFileElements) -> Target {
    .target(
        name: name,
        destinations: .iOS,
        product: .app,
        bundleId: "com.bazel.AppSkills.\(name)",
        deploymentTargets: .iOS("18.0"),
        infoPlist: .extendingDefault(with: [:]),
        sources: ["\(name)/Sources/**"],
        resources: resources,
        settings: .settings(base: ["SWIFT_VERSION": "6.0"]))
}

let project = Project(
    name: "AppSkills",
    options: .options(automaticSchemesOptions: .enabled()),
    targets: [
        app("SkillsApp", resources: [
            "SkillsApp/Resources/Greeting.txt",
            .folderReference(path: "SkillsApp/Resources/Skills.skillsbundle"),
        ]),
        app("ControlApp", resources: ["ControlApp/Resources/Greeting.txt"]),
    ])
