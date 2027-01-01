# Bazelize

Bazelize generates Bazel workspaces from Xcode projects and Swift packages.

---

## Install

```sh
mint install XCodeBazelize/Bazelize
```

Bazelize runs on macOS 27 or later and builds with Swift 6.4 or later
(the Xcode 27 generation). SwiftPM builds use that toolchain's default `swiftbuild`.
Its JSON is read and written with
[swift-serialization](https://github.com/swiftlang/swift-serialization), which
sets the macOS 27 floor.

To build from a checkout instead, `make install` copies the release binary to
`$(PREFIX)/bin`, which is `~/.local/bin` unless you pass `PREFIX`; that directory has
to be on your `PATH`. The Makefile itself never calls `sudo`:

```sh
make install                          # ~/.local/bin/bazelize
sudo make install PREFIX=/usr/local   # /usr/local/bin/bazelize
```

## Usage

```sh
bazelize --input YOUR.xcodeproj --output App
```

The `.xcodeproj` input can contain either the traditional `project.pbxproj` or
Xcode 27.2's JSON-based `project.xcproj`. Pass the enclosing `.xcodeproj`
directory to both `generate` and `dump`. CI builds and tests both formats,
using Xcode 27.2's native converter to prepare the JSON project.
SDK frameworks link by their framework name in either format, including
SDK-relative references whose display names Xcode's JSON converter omits.

Or a Swift package — the `Package.swift`, or the directory holding one:

```sh
bazelize --input path/to/Package.swift --output App
```

`generate` is the default subcommand, so `bazelize generate --input … --output
…` is the same command written out. `bazelize config init` creates configuration,
`bazelize dump` inspects parsed Xcode input, and `bazelize list --input App` lists
an existing generated workspace's build configurations and flags.

A package whose targets use a build tool plugin has its plugins run at the end
of generation, with the `//:plugins` target the run writes:

```sh
bazel run //:plugins
```

Bazel builds the plugins and their tools, so generation needs `bazel` on `PATH`
for that step. Run the same command again whenever a plugin or its input
changes.

SwiftPM platform conditions stay in the generated rules. Settings, ordinary
dependencies, and macro dependencies use Bazel `select` expressions keyed by
the target platform, so generating once does not bake in the generator's host
or the Xcode project's platform.

Every generated workspace also owns its Starlark commands:

```sh
bazel run //:lint
bazel run //:lint-ci
bazel run //:format
```

All three pick the buildifier pinned for the host — `uname -s` and `uname -m`,
so macOS and Linux on arm64 or x86_64 — and download it into the user cache
against its checksum. Bazelize writes generated Starlark in that buildifier's
canonical format. `//:lint` is the complete report. `//:lint-ci` enforces only
the reviewed behavior-affecting categories: `constant-glob`, `duplicated-name`,
`no-effect`, `return-value`, `uninitialized`, and `unreachable`. Formatting
differences do not fail either check; `//:format` rewrites generated `BUILD`,
`WORKSPACE`, `*.bzl`, and `*.bazel` files changed after generation.

An Xcode target whose product type is `com.apple.product-type.bundle` is
generated as a rules_apple `macos_bundle`.

For targets with `GENERATE_INFOPLIST_FILE = YES`, generated Info.plist fragments
preserve `INFOPLIST_KEY_CFBundleDisplayName`. App extensions require a non-empty
display name to install in the iOS Simulator. After changing these settings or
updating Bazelize, regenerate the workspace before running the application:

```sh
bazelize --input YOUR.xcodeproj --output App
cd App && bazel run //Targets/YourApp
```

A command plugin becomes a target named after its verb, so `swift package
hello` is:

```sh
bazel run //Packages/YourPackage:hello -- <arguments>
```

If a product already owns that name, the plugin target appends `_command`
until its label is unique.

Everything after `--` reaches the plugin the way everything after the verb
reaches it under SwiftPM. There is no sandbox to widen, so what the plugin
declared it wants to do is printed rather than refused — running the target is
the permission.

### Configuration

Generation reads `bazelize.yaml` from the directory the input lives in: beside
an `.xcodeproj`, or in the root of a Swift package. A workspace without one is
generated from the defaults.

```yaml
schema: 1

buildifier:
  version: "10.1.0"
```

`bazelize config init` writes that file. `-o` says where: a directory to put
`bazelize.yaml` in, or the path of the file itself, defaulting to the current
one. Missing directories are created, and an existing file is never
overwritten.

```sh
cd path/to/project && bazelize config init   # beside the .xcodeproj or Package.swift
bazelize config init -o path/to/project      # the same place, named
bazelize config init -o config/custom.yaml   # for --config-file below
```

Use `--config-file path/to/custom.yaml` to read a file from somewhere else. An
explicit file takes precedence over that discovery; Bazelize does not merge
them. The buildifier version must be in Bazelize's checksum catalog. Bazel and
BCR dependency pins remain generator-owned and are not configuration
properties.

Common cache settings are available as CLI options and optional YAML defaults:

```sh
bazelize --input YOUR.xcodeproj --output App \
  --disk-cache '/Users/me/Library/Caches/bazel outputs' \
  --repository-cache /Users/me/Library/Caches/bazel-downloads \
  --remote-cache https://cache.example.com --remote-upload-local-results false
```

CLI values override individual YAML cache fields. Each run replaces
`cache.bazelrc`; local paths and authentication can live in an optional,
user-owned `user.bazelrc`, imported after generated settings and preserved on
regeneration. Keep credentials out of shared configuration and version control.

See [the configuration contract and v2 candidates](docs/Configuration.md).

### Deployment targets

Generated bundle rules follow each target's deployment setting in the Xcode
project. When no version is set, Bazelize uses the installed SDK's
`SupportedTargets.<sdk>.MinimumDeploymentTarget` from `SDKSettings.plist`;
Mac Catalyst reads `SupportedTargets.iosmac` in the macOS SDK. The same resolver
supplies asset symbols and SwiftPM package defaults. `config.bazelrc` keeps the
highest target version per platform, while package compatibility uses the lowest.

Bazel's `--ios_minimum_os` and sibling flags, whether passed on the command line
or in `user.bazelrc`, affect a library built on its own. Application and other
bundle rules replace those flags with their own `minimum_os_version`. To change
an application's deployment target, change the Xcode project and generate again.
Bazelize has no deployment-version override option.

---

## Bazel

Generated workspaces pin Bazel, `rules_apple`, `rules_swift`, `apple_support`,
`rules_cc`, and the other modules they load at the versions listed in
[Versions](docs/Versions.md). `make update-repo-enums` rewrites that table
whenever a pin changes. The Apple rules use the versioned bundle layout for
macOS frameworks.

Since 4.4.0, `rules_swift` has carried
[rules_swift#2015](https://github.com/bazelbuild/rules_swift/pull/2015), which
keeps framework module maps discoverable through `-F` without adding their
`Modules/` directories to `-I`, so Objective-C consumers of generated Swift
headers can import binary frameworks such as Sparkle or SVProgressHUD. The iOS
fixture's `Mixed` target is a Swift and Objective-C framework that fails to
build without that fix.

### Project Hierarchy

Everything is written under `--output`; the input tree is not modified. A
generated workspace is self-contained — `MODULE.bazel`, not `WORKSPACE`:

```bash
App/                        # --output
├── MODULE.bazel            # the bazel_dep pins this workspace needs
├── BUILD                   # the mode flag, lint commands, //:plugins, //:xcodeproj
├── .bazelrc                # kept: user flags plus imports of the generated rc files
├── config.bazelrc          # generated: configurations and deployment floors
├── traits.bazelrc          # generated: SwiftPM trait selections
├── languages.bazelrc       # generated: one config per localization
├── cache.bazelrc           # generated: current CLI/YAML cache settings
├── user.bazelrc            # optional, kept: local overrides and authentication
├── .bazelignore            # keeps SwiftPM's .build out of the workspace
├── lint.sh, lint-ci.sh, format.sh  # the buildifier pinned for the host
├── plugins.sh, plugin-host.swift, plugin-plan.json
├── .bazelversion
├── tools/                  # `bazel list config|trait|language`, asset_symbols.bzl
├── Prebuilt/               # project-owned .framework/.a/.xcframework
├── Targets/<XcodeTarget>/  # Xcode input only
│   ├── BUILD
│   ├── Sources/            # symlinks into the original sources
│   └── Generated/          # entitlements, Info.plist, asset symbols
├── Packages/
│   ├── BUILD               # trait flags and the conditions rules select on
│   └── <Package>/          # BUILD, Sources/ symlinks, Generated/
├── Package.swift           # synthesized manifest for the input's SwiftPM dependencies
└── Package.resolved        # kept: the only source of pins
```

`Targets/` is what an Xcode input generates and `Packages/` is what its Swift
packages generate, so a package handed in directly produces the same workspace
without `Targets/`.

Generation preserves the workspace root and existing `.bazelrc` content, adding
each generated import once. `Targets/`, `Prebuilt/`, and `Packages/` are
generator-owned and rebuilt as units, so rules that leave the input graph
cannot remain part of `bazel build //...`.

Declared checkout inputs missing from disk are named in generation notes and
omitted from every generated input attribute. Resolving their nearest existing
ancestor preserves the same relative path under a real or symlinked project root.

### Per-file compiler flags

C-family sources with `COMPILER_FLAGS` are grouped by their ordered arguments in
private `objc_library` rules; the original public target still links the whole
module and owns its published headers. ARC-only overrides use `non_arc_srcs`,
including mixed Swift/Objective-C targets, so the remaining sources keep ARC.
`fixture/iOS` includes a macOS `PerFileFlags` program that checks MRC destruction,
default ARC, and a macro confined to one source at runtime.

Swift per-file flags and general C-family overrides inside mixed Swift modules
cannot be represented without changing the module. Generation names each file
and omitted flag and still produces the workspace. Compiler flags containing
unresolved build-setting references are also reported.

### Link maps

`LD_GENERATE_MAP_FILE = YES` in the configuration a run generates from (`-c`,
`Release` by default) becomes `generate_linkmap = True` on the rule that links
the target's binary: applications, App Clips, extensions, frameworks, macOS
command-line tools, dylibs, bundles and XPC services, and the Mac Catalyst and
visionOS variants of an iOS application. `NO` or no setting writes nothing, so
`--objc_generate_linkmap` still turns link maps on for every binary. Bazel
writes the map beside the binary in `bazel-bin`; ask for it with
`bazel build //Targets/App --output_groups=linkmaps`.

The generation notes name what differs from Xcode: a custom `LD_MAP_FILE_PATH`,
which Bazel does not write to, and a target whose product has no linked binary
of its own to map, such as a static library or framework, an iMessage app, or a
watchOS 2 app. Unit and UI test targets are named too: rules_apple's test rules
do not take the attribute (TODO E8, #312). A value that differs between
configurations follows the configuration of the run, not `--config` (#275).

### Run Script build phases

Bazelize does not execute or translate Xcode Run Script build phases. Generation
ends with a note naming each omitted phase and its target, including phases
without an explicit name (shown as `ShellScript`). A project without script
phases produces no such note.

Xcode scripts can depend on implicit build settings and undeclared inputs, or
modify sources and bundles in place. A Bazel action needs explicit inputs,
tools, and outputs, and each output must be connected to its consumer.

Replace deterministic file generation with a hand-written
[`genrule`](https://bazel.build/reference/be/general#genrule) in your own Bazel
package: declare inputs in `srcs`, tools in `tools`, generated files in `outs`,
and reference that rule's outputs from the consuming rule's source or resource
attributes. Run lint, formatting, or release-only steps as explicit Bazel or CI
commands instead.

Keep custom packages outside generator-owned `Targets/`, `Prebuilt/`, and
`Packages/`. Changes to generated `BUILD` files, including consumer wiring,
must be reapplied after regeneration; these files are rebuilt on each run.


### Asset symbols

`ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` makes Xcode turn
a catalog into Swift members the target compiles. No ruleset wraps `actool` for
that, so the workspace carries the rule itself in `tools/asset_symbols.bzl`. It
runs `actool` as an Apple action: the selected Xcode is part of the action's key,
so symbols are not reused across Xcode versions, and the platform comes from the
configuration the target is built in — the project's own SDK is only the
fallback for a build that carries no Apple platform constraint. CI diffs the
result against the file Xcode writes into `DerivedSources`.

### iOS product verification

The controlled `ProductProbe` app embeds its own dynamic framework and a
notification-service extension. CI compares the native Xcode and generated
Bazel Simulator app trees, including icon declarations and decoded asset
renditions, plist values, embedded products, Mach-O dependencies/exports/rpaths,
and decoded signing entitlements. Each accepted difference is an exact entry
in `bundle-differences.json`; new and stale differences fail. The validator
also damages copies by removing the extension or resource, changing the app
identifier, and corrupting an alternate icon declaration, requiring each copy
to fail for the expected reason.

CI does not launch the generated app: it runs no Simulator, so these checks
compare the products and do not observe them at runtime. The controlled app uses
explicit asset-symbol and accent-color settings so its inputs do not depend on
Xcode defaults. Both project-format lanes build this app as well.

CI runs `make fixture`, which builds the static prebuilt framework fixtures from
their C sources before Tuist generates the project. After generation,
`python3 .github/scripts/prepare-xcode-fixture.py` makes implicit empty copy-phase
destinations explicit. Xcode 27.2's native JSON converter requires that field for
the extension embed phase; the script preserves the traditional project format
and the remaining properties.

This proves the packaging of the products, not their startup. It does not launch
them, send a push notification to execute the notification service, or validate
physical-device provisioning.
The native Simulator build is unsigned; the Bazel debug app/extension carry
debugger entitlements. Those exact differences are documented rather than
treated as device-signing equivalence.

### Application icons

For iOS applications, `ASSETCATALOG_COMPILER_APPICON_NAME` selects the primary
Icon Composer `.icon` bundle or legacy `.appiconset`. Explicit alternate icon
names and `ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS=YES` select the
target's alternate icons, including bundles in synchronized folders. A legacy
set with the primary's name remains an input when supplied for older systems.

The generated workspace patches its pinned rules_apple 5.5.0 to compile mixed
Icon Composer and legacy inputs for deployment targets below 26. The actool
wrapper materializes `.icon` files inside the consuming action, because a copy
in a preceding action becomes symlinks again in the consumer's sandbox.
actool generates the primary and alternate declarations in the final Info.plist.

### App Intents

An application, an app extension or a dynamic framework whose libraries declare
App Intents carries `Metadata.appintents`, as the Xcode build does. A library
declares them when one of its types or extensions conforms to `AppIntent`,
`AppEntity`, `AppEnum`, `AppShortcutsProvider` or a protocol derived from them
(through a protocol or a typealias, in any target of the workspace), or carries
one of AppIntents' declaring macros; importing AppIntents is not enough.
The bundle's own library gets rules_apple's `app_intents_hint`, each declaring
dependency `shared_library_app_intents_hint`, and both link AppIntents.
`LM_SKIP_METADATA_EXTRACTION = YES` leaves a target without hints.

rules_apple 5.5.0 rejects some graphs: a bundle whose hinted libraries declare
no intent, and an app whose only intents belong to a framework it embeds. Such
a graph is generated without hints, so the app builds without the metadata,
and the run ends by naming it. visionOS extensions and frameworks, App Clips,
Messages bundles, static frameworks and test bundles collect no metadata in
rules_apple.

### Integration corpus

For changes matching the Swift workflow's path filters, PRs and pushes to
`master`/`main` run the Swift suite, local SwiftPM fixtures, both Xcode project
formats, and native/generated product comparisons. Documentation-only changes
outside those paths do not trigger it; `MixedLanguage` additionally requires
the selected toolchain's Swift to be 6.5 or newer and otherwise skips its fixture.
Platform host tests stay with the local fixture; one more job
compiles the visionOS Simulator and the iOS, tvOS, watchOS, and visionOS device
bundles. CI boots no Simulator: the only tests that execute are macOS ones, the
fixture's own and the SwiftPM fixtures', and the iOS test bundles of the Xcode
fixture are built, not run. Compile-only jobs do not claim runtime execution.
Mac Catalyst is built and tested on the runner itself, with no Simulator. Bazel
has no Catalyst platform (apple_support defines the constraint and no
toolchain, rules_swift has no triple for it, rules_apple no bundle rule), so a
generated rule asks the macOS toolchain for the `macabi` triple instead. The
Xcode fixture builds `CatalystApp` and checks that its executable's Mach-O
platform is `MACCATALYST`, and runs `CatalystKitTests`; the `Platform` package
runs `PlatformTests_maccatalyst`. Generated Starlark is checked in the
workspaces these jobs already generated, without resolving the entire fixture
graph again in a separate lint job.

### Mac Catalyst

A target that supports Catalyst gets a second rule beside its iOS one, named
`<Target>_maccatalyst`: an Xcode application or unit test with
`SUPPORTS_MACCATALYST = YES`, or a SwiftPM test target of a package that lists
`.macCatalyst` among its platforms. Ask for it by name; no `--config` is needed,
and a wildcard does not build it.

```sh
bazel build //Targets/CatalystApp:CatalystApp_maccatalyst
bazel test //Targets/CatalystKitTests:CatalystKitTests_maccatalyst
bazel test //Packages/Platform:PlatformTests_maccatalyst
```

The rule is a transition onto the macOS toolchain with the `macabi` triple, the
SDK's `iOSSupport` frameworks, and `//tools:catalyst` set. A SwiftPM `macOS`
condition is false and a `macCatalyst` one true under it, as in SwiftPM. The
macOS `xctest` refuses a Catalyst bundle, so a test runs under
`DYLD_FORCE_PLATFORM=6`, which is how Xcode runs one. Not yet carried over:
the iOS frameworks and extensions an application embeds, and a hosted test.

Swift and Compatibility share one workflow-level `macos-validation` queue.
Only one complete validation runs at a time across PRs, branch pushes, version
tags, and manual corpus runs; later validations wait instead of cancelling it.
`queue: max` retains up to 100 pending runs. Setting only
`cancel-in-progress: false` would still let a newer submission replace the one
pending run. If that queue is full, GitHub cancels additional whole runs.

`swift.yml` holds only the triggers, that queue, and the job graph. Each stage
is a reusable workflow in `.github/workflows/` that it calls: `build-bazelize.yml`
builds the CLI once and uploads it as the `bazelize` artifact, and every stage
that runs it (`integrate-ios.yml`, `compare-bundles.yml`,
`integrate-package.yml`, `integrate-mixed-language.yml`, `platform-builds.yml`)
waits for that job and downloads the artifact. Called workflows belong to the
caller's run, so they share its queue slot and its artifacts. Every job sets a
`timeout-minutes`, because a hung runner would otherwise hold the one queue slot.

Within the active workflow, the local SwiftPM fixtures run in four shard jobs,
one Bazel output base per shard, and each external corpus matrix runs at most
two jobs. Every existing fixture and SDK check remains scheduled, and each
fixture reports its own result in its shard's job summary. Workflow queueing
does not reserve hosted runners: GitHub can still cancel a job before any steps
run if its runner pool is exhausted.

Host tests and all jobs that build or run the CLI use the ARM `xcode-27` image
with Xcode 27.2 selected explicitly through
`DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer`. SwiftPM build,
test, and run commands use the default `swiftbuild`, with no build-system override.
The CLI artifact is arm64 only, built once and checked before upload. Shared
caches include the runner architecture and toolchain, so a job restores only
outputs of its own architecture.

The Xcode-format parity check generates independent workspace roots and preserves
both roots. It compares all generated files and executable bits, excluding only
SwiftPM `.build` state. Absolute links into each workspace are relocated to one
comparison root; external link destinations and link/file types remain distinct.
Both formats also execute the per-file compiler-flag probe.

The external corpus is eight applications and nine Swift packages at pinned
revisions. It runs only through the **Compatibility** workflow's **Run workflow**
button, or when a version tag such as `0.1.0` or `v0.1.0` is pushed. There is no
nightly schedule and no external corpus on ordinary PR or branch pushes. Manual
runs select a branch or tag; both manual and tag runs build their own matching
Bazelize binary. The workflow must first exist on the default branch before
GitHub enables manual dispatch. Once available, a PR branch can be checked with:

```sh
gh workflow run compatibility.yml --ref YOUR_BRANCH
```

Run it before merging changes to project loading, SwiftPM resolution, plugins,
code generation, or toolchain/rules pins. The PR checklist links to the workflow
so this step is visible. Tag validation checks the tagged commit after the tag
is pushed and does not replace pre-merge validation. Once both Swift and
Compatibility succeed for that exact tag and commit, the Release workflow
packages the validated arm64 binary together with x86_64 and universal builds.
It verifies the downloadable assets before publication.
Exact external revisions and measured exclusions live in
`.github/workflows/compatibility.yml`; they never follow upstream branch heads.

Bazel downloads and action outputs use separate caches. Only the repository's
default branch writes shared caches; PRs and tags restore that mainline baseline.
Action-output archives are partitioned by selected Xcode/Swift toolchain, runner
architecture, and fixture/SDK. Download archives are shared across compatible
jobs, with one designated writer per workflow. SwiftPM build state is similarly
partitioned by toolchain and package/configuration. Cache snapshots are immutable
and refreshed per mainline commit; GitHub's normal storage and eviction policy
still applies. PR-local cache entries are not a source for other PRs. No remote
cache service or paid storage increase is configured.

CI also compares controlled bundles against their native builds. The
`TargetResource` fixture compares SwiftPM's library and test resource bundles
with the generated macOS bundles, which share SwiftPM's
`Contents/Resources` layout (the other platforms keep `apple_resource_bundle`'s
flat one); every resource, property-list value, node type, and stable byte is
compared in both directions.
The fixture's `MacBundle.bundle` similarly compares the complete Xcode and
`macos_bundle` product trees, including the executable's architectures, build
platform, dependencies, exported symbols, and rpaths. Known differences are
named in a checked-in baseline; a new difference or one that disappears fails
CI until the baseline is updated.

The controlled watch-only iOS container is also compared with Xcode's product:
the validator checks bundle entries, selected container/watch plist keys, and
the platform stub's arm64 code. It permits Xcode's extra stub icon assets and
`PkgInfo`, and excludes code-signature entries. It does not launch the container
or watch app, or compare every nested file's content.

What the corpus has taught about specific projects (iina's dylib feed, MacPass's
Carthage dependencies, plist `$(…)` handling) and about the Swift 6.3 and 6.4
build tool plugin differences is written down in
[docs/Compatibility_ZH.md](docs/Compatibility_ZH.md), in Chinese.

### Releases

Stable tags use `MAJOR.MINOR.PATCH`, optionally prefixed with `v`. Before tagging,
set the numeric version in `Sources/BazelizeKit/Bazel/Version.swift` — the only
place it is written, and what `bazelize --version` prints — through a reviewed PR,
and merge it into `master`. Release fails if the binary's `--version` differs from
the tag. Push the tag only after the intended changes are merged. A tag must point
to a commit in `master`.

Pushing a version tag starts Swift, Compatibility, and one Release workflow.
Ordinary branch pushes and CI completions do not trigger Release. Release waits
on an Ubuntu runner for the latest push run of each required workflow for the
exact tag and SHA to succeed, then starts macOS packaging. Missing or pending
validation waits until it completes or the six-hour gate timeout expires; failed
or cancelled validation fails the gate and cannot publish.
Release downloads the arm64 binary from that verified Swift run, builds the x86_64
one from the same commit, one architecture at a time, and joins the two with
`lipo -create` into a universal one. It checks that each binary holds exactly the
architectures its name says and that every slice reports the tag's version
(x86_64 runs under Rosetta), then packages each with a SHA-256 checksum.
It downloads the draft release's assets and verifies the checksums and executables
before making the release public. A failed download or smoke check leaves the
release as a draft. After fixing or re-running failed tag CI, re-run Release to
retry publication; an already published release is not overwritten.

The assets are `bazelize-macos-arm64.tar.gz`, `bazelize-macos-x86_64.tar.gz`,
`bazelize-macos-universal.tar.gz` and `SHA256SUMS`. To verify and extract a
download, place `SHA256SUMS` and the archive you want in the same directory and
run (`--ignore-missing` skips the archives you did not download):

```sh
shasum -a 256 -c --ignore-missing SHA256SUMS
tar -xzf bazelize-macos-universal.tar.gz   # or -arm64 / -x86_64
./bazelize --version
```

GitHub generates the release notes from the latest lower numeric ancestor tag;
temporary and unrelated tags are excluded. `.github/release.yml` groups merged
PRs by `breaking-change`, `enhancement`, `bug`, `dependencies`, and `documentation`
labels, with a catch-all category. `skip-release-notes` excludes a PR. Add a
human explanation of migration requirements and known limitations to the PR
description so the release can link to it. Version choice and tag creation stay
explicit; no bot bumps or tags the next version. The first numeric release
requires manual setup if no previous numeric ancestor tag exists.

### Tests

```sh
make test
```

runs `swift test`. The snapshot tests in `XcodeTests` read
`fixture/iOS/Example.xcodeproj`, which Tuist generates from
`fixture/iOS/Project.swift` and Git ignores, so a copy generated before the last
change to `Project.swift` is out of date. When a snapshot test fails and the
generator did not change, or after `Project.swift` changes, regenerate it the way
CI does:

```sh
mise install tuist
make fixture
```

Record changed snapshots with `BAZELIZE_RECORD_SNAPSHOTS=1 swift test` and commit
them with the change that caused them.

### Swift code style

Use [nicklockwood/SwiftFormat](https://github.com/nicklockwood/SwiftFormat), pinned
in `mise.toml`, with `.swiftformat` as the shared rule set:

```sh
mise install swiftformat
make install-hooks
make format
```

`make format` formats only changed project Swift files, including new files that
are not ignored; it never stages them. Review the result and stage the intended
changes. Before opening a PR, include files changed since the actual base:

```sh
python3 scripts/format-swift.py --base origin/master
```

The local pre-commit hook checks staged blobs with the staged `.swiftformat`
configuration. It never rewrites the working tree or index, so partially staged
edits remain separate. Generated workspaces and external checkouts are excluded
by Git's tracked/ignored-file selection. `make build` and CI never run SwiftFormat.

Declare fixed generated paths on the object that owns the output. Initialize
them from its root, as `Bazel.PackageDirectory` does for `root` and `build`,
rather than constructing paths at write sites. Keep paths chosen from runtime
inputs local.

Swift child processes belong to purpose-named operations of the `Commands` target,
grouped by tool: `Commands.swiftpm.resolvePackage(in:)`, `Commands.bazel`,
`Commands.pkgConfig`, `Commands.xcodebuild`, and `Commands.xcrun`. Their only
execution backend is `swift-subprocess`; callers await discovery and execution
rather than block a thread. Toolchain and SDK framework discovery share immutable
results across concurrent generations.

Generated Starlark rule calls use typed `Rules.<domain>.Rule` factories, which
own their rule names, loads, and attributes. Bazelize-provided rules belong to
`Rules.Workspace.Rule`, including `swiftpm_resource_bundle`; third-party rules
use their own namespace, such as `Rules.XcodeProj.Rule.xcodeproj`.

The generated macOS plugin host also uses `swift-subprocess`. Its pinned source
archive and C shims are declared in Bazel under `tools/subprocess`, independently
of the consumer's SwiftPM graph. The host requires macOS 13; its native command
line rule applies that deployment floor only to the host and its dependencies.
Plugin protocol messages remain binary, and build commands retain their
arguments, environment overrides, working directory, and failure diagnostics.

Check pinned dependency versions with `make check-deps`. It prints each
module's pinned and latest stable versions with their publication dates, red
when behind and green when current. Piped output and `NO_COLOR` disable colour.
The check leaves pins unchanged, exits successfully even when versions are
behind, and records its UTC date in the ignored `.deps-check`. It uses
`GITHUB_TOKEN`, or `gh auth token` when that variable is unset.

After reading release notes and choosing an upgrade, run
`make update-repo-enums` or `swift run RepoEnumGenerator`. The generator reads
`RepoSources.yml` and writes directly to `Sources/BazelizeKit/BazelDep/`, plus
the bilingual publication-date table in [Versions](docs/Versions.md). The table
changes only when pins change; there is no separate copy step.

### Unsupported targets

A target whose product type — or, for an application, whose platform — has no
rule here stops generation with an error naming it. A workspace that silently
omits a target is a workspace that builds the wrong thing. A target that needs
compiled sources but has none is reported as a note and skipped. Kernel
extensions (`kernel-extension`, `kernel-extension.iokit`) are rejected because
bazelize does not currently support them, and an Instruments package is rejected
because rules_apple has no corresponding rule; both stop generation even without
sources. Sticker packs,
iMessage apps, watchOS 2 apps, and watch-only iOS containers can be generated
without sources of their own because they bundle resources or embedded products.
An iMessage app or watchOS 2 app must carry exactly one matching extension; a
watch-only container must carry a watch app. Missing required embedded products
are reported as notes and those products are skipped.

### Config

An Xcode build configuration is a flag in the generated root `BUILD`:

```bazel
load("@bazel_skylib//rules:common_settings.bzl", "string_flag")

string_flag(
    name = "mode",
    build_setting_default = "Debug",
    values = [
        "Debug",
        "Release",
    ],
)

config_setting(
    name = "Debug",
    flag_values = {":mode": "Debug"},
)

config_setting(
    name = "Release",
    flag_values = {":mode": "Release"},
)
```

`config.bazelrc` names each one, and the generated `.bazelrc` imports it.
When the project has configurations, `MODULE.bazel` defines the `mode` flag alias,
so these forms select the same configuration:

```sh
bazel build --mode=Debug //Targets/Example
bazel build --config=Debug //Targets/Example
bazel build --//:mode=Debug //Targets/Example
```

Selecting a configuration sets `//:mode`. Build settings whose values differ
between configurations, such as `OTHER_CFLAGS[config=Release]`, are not yet
translated per configuration
([#275](https://github.com/XCodeBazelize/Bazelize/issues/275)).

Run `bazelize list --input App` (or `bazelize list` inside the generated workspace)
to list the available names. `bazel run //tools:list-config` also lists them.

The generated module owns one `mode` alias. Do not add a second
`flag_alias(name = "mode", ...)`: Bazel 9.3.3 fails with a duplicate-key error,
even when both entries point to the same flag. An alias named after a native
Bazel option still has its value checked by that option (`--compilation_mode=Release`
is rejected), so do not name custom aliases after native options. A command-line
`--flag_alias=mode=//:other` overrides the module alias for subsequent arguments
only; put an override before `--mode=...`, or in `user.bazelrc`. The fully
qualified `--//:mode=...` form always addresses the configuration flag directly.
