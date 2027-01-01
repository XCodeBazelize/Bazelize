# Experiment: App Skills build and packaging

中文版：[README_ZH.md](README_ZH.md)

Investigation for [#310](https://github.com/XCodeBazelize/Bazelize/issues/310).
It compares what Xcode 27.3 and Bazel (rules_apple 5.5.0) put into an iOS app
that ships an [App Skills](https://developer.apple.com/documentation/appintents/orchestrating-complex-actions-with-app-skills)
bundle, and what the current Bazelize generator does with that input. It is not
a production feature: the generator is unchanged, and nothing here tests Siri.

## Fixture

`Project.swift` (Tuist) describes two iOS apps with the same shape:

| Target | AppIntent (in the app's own sources) | Resources |
| --- | --- | --- |
| `SkillsApp` | `RollDieIntent` | `Greeting.txt`, `Skills.skillsbundle/Skills/demo-skill/SKILL.md` |
| `ControlApp` | `FlipCoinIntent` | `Greeting.txt` (control: no skills) |

Tuist 4.200.5 leaves `Skills.skillsbundle` out of the project when it is
listed as a plain resource path, so the fixture adds it as a folder reference
(`.folderReference`). The resulting file reference has no file type; Xcode 27.3
infers `wrapper.skillsbundle` from the extension and runs its
`ProcessSkillsBundle` step on it (recorded in the results below).

`prototype/SkillsApp.BUILD` is a hand-written BUILD file, derived from the one
Bazelize generates for `SkillsApp`. It differs from the generated file only in
how the skills bundle reaches rules_apple:

```diff
-load("@build_bazel_rules_apple//apple:resources.bzl", "apple_resource_group")
+load("@build_bazel_rules_apple//apple:apple_skills_bundle.bzl", "apple_skills_bundle")
-apple_resource_group(
-    name = "ResourceFolders",
-    strip_structured_resources_prefixes = ["Sources/SkillsApp/Resources"],
-    structured_resources = glob(["Sources/SkillsApp/Resources/Skills.skillsbundle/**"]),
+apple_skills_bundle(
+    name = "Skills",
+    skills = glob(["Sources/SkillsApp/Resources/Skills.skillsbundle/Skills/*/SKILL.md"]),
 ...
     aspect_hints = [
+        ":Skills",
         "@build_bazel_rules_apple//apple/hints:app_intents_hint",
 ...
     resources = [
-        ":ResourceFolders",
         ":Resources",
```

The glob names no skill, so it is not specific to this fixture.

## Reproducing

Requirements: `/Applications/Xcode-27.3.0.app` (another path through
`--xcode`), Tuist 4.200.5 from the repository's `mise.toml`, and `bazel`
(Bazelisk picks 9.4.0 from the generated `.bazelversion`).

```sh
swift build --product bazelize
python3 experiments/app-skills/run.py
```

`run.py` sets `DEVELOPER_DIR` to the chosen Xcode for every command and passes
`--xcode_version=<that Xcode>` to Bazel; it neither reads nor changes the
`xcode-select` choice. It:

1. generates `AppSkills.xcodeproj` with Tuist and builds both apps with
   `xcodebuild` (Debug, iOS Simulator, arm64, `CODE_SIGNING_ALLOWED=NO`,
   `ENABLE_DEBUG_DYLIB=NO`) into `build/xcode`;
2. generates a workspace with Bazelize into `Generated/` and runs
   `bazel build //Targets/SkillsApp` and `//Targets/ControlApp` on it unchanged
   (`--config=Debug --ios_multi_cpus=sim_arm64`);
3. replaces `Generated/Targets/SkillsApp/BUILD` with the prototype, builds
   `SkillsApp` again, and unpacks both `.ipa` files into `build/bazel`;
4. compares each pair of products: the file tree, `Metadata.appintents/Skills.skillsc`
   decoded as a property list, `xcrun sirimetadataanalyzer <app> --format json`
   (the check rules_apple's own tests use), `extract.actionsdata` and
   `version.json` parsed as JSON, and `Greeting.txt`; it also parses the source
   `SKILL.md` and requires both analyzers to report exactly that skill.

Everything goes to `build/` (`results.json`, one log per command). The exit
status is non-zero when an expectation fails. To force Bazel to run every
action again, run `bazel clean` in `Generated/` first.

## Results

Observed on 2027-01-01 with Xcode 27.3 (27C47), iPhoneSimulator 27.3 SDK,
Bazel 9.4.0, rules_apple 5.5.0, rules_swift 4.5.0, Tuist 4.200.5, and Bazelize
0.2.0 built from master `89fe7b05ec831c7dac8682eac781a58604a3af6b` (this
experiment changes no generator source), after `bazel clean`. All 15
expectations passed. Generation printed nothing.

### The current generator cannot build an app with a skills bundle

Bazelize treats `Skills.skillsbundle` as a folder reference and emits it as
`structured_resources` of an `apple_resource_group`. rules_apple 5.5.0 rejects
that during analysis, before anything is built:

```text
Error in fail: Raw .skillsbundle directories are not supported as resources:
Targets/SkillsApp/Sources/SkillsApp/Resources/Skills.skillsbundle/Skills/demo-skill/SKILL.md.
Attach apple_skills_bundle via aspect_hints on an App Intents library.
```

The check is in `bucketize_data` ([resources.bzl](https://github.com/bazelbuild/rules_apple/blob/5.5.0/apple/internal/resources.bzl)),
which every resource path passes through, so the bundle is neither copied nor
silently lost: the build fails. Generation itself succeeds and names nothing at
the end of the run.

### With `apple_skills_bundle`, Bazel and Xcode produce the same skills

| | Xcode | Bazel (prototype) |
| --- | --- | --- |
| Skills step | `ProcessSkillsBundle`: `appintentsskillsprocessor --skillsbundle <project>/SkillsApp/Resources/Skills.skillsbundle --output <app>/Metadata.appintents` | `AppIntentsSkillsProcessor`: `xcrun appintentsskillsprocessor --skillsbundle …/skills_staging/Skills.skillsbundle --output …/skills_compiled`, `XCODE_VERSION_OVERRIDE=27.3.0.27C47` |
| `Skills.skillsc` SHA-256 | `971d4750…27942` | `971d4750…27942` (byte-identical) |
| `sirimetadataanalyzer` skills | `demo-skill` | `demo-skill` (identical) |
| `.skillsbundle` in the app | none | none |
| App tree | identical | identical |

`Skills.skillsc` is a binary property list. Both products decode to the same
value, whose skill matches the source `SKILL.md` field for field:

```json
{
  "_HEADER": "534c4b5301000000",
  "SKILLS": {
    "demo-skill": {
      "description": "Picks who goes first in a board game by rolling a die for each player.",
      "content": "Roll the die once for every player with the roll die tool. The player with the\nhighest roll goes first. When two players tie for the highest roll, roll again\nfor those players only until one of them is higher.\n"
    }
  }
}
```

Both apps' tree is `Greeting.txt`, `Info.plist`, `Metadata.appintents/`
(`Skills.skillsc`, `extract.actionsdata`, `version.json`), `PkgInfo` and the
executable. `extract.actionsdata` and `version.json` parse to equal JSON, and
the analyzer reports the same summary (one action, no findings) for both.

The analyzer's `metadataDigest` differs. It follows the bytes of
`extract.actionsdata`: running the analyzer on that file alone gives the same
digest as on the app. rules_apple rewrites `extract.actionsdata` and
`version.json` with `json.tool --compact --sort-keys` for deterministic output
([app_intents.bzl](https://github.com/bazelbuild/rules_apple/blob/5.5.0/apple/internal/resource_actions/app_intents.bzl)),
while Xcode keeps its pretty-printed form. The content is equal; only the
serialization differs, in the control app as well, so it is not caused by
skills.

### Control

`ControlApp` has no skills bundle; it was built by Xcode and from the
unmodified generated workspace. Neither product has `Skills.skillsc`, neither
analyzer reports a skill, the trees are identical, the intents metadata parses
to equal JSON, and `Greeting.txt` is identical. The prototype replaces only
`Targets/SkillsApp/BUILD`; `Targets/ControlApp/BUILD` is byte-identical before
and after. `SkillsApp`'s own `Greeting.txt` still arrives through the generated
`Resources` filegroup and matches Xcode's.

## Conclusion

Today an Xcode app with a `Skills.skillsbundle` converts without a warning and
then fails `bazel build` in analysis. Emitting `apple_skills_bundle` in the App
Intents library's `aspect_hints` makes Bazel's product carry the same compiled
skills as Xcode's for this fixture.

Production support would need:

- **Recognize the bundle.** A `.skillsbundle` in the Resources build phase
  (Xcode's `wrapper.skillsbundle`) leaves `resources`/`structured_resources`
  and becomes one `apple_skills_bundle` whose `skills` are that bundle's
  `Skills/*/SKILL.md`. Xcode allows one skills bundle per target.
- **Attach it to a hinted library.** rules_apple requires the library that
  carries the skills bundle to have `app_intents_hint` or
  `shared_library_app_intents_hint`, or analysis fails
  ([app_intents_aspect.bzl](https://github.com/bazelbuild/rules_apple/blob/5.5.0/apple/internal/aspects/app_intents_aspect.bzl)).
  Under TODO E7 ([#240](https://github.com/XCodeBazelize/Bazelize/issues/240))
  Bazelize hints only a library whose sources declare an intent, so a target
  with skills but no intent declaration in its own library gets no hint. That
  case has to be named at the end of the run, not silently dropped; this
  experiment does not relax E7.
- **Gate by Xcode and platform.** rules_apple fails a non-empty skills bundle
  below Xcode 27.3 and on tvOS and watchOS
  ([skills_bundle_support.bzl](https://github.com/bazelbuild/rules_apple/blob/5.5.0/apple/internal/skills_bundle_support.bzl)).
  Bazelize's CI builds with Xcode 27.2, so a generator change could not be
  exercised there without a 27.3 lane or a `select()` on
  `xcode_version_at_least`.

Upstream limits (rules_apple 5.5.0): a raw `.skillsbundle` in any resource
attribute is an analysis error; skills need a Swift library with an App Intents
hint; Xcode 27.3 or later; iOS, macOS and visionOS only; `extract.actionsdata`
is re-serialized, so byte digests differ from Xcode's. The empty-intent-graph
failure recorded in E7 is not addressed here.

## Not tested

- Xcode 27.2 or any Xcode other than 27.3 (27C47).
- macOS, visionOS, tvOS, watchOS, Mac Catalyst; device (non-simulator) builds;
  the Release configuration.
- Other ways a project can hold the bundle: a file reference with an explicit
  `lastKnownFileType = wrapper.skillsbundle`, a synchronized folder
  (`PBXFileSystemSynchronizedRootGroup`), a bundle in a framework, app
  extension or Swift package, more than one skill, and skills whose intents
  live only in a dependency.
- Whether Xcode and rules_apple reject the same invalid bundles (bad skill
  names, missing frontmatter, extra files).
- Siri: whether a device indexes or uses the skill. Packaging equality says
  nothing about Siri's behaviour.
