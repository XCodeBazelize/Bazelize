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
"undecided" has no agreed direction yet, and therefore no issue.

## A. Generator behaviour

### A10. Undecided: a Run Script build phase is dropped without a word

The loader reads `shellScript`, `inputPaths`, `outputPaths`, and
`inputFileListPaths` (`Sources/Xcode/Model/Phase/Xcode+BuildPhase.swift:13-15`,
`Sources/XcodeLoader/Xcode+TargetLoader.swift:495-497`), but no generator reads
them; the only consumer of `buildPhases` is the Copy Files filter
(`Codegen+CopyFiles.swift:122`). SwiftLint, SwiftGen, R.swift, and
Crashlytics-style phases vanish, and the build may still succeed with the
wrong output.

Options under discussion: name every untranslated phase at the end of the run;
also translate a phase that declares its outputs into a `genrule`; or record it
as a known limitation only.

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

### A13. NetNewsWire stops in a SwiftPM header mirror — #232

The lane note in `.github/workflows/compatibility.yml` ("generates no
application rule") no longer holds: `master` generates both application rules.
The build fails in `RSDatabase`, whose public header imports `"../FMDatabase.h"`
while `SwiftPM+Clang.swift:212-289` mirrors only `include/`. Any SwiftPM clang
target whose public header leaves `include/` fails the same way. Investigation:
#227.

### A14. CotEditor bundles SwiftPM resources twice — #234

The two compile errors named in the lane note do not reproduce. The build fails
in bundling (`Cannot place two files at the same location
'CotEditor.app/Contents/Resources/Contents/Info.plist'`): a library reached by a
SwiftPM `executableTarget` gets a runfiles copy of its resource bundle in
`data` (`SwiftPM+Generator+ResourceReach.swift:25-45`), and rules_apple flattens
it into every app that links the library. Investigation: #224.

### A15. App Intents metadata is not generated — #240

Nothing in `Sources` passes rules_apple's `app_intents`, so an app with
`AppIntent` types ships without `Metadata.appintents`; IceCubesApp and Maccy are
affected. rules_apple fails on a module that does not link AppIntents and accepts
one module only, so Xcode's "every Swift target" rule cannot be copied.

Decided: pass a target's own module when its sources `import AppIntents`, honour
`LM_SKIP_METADATA_EXTRACTION`, and name targets whose intents live in a
dependency library as a known limitation.

### A16. `MODULE.bazel` declares the module `example` — #226

Draft pull request #228 drops the `module()` call. It stays a draft until
rules_apple ships the visionOS constraint fix in A11 and the change is verified
again on that release.

## C. Process

### C6. Pinned module versions are refreshed by hand

`make update-repo-enums` writes `Generated/` (ignored by Git), and only
`make replace` copies it into `Sources/BazelizeKit/BazelDep/`; nothing notices
when the two drift, and they have (see E1).

Decided: versions stay upgraded by hand, with the release notes read at that
point. The generator writes into `Sources/BazelizeKit/BazelDep/` directly and
`make replace` goes. A local command (`make check-deps`) prints, in colour, each
module's pinned and latest stable version, and `Self-review` in `AGENTS.md`
runs it when the last check is more than a week old. Undecided: where the
release dates and the last-check date are recorded. Builds on D8.

## D. Code organisation

### D2. Rebuilding generator-owned directories swallows errors — #229

Pull request #230.

### D3. A failing SDK lookup is treated as "no SDK frameworks" — #231

Pull request #233.

### D4. Undecided: deployment versions are resolved in several places

Bundle rules read each target's own setting; `config.bazelrc` takes the highest
version among targets (`Bazel+BazelRC.swift:61-82`); SwiftPM takes the lowest and
otherwise asks the SDK through `vtool` on `XCTest`
(`SwiftPM+DeploymentLoader.swift:106-131`); a package without `platforms:`
uses a hard-coded table (`Sources/SwiftPM/SwiftPM+Deployment.swift:35-44`); asset
symbols fall back to their own literals (`Codegen+AssetSymbols.swift:65-68`).

Agreed: one resolver answers every caller, with the order "a value the user
supplies, then the Xcode project's setting, then the SDK"; the SDK's value is
read from `SDKSettings.plist` (`SupportedTargets.<sdk>.MinimumDeploymentTarget`),
replacing the hard-coded table. Generated workspaces may be built with an older
Xcode than the one that generated them, so a value written into them must hold
there too.

Undecided: how the user supplies a value. Bazel's own `--ios_minimum_os` (in
`user.bazelrc` or on the command line) only reaches a library built on its own;
a bundle rule's `minimum_os_version` replaces it through rules_apple's transition
(`apple/internal/transition_support.bzl:434-454`, `:546-551`). Also undecided:
the SDK's minimum or default version when the project sets none, and whether a
user value overrides every target or only raises lower ones.

### D5. `Commands.xcrun` runs two different `xcrun`s — #241

`Commands+Xcrun.swift:12` uses `/usr/bin/xcrun`; `:17` and `:22` resolve `xcrun`
through `PATH`. Decided: absolute path everywhere, as `xcodebuild` already is.

### D6. `SwiftPM+Manifest.swift` owns two concerns — #242

The model (`:15-1055`) shares the file with the tolerant decoder (`:1056-1316`).
Decided: move the decoder to `Sources/SwiftPM/SwiftPM+Tolerant.swift` in the same
target, unchanged. The `SwiftPM` target already holds only models and stays one
target.

### D7. Undecided: per-platform rule factories

Within a platform some factories are identical (`ios_framework` and
`ios_static_framework`); across platforms the attribute lists differ, as
rules_apple's rules do (`tvos_static_framework` has no `families`, `hdrs`,
`strings`; `ios_application` takes 19 parameters, `tvos_application` 10). Whether
an attribute is missing by design or by omission is not visible from the code.

### D8. The GitHub clients in `RepoEnumCore` are duplicated — #243

`GitHubTagClient` (`RepoEnumCore.swift:346`) and `GitHubReleaseClient` (`:422`)
repeat headers, the `GITHUB_TOKEN` lookup, error mapping, pagination, and a
force-unwrapped URL. Decided: one shared paged request, before C6.

### D9. A static prebuilt framework is imported as dynamic — #244

`Bazel+PrebuiltBUILD.swift` chooses `apple_dynamic_framework_import` and
`apple_dynamic_xcframework_import` by extension alone, while the SwiftPM side
reads the Mach-O header (`SwiftPM+Binary.swift:205-250`). Decided: share that
check, and emit `apple_static_framework_import` and
`apple_static_xcframework_import` for static binaries.

### D10. `Roadmap` names the output layout — #245

`Bazel.Roadmap` builds the tree `docs/Roadmap.md` describes. Decided: rename it,
its helpers, and the documents to `Layout`, after #230.

## E. Bazel currency

### E1. Pinned versions trail the latest stable releases — #246

Latest stable on 2026-12-15:

| Module | Pinned | Latest |
|---|---|---|
| Bazel | 9.2.0 | 9.3.3 |
| rules_apple | 5.4.0 | 5.5.0 |
| rules_swift | 4.2.2 | 4.4.0 |
| apple_support | 2.12.0 | 2.13.0 |
| rules_cc | 0.2.28 | 0.2.30 |
| rules_shell | 0.8.0 | 0.10.0 |
| buildifier | 10.1.0 | 10.3.0 |

Bazel 9.4.0 is a release candidate and is not adopted.

### E2. Cache flags do not reach `query` and `mod` — #247

`cache.bazelrc` writes its flags under `build`
(`BazelizeConfiguration+Cache.swift:50,54`). `fetch` and `info` inherit `build`
options; `query` and `mod` do not, and fetch into Bazel's default repository
cache. Decided: write them under `common`.

### E3. `--mode=` as an alias for the build mode — #248

Bazel 9's `MODULE.bazel` `flag_alias()` lets `--mode=Debug` stand for
`--//:mode=Debug` (`Bazel+RootBuild.swift`, `Bazel+BazelRC.swift:35`). Decided:
emit it beside the existing `--config=<name>` form.

### E4. Regeneration overwrites `.bazelignore` — #249

`Plugin+SwiftPM.swift:268-271` writes `.build` through `Kit.swift:313-316`,
replacing the whole file, so entries a user added disappear. Decided: keep
existing lines and ensure `.build` once, as `.bazelrc` does, and name the file's
owner in `AGENTS.md`. `REPO.bazel` `ignore_directories()` is not adopted.

### E5. To try: `--file_write_strategy=remote`

New in Bazel 9.4.0rc1: file-write action outputs stay in the remote or disk
cache when building without the bytes. The flag does not exist before 9.4, where
it fails every command. Revisit once 9.4 is released and adopted through E1's
process: write it automatically with a remote cache, offer it as a cache option,
or leave it to `user.bazelrc`.
