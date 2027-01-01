# 實驗：App Skills 建置與打包

English: [README.md](README.md)

[#310](https://github.com/XCodeBazelize/Bazelize/issues/310) 的調查。比較 Xcode 27.3
與 Bazel（rules_apple 5.5.0）放進一個帶有
[App Skills](https://developer.apple.com/documentation/appintents/orchestrating-complex-actions-with-app-skills)
bundle 的 iOS app 裡的內容，以及目前的 Bazelize 產生器如何處理這個輸入。這不是正式功能：
產生器沒有改動，這裡也完全不測 Siri。

## Fixture

`Project.swift`（Tuist）描述兩個形狀相同的 iOS app：

| Target | AppIntent（在 app 自己的原始碼裡） | 資源 |
| --- | --- | --- |
| `SkillsApp` | `RollDieIntent` | `Greeting.txt`、`Skills.skillsbundle/Skills/demo-skill/SKILL.md` |
| `ControlApp` | `FlipCoinIntent` | `Greeting.txt`（控制組：沒有 skills） |

Tuist 4.200.5 把 `Skills.skillsbundle` 當成一般資源路徑列出時，會把它排除在專案之外，
所以 fixture 以 folder reference（`.folderReference`）加入。產生的 file reference 沒有
file type；Xcode 27.3 由副檔名推斷為 `wrapper.skillsbundle`，並對它執行
`ProcessSkillsBundle` 步驟（記錄於下方結果）。

`prototype/SkillsApp.BUILD` 是手寫的 BUILD 檔，由 Bazelize 為 `SkillsApp` 產生的檔案改寫
而來。它和產生的檔案只差在 skills bundle 交給 rules_apple 的方式：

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

glob 沒有寫出任何 skill 名稱，因此不是只對這個 fixture 有效的寫法。

## 重現方式

需求：`/Applications/Xcode-27.3.0.app`（其他路徑以 `--xcode` 指定）、repository 的
`mise.toml` 所列的 Tuist 4.200.5，以及 `bazel`（Bazelisk 依產生的 `.bazelversion`
選用 9.4.0）。

```sh
swift build --product bazelize
python3 experiments/app-skills/run.py
```

`run.py` 對每個命令都把 `DEVELOPER_DIR` 設成所選的 Xcode，並傳
`--xcode_version=<該 Xcode>` 給 Bazel；它不讀取也不改變 `xcode-select` 的選擇。步驟：

1. 以 Tuist 產生 `AppSkills.xcodeproj`，用 `xcodebuild`（Debug、iOS Simulator、arm64、
   `CODE_SIGNING_ALLOWED=NO`、`ENABLE_DEBUG_DYLIB=NO`）把兩個 app 建到 `build/xcode`；
2. 以 Bazelize 產生 workspace 到 `Generated/`，原封不動地執行
   `bazel build //Targets/SkillsApp` 與 `//Targets/ControlApp`
   （`--config=Debug --ios_multi_cpus=sim_arm64`）；
3. 以原型取代 `Generated/Targets/SkillsApp/BUILD`，再建一次 `SkillsApp`，把兩個 `.ipa`
   解開到 `build/bazel`；
4. 逐對比較產物：檔案樹、以 property list 解碼的 `Metadata.appintents/Skills.skillsc`、
   `xcrun sirimetadataanalyzer <app> --format json`（rules_apple 自己的測試也用它核對）、
   以 JSON 解析的 `extract.actionsdata` 與 `version.json`，以及 `Greeting.txt`；另外解析
   原始 `SKILL.md`，要求兩邊的 analyzer 都剛好回報這一個 skill。

全部輸出寫到 `build/`（`results.json`，每個命令一份 log）。任何預期不成立時，結束碼不為 0。
要讓 Bazel 重新執行每個 action，先在 `Generated/` 執行 `bazel clean`。

## 結果

2027-01-01 觀察，使用 Xcode 27.3（27C47）、iPhoneSimulator 27.3 SDK、Bazel 9.4.0、
rules_apple 5.5.0、rules_swift 4.5.0、Tuist 4.200.5，以及由 master
`89fe7b05ec831c7dac8682eac781a58604a3af6b` 建出的 Bazelize 0.2.0（本實驗沒有改動產生器
原始碼），並先執行 `bazel clean`。15 項預期全部通過。產生時沒有輸出任何訊息。

### 目前的產生器無法建置帶 skills bundle 的 app

Bazelize 把 `Skills.skillsbundle` 當成 folder reference，輸出為 `apple_resource_group` 的
`structured_resources`。rules_apple 5.5.0 在 analysis 階段、任何東西建置之前就拒絕它：

```text
Error in fail: Raw .skillsbundle directories are not supported as resources:
Targets/SkillsApp/Sources/SkillsApp/Resources/Skills.skillsbundle/Skills/demo-skill/SKILL.md.
Attach apple_skills_bundle via aspect_hints on an App Intents library.
```

這個檢查位於每個資源路徑都會經過的 `bucketize_data`
（[resources.bzl](https://github.com/bazelbuild/rules_apple/blob/5.5.0/apple/internal/resources.bzl)），
所以 bundle 既不會被原樣複製，也不會被悄悄遺漏：建置直接失敗。產生本身成功，執行結束時
也沒有點名任何輸入。

### 使用 `apple_skills_bundle` 後，Bazel 與 Xcode 產出相同的 skills

| | Xcode | Bazel（原型） |
| --- | --- | --- |
| Skills 步驟 | `ProcessSkillsBundle`：`appintentsskillsprocessor --skillsbundle <project>/SkillsApp/Resources/Skills.skillsbundle --output <app>/Metadata.appintents` | `AppIntentsSkillsProcessor`：`xcrun appintentsskillsprocessor --skillsbundle …/skills_staging/Skills.skillsbundle --output …/skills_compiled`，`XCODE_VERSION_OVERRIDE=27.3.0.27C47` |
| `Skills.skillsc` SHA-256 | `971d4750…27942` | `971d4750…27942`（逐位元組相同） |
| `sirimetadataanalyzer` 的 skills | `demo-skill` | `demo-skill`（相同） |
| app 裡的 `.skillsbundle` | 無 | 無 |
| App 檔案樹 | 相同 | 相同 |

`Skills.skillsc` 是 binary property list。兩邊產物解碼後值相同，其中的 skill 與原始
`SKILL.md` 逐欄一致：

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

兩邊 app 的檔案樹都是 `Greeting.txt`、`Info.plist`、`Metadata.appintents/`
（`Skills.skillsc`、`extract.actionsdata`、`version.json`）、`PkgInfo` 與執行檔。
`extract.actionsdata` 與 `version.json` 解析後的 JSON 相同，analyzer 對兩邊回報相同的摘要
（一個 action、沒有 finding）。

analyzer 的 `metadataDigest` 不同。它取決於 `extract.actionsdata` 的位元組：只對該檔執行
analyzer 得到的 digest 與對整個 app 相同。rules_apple 為了輸出穩定，以
`json.tool --compact --sort-keys` 重寫 `extract.actionsdata` 與 `version.json`
（[app_intents.bzl](https://github.com/bazelbuild/rules_apple/blob/5.5.0/apple/internal/resource_actions/app_intents.bzl)），
Xcode 則保留排版過的格式。內容相同、只有序列化不同，控制組也一樣，所以與 skills 無關。

### 控制組

`ControlApp` 沒有 skills bundle，由 Xcode 以及未修改的產生 workspace 各建一次。兩邊產物
都沒有 `Skills.skillsc`，兩邊 analyzer 都沒有回報 skill，檔案樹相同，intents metadata
解析後的 JSON 相同，`Greeting.txt` 相同。原型只取代 `Targets/SkillsApp/BUILD`；
`Targets/ControlApp/BUILD` 前後逐位元組相同。`SkillsApp` 自己的 `Greeting.txt` 仍經由
產生的 `Resources` filegroup 放入，且與 Xcode 的相同。

## 結論

目前帶有 `Skills.skillsbundle` 的 Xcode app 轉換時沒有任何警告，接著 `bazel build` 在
analysis 階段失敗。在 App Intents library 的 `aspect_hints` 輸出 `apple_skills_bundle`
後，這個 fixture 的 Bazel 產物帶有與 Xcode 相同的已編譯 skills。

正式支援需要：

- **辨識 bundle。** Resources build phase 中的 `.skillsbundle`（Xcode 的
  `wrapper.skillsbundle`）要離開 `resources`／`structured_resources`，成為一個
  `apple_skills_bundle`，其 `skills` 是該 bundle 的 `Skills/*/SKILL.md`。Xcode 每個
  target 只允許一個 skills bundle。
- **掛到有 hint 的 library。** rules_apple 要求帶 skills bundle 的 library 具有
  `app_intents_hint` 或 `shared_library_app_intents_hint`，否則 analysis 失敗
  （[app_intents_aspect.bzl](https://github.com/bazelbuild/rules_apple/blob/5.5.0/apple/internal/aspects/app_intents_aspect.bzl)）。
  依 TODO E7（[#240](https://github.com/XCodeBazelize/Bazelize/issues/240)），Bazelize 只對
  原始碼宣告了 intent 的 library 加 hint，所以自己的 library 沒有宣告 intent、卻帶 skills
  的 target 不會有 hint。這種情況必須在執行結束時點名，不能悄悄丟掉；本實驗不放寬 E7。
- **依 Xcode 與平台限制。** rules_apple 在 Xcode 27.3 以下，以及 tvOS、watchOS 上，
  會讓非空的 skills bundle 失敗
  （[skills_bundle_support.bzl](https://github.com/bazelbuild/rules_apple/blob/5.5.0/apple/internal/skills_bundle_support.bzl)）。
  Bazelize 的 CI 以 Xcode 27.2 建置，所以產生器的改動若沒有 27.3 的 lane，或沒有對
  `xcode_version_at_least` 的 `select()`，在 CI 上無法實際執行。

上游限制（rules_apple 5.5.0）：任何資源屬性中出現原始 `.skillsbundle` 都是 analysis 錯誤；
skills 需要帶 App Intents hint 的 Swift library；需要 Xcode 27.3 以上；只支援 iOS、macOS、
visionOS；`extract.actionsdata` 會被重新序列化，因此位元組 digest 與 Xcode 不同。E7 記錄的
空 intent graph 失敗不在本實驗處理範圍。

## 未測試

- Xcode 27.2，以及 27.3（27C47）以外的任何 Xcode。
- macOS、visionOS、tvOS、watchOS、Mac Catalyst；實機（非 simulator）建置；Release
  configuration。
- 專案放置 bundle 的其他方式：明確寫著 `lastKnownFileType = wrapper.skillsbundle` 的
  file reference、synchronized folder（`PBXFileSystemSynchronizedRootGroup`）、位於
  framework、app extension 或 Swift package 中的 bundle、多個 skill，以及 intents 只在
  dependency 中的 skills。
- Xcode 與 rules_apple 是否拒絕同樣的無效 bundle（錯誤的 skill 名稱、缺少 frontmatter、
  多餘檔案）。
- Siri：裝置是否索引或使用這個 skill。打包結果相同不代表 Siri 的行為。
