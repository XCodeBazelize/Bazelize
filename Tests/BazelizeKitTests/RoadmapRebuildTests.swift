import BasicContainers
import Foundation
import PathKit
import Testing
import Util
import Xcode
@testable import BazelizeKit

/// `Targets/` is rebuilt on every run; what the previous run left there must
/// either go or stop the run.
struct RoadmapRebuildTests {
    @Test
    func aFirstRunCreatesTargets() throws {
        let fixture = Fixture()
        defer { fixture.cleanUp() }

        _ = try Bazel.Roadmap(output: fixture.output).prepare(project: fixture.project())

        #expect(fixture.targets.isDirectory)
    }

    @Test
    func aRerunRemovesATargetThatLeftTheProject() throws {
        let fixture = Fixture()
        defer { fixture.cleanUp() }
        try fixture.staleTarget.mkpath()
        try fixture.staleBuild.write("stale")

        _ = try Bazel.Roadmap(output: fixture.output).prepare(project: fixture.project())

        #expect(fixture.targets.isDirectory)
        #expect(!fixture.staleTarget.exists)
    }

    @Test
    func aTargetsDirectoryThatCannotBeRemovedStopsTheRun() throws {
        let fixture = Fixture()
        defer { fixture.cleanUp() }
        try fixture.staleTarget.mkpath()
        try fixture.staleBuild.write("stale")
        try fixture.setStaleTargetWritable(false)

        let error = #expect(throws: PathRemovalError.self) {
            _ = try Bazel.Roadmap(output: fixture.output).prepare(project: fixture.project())
        }

        #expect(error?.path == fixture.targets)
        #expect(error?.description.contains(fixture.targets.string) == true)
        #expect(fixture.staleBuild.exists)
    }

    @Test
    func removingNothingSucceedsAndADanglingLinkIsRemoved() throws {
        let fixture = Fixture()
        defer { fixture.cleanUp() }
        try fixture.output.mkpath()
        try fixture.danglingLink.symlink(fixture.root + "missing")

        try fixture.targets.removeIfPresent()
        try fixture.danglingLink.removeIfPresent()

        #expect(!fixture.danglingLink.isSymlink)
    }

    private struct Fixture {
        let root = Path(NSTemporaryDirectory()) + UUID().uuidString

        var output: Path { root + "out" }
        var targets: Path { output + "Targets" }
        var staleTarget: Path { targets + "Gone" }
        var staleBuild: Path { staleTarget + "BUILD" }
        var danglingLink: Path { output + "dangling" }

        func project() -> Xcode.Project {
            Xcode.Project(
                name: "Example",
                workspacePath: root.string,
                projectPath: (root + "Example.xcodeproj").string,
                preferConfig: nil,
                configs: [:],
                packages: .init(remote: [], local: []),
                targets: UniqueArray<Xcode.Target>())
        }

        func setStaleTargetWritable(_ writable: Bool) throws {
            try FileManager.default.setAttributes(
                [.posixPermissions: writable ? 0o755 : 0o555],
                ofItemAtPath: staleTarget.string)
        }

        func cleanUp() {
            if staleTarget.exists { try? setStaleTargetWritable(true) }
            try? root.delete()
        }
    }
}
