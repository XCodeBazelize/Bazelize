# TODO

中文版：[TODO.zh-Hant.md](TODO.zh-Hant.md)

Outstanding work for bazelize, on both the Xcode and the SwiftPM side. Supported
package shapes, fixture coverage, and known limitations are documented in
[SwiftPM](docs/SPM.md) and the [fixture guide](spm/README.md); the real-app lane
is described in [Compatibility](docs/Compatibility_ZH.md).

Ordered by what a user would hit first. Finished items, and ones decided against
or left to the user, are removed; their record is in git history and the issues.
Item numbers are identifiers other documents and issues cite, so none is
renumbered or reused, and gaps are expected. An item marked "to try" is an
experiment: the pull request that settles it removes the item. An item marked
"undecided" has no agreed direction yet, and therefore no issue. An item marked
"low priority" is recorded so it is not lost; it is picked up after the other
items.

Changes upstream has announced but not made, which would move the baselines
Bazelize is compared against, are in [Upstream](docs/Upstream.md); they are not
work until they happen.

## A. Generator behaviour

### A11. visionOS targets stop generation — #225

The Xcode `SDK` enum has no `xros`, so a visionOS target throws
`UnsupportedTarget.applicationPlatform` (`Codegen+Application.swift:19-20`), and
`Rules+Apple+VisionOS.swift` wraps only `visionos_unit_test`.

Decided: generate `visionos_application` and visionOS unit and UI tests,
including a `<name>_visionos` variant for multiplatform targets whose
`SUPPORTED_PLATFORMS` include `xros`; write `build --minimum_os_version` for
visionOS the way the other platforms get theirs, after checking it does not
change other platforms' compiles (Bazel has no `--visionos_minimum_os`).

Waiting on rules_apple: its visionOS framework rules lack
`platform_constraint_attrs()` (only `visionos_application` has it in 5.4.0, 5.5.0
and `master`), and `visionos_extension` exists only behind the `.bzl` visibility
of `apple/internal/visionos_rules.bzl`. Until rules_apple fixes both, a visionOS
framework or app extension fails generation with an error giving that reason.

### A12. Several Xcode product types stop generation — #239

`Codegen+Target.swift:95` throws for every product type without a case, and
Xcode 27.2's specs list more types than `Xcode+ProductType.swift` knows.
`app-extension.intents-service` is not a gap: Xcode uses it for watchOS only, and
an iOS Intents extension is an ordinary `app-extension`.

Decided: list every product type and classify it in code — buildable through
rules_apple (one child pull request per type), not supported by rules_apple yet,
deprecated with Xcode's reason, or internal to Swift Build. `watchkit2-extension`
stays supported with a deprecation note at the end of the run.

### A17. Xcode toolchain variables remain in linker flags — [#273](https://github.com/XCodeBazelize/Bazelize/issues/273)

`OTHER_LDFLAGS` can reach the generated rule as
`-L$$(DT_TOOLCHAIN_DIR)/usr/lib/swift/macosx`. The static prebuilt fixture builds
and prints `42`, but ld warns that the literal search path does not exist.
Resolve supported build-setting and toolchain references before Bazel escaping,
preserve literal dollar signs in symbols, and report references that remain
unresolved. The issue records the runnable acceptance criteria.

### A18. Per-configuration build settings are collapsed to one value — [#275](https://github.com/XCodeBazelize/Bazelize/issues/275)

A setting such as `OTHER_CFLAGS[config=Debug]` and `[config=Release]` reaches the
generated rule as a single value, and no generated target selects on
`//:Debug` or `//:Release`. `--mode`, `--config` and `--//:mode` all set
`//:mode`, but none changes compiler or linker input. Emit differing values as
`select()` over the configuration settings; the issue records the runnable
acceptance criteria.

### A21. A build setting's `$(inherited)` drops the values below it — [#301](https://github.com/XCodeBazelize/Bazelize/issues/301)

Xcode replaces `$(inherited)` with the same setting's value one level down
(target xcconfig, target, project xcconfig, project, defaults).
`BuildSettings.merged(with:)` and `ConfigListLoader.resolvedSettings` replace the
whole value instead, and `BuildSettings.words` then drops the marker, so a
target that writes `HEADER_SEARCH_PATHS = $(inherited) Vendor` silently loses
the project's entries. Every list setting is affected, `MTL_*` included. Merge
the lower level's value in place of the marker; the issue records the runnable
acceptance criteria.

### A23. An app with a `Skills.skillsbundle` fails `bazel build` — [#310](https://github.com/XCodeBazelize/Bazelize/issues/310)

Bazelize emits an Xcode skills bundle as a folder reference in
`structured_resources`, and rules_apple 5.5.0 rejects any raw `.skillsbundle`
resource during analysis; generation itself prints nothing. The
[App Skills experiment](experiments/app-skills/README.md) shows that
`apple_skills_bundle` over the bundle's `Skills/*/SKILL.md`, in the
`aspect_hints` of the app's App Intents library, gives the same compiled
`Skills.skillsc` as Xcode 27.3 for one iOS Simulator app. Support means taking
the bundle out of the resources, attaching it to a library that carries an App
Intents hint (naming at the end of the run a target whose library gets none
under E7), and gating it to Xcode 27.3 or later on iOS, macOS and visionOS.
Whether to support it is not decided.

### A19. Low priority: an `.xcworkspace` is not an accepted input — [#282](https://github.com/XCodeBazelize/Bazelize/issues/282)

`--input` takes one `.xcodeproj` or one Swift package. The only workspace path
`Sources` reads is the `Package.resolved` inside an `.xcodeproj`
(`Plugin+SwiftPM.swift:191,201`), so an app whose projects are grouped in a
workspace, with targets in one project depending on targets in another, cannot
be converted in one run. Read the projects `contents.xcworkspacedata` lists,
load each, and generate one workspace where cross-project dependencies resolve
to labels; the issue records the runnable acceptance criteria.

### A20. Low priority, undecided: derive the root module name from the project

Since #228 dropped `module(name = "example")`, the root module is `<root>`. A
name could come from the `.xcodeproj` name (an `.xcworkspace` name once A19
lands) or `Package(name:)`, converted to Bazel's module-name rules (lowercase,
legal characters, starting with a letter), left out when it collides with a
`bazel_dep`, and written without a version; or `bazelize.yaml` could let the
user name it. Only `bazel mod graph` shows the name today, so nothing is done
until something needs it.

### A22. Low priority: Clang module names must be unique under Xcode 27 — [#288](https://github.com/XCodeBazelize/Bazelize/issues/288)

Xcode 27's Swift dependency scanner may fail when two module maps visible to one
scan declare the same Clang module; earlier scanners tolerated it ([Xcode 27
release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes),
Swift Compiler, 136303612). No input Bazelize converts is known to hit it. Two
places could: the `xcodebuild` side of the compatibility lane and CompareBundles,
and the module maps Bazelize writes itself (the SwiftPM Clang header mirror,
`systemLibrary` targets, `Prebuilt/`), where whether rules_swift goes through the
same scanner is not verified. It is handled once an input hits it; the issue
records the direction and the runnable acceptance criteria.

## D. Code organisation

### D2. Rebuilding generator-owned directories swallows errors — #229

Pull request #230.

### D3. A failing SDK lookup is treated as "no SDK frameworks" — #231

Pull request #233.

## E. Bazel currency

### E5. To try: `--file_write_strategy=remote`

New in Bazel 9.4.0rc1: file-write action outputs stay in the remote or disk
cache when building without the bytes. The flag does not exist before 9.4, where
it fails every command. Revisit once 9.4 is released and adopted through E1's
process: write it automatically with a remote cache, offer it as a cache option,
or leave it to `user.bazelrc`.

### E7. Waiting on rules_apple: App Intents hints follow declarations, not imports — [#240](https://github.com/XCodeBazelize/Bazelize/issues/240)

rules_apple 5.5.0 fails a bundle whose hinted graph declares no intent: the
metadata processor writes nothing (`skipping writing output`) and the wrapper
then sorts a `version.json` that does not exist. It also fails an app whose only
intents belong to a framework it embeds. So Bazelize hints only libraries whose
syntax declares an intent, and leaves a graph without hints where rules_apple
would reject it, naming it at the end of the run. A base protocol visible only
in another module (a prebuilt binary, a module outside the SDK interface) leaves
its conformances without metadata. Once a rules_apple release accepts a graph
without intents, relax this to "a library that imports AppIntents carries a
hint".

