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

### D7. Undecided: per-platform rule factories

Within a platform some factories are identical (`ios_framework` and
`ios_static_framework`); across platforms the attribute lists differ, as
rules_apple's rules do (`tvos_static_framework` has no `families`, `hdrs`,
`strings`; `ios_application` takes 19 parameters, `tvos_application` 10). Whether
an attribute is missing by design or by omission is not visible from the code.

## E. Bazel currency

### E5. To try: `--file_write_strategy=remote`

New in Bazel 9.4.0rc1: file-write action outputs stay in the remote or disk
cache when building without the bytes. The flag does not exist before 9.4, where
it fails every command. Revisit once 9.4 is released and adopted through E1's
process: write it automatically with a remote cache, offer it as a cache option,
or leave it to `user.bazelrc`.
