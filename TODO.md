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

### E6. README lists stale dependency pins — [#270](https://github.com/XCodeBazelize/Bazelize/issues/270)

The README's current-version paragraph still names rules_swift 4.4.0 and
apple_support 2.13.0, while the generated catalogs and `docs/Versions.md` pin
4.5.0 and 2.14.0. Link the README to the existing version record so catalog
updates do not require maintaining a second list; preserve release-specific
explanations as historical feature notes.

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

