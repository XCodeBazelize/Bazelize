# TODO（中文版）

英文版：[TODO.md](TODO.md)。兩份內容相同。

bazelize 在 Xcode 與 SwiftPM 兩邊的待辦。支援的套件形狀、fixture 覆蓋範圍與已知限制
記載於 [SwiftPM 文件](docs/SPM_ZH.md)與 [fixture 指南](spm/README.md)；真實 app 的
lane 說明見 [Compatibility](docs/Compatibility_ZH.md)。

依「使用者最先踩到什麼」排序。已完成、決定不做或交給使用者的項目會移除，紀錄在 git
歷史與 issue。項目編號是其他文件與 issue 會引用的識別碼，所以不重新編號、也不重用，
缺號是正常的。標示「待實驗」的項目是實驗：處理掉它的 pull request 會一併移除該項。
標示「待決定」的項目還沒有共識的方向，因此還沒有 issue。

## A. 產生器行為

### A10. 待決定：Run Script build phase 被默默丟掉

loader 會讀 `shellScript`、`inputPaths`、`outputPaths` 與 `inputFileListPaths`
（`Sources/Xcode/Model/Phase/Xcode+BuildPhase.swift:13-15`、
`Sources/XcodeLoader/Xcode+TargetLoader.swift:495-497`），但沒有任何產生器用到；
`buildPhases` 唯一的使用者是 Copy Files 的過濾（`Codegen+CopyFiles.swift:122`）。
SwiftLint、SwiftGen、R.swift、Crashlytics 這類 phase 消失了，build 卻可能照樣成功、
產出錯的結果。

討論中的做法：在執行結束時列出每個沒翻譯的 phase；另外把有宣告 outputs 的 phase 翻成
`genrule`；或只記為已知限制。

### A11. visionOS target 會讓產生中止 — #225

Xcode 的 `SDK` enum 沒有 `xros`，visionOS target 會丟出
`UnsupportedTarget.applicationPlatform`（`Codegen+Application.swift:19-20`），而
`Rules+Apple+VisionOS.swift` 只包了 `visionos_unit_test`。

已決定：產生 `visionos_application` 與 visionOS 的 unit、UI test，包括
`SUPPORTED_PLATFORMS` 含 `xros` 的 multiplatform target 的 `<name>_visionos` 變體；
visionOS 比照其他平台寫入 `build --minimum_os_version`，前提是確認它不會改變其他平台的
編譯（Bazel 沒有 `--visionos_minimum_os`）。

等待 rules_apple：它的 visionOS framework rule 沒有 `platform_constraint_attrs()`
（5.4.0、5.5.0 與 `master` 都只有 `visionos_application` 有），`visionos_extension`
則被 `apple/internal/visionos_rules.bzl` 的 `.bzl` visibility 擋住。rules_apple 修好
之前，visionOS 的 framework 或 app extension 會以說明此原因的錯誤中止產生。

### A12. 數種 Xcode product type 會讓產生中止 — #239

`Codegen+Target.swift:95` 對沒有 case 的 product type 一律 throw，而 Xcode 27.2 的
spec 列出的 type 比 `Xcode+ProductType.swift` 認得的多。
`app-extension.intents-service` 不是缺口：Xcode 只在 watchOS 用它，iOS 的 Intents
extension 是一般的 `app-extension`。

已決定：列出每種 product type 並在程式中分類——可透過 rules_apple 建置（每種一個
child pull request）、rules_apple 目前不支援、已淘汰並附 Xcode 的原因，或 Swift Build
內部用。`watchkit2-extension` 繼續支援，執行結束時提醒它已淘汰。

### A13. NetNewsWire 卡在 SwiftPM header 鏡像 — #232

`.github/workflows/compatibility.yml` 的 lane 註記（「generates no application
rule」）已不成立：`master` 會產生兩個 application rule。build 失敗在 `RSDatabase`：它的
公開 header 匯入 `"../FMDatabase.h"`，而 `SwiftPM+Clang.swift:212-289` 只鏡像
`include/`。任何公開 header 跳出 `include/` 的 SwiftPM clang target 都會同樣失敗。調查：
#227。

### A14. CotEditor 把 SwiftPM 資源打包了兩次 — #234

lane 註記列的兩個編譯錯誤無法重現。build 失敗在打包（`Cannot place two files at the
same location 'CotEditor.app/Contents/Resources/Contents/Info.plist'`）：被 SwiftPM
`executableTarget` 用到的 library，其 `data` 會多一份 runfiles 用的資源 bundle
（`SwiftPM+Generator+ResourceReach.swift:25-45`），rules_apple 會把它攤平進每個連結該
library 的 app。調查：#224。

### A15. 沒有產生 App Intents metadata — #240

`Sources` 沒有任何地方傳入 rules_apple 的 `app_intents`，含 `AppIntent` 型別的 app
出貨時沒有 `Metadata.appintents`；IceCubesApp 與 Maccy 都受影響。rules_apple 對沒有連結
AppIntents 的 module 直接失敗，且只收一個 module，因此無法照搬 Xcode「每個 Swift
target 都擷取」的規則。

已決定：原始碼有 `import AppIntents` 的 target 才傳入它自己的 module，遵守
`LM_SKIP_METADATA_EXTRACTION`，intent 位於依賴 library 的 target 列為已知限制並回報。

### A16. `MODULE.bazel` 的 module 名稱是 `example` — #226

draft pull request #228 拿掉 `module()` 呼叫。它維持 draft，直到 rules_apple 發布 A11 所
等的 visionOS constraint 修正，並在該版本上重新驗證。

## C. 流程

### C6. 釘住的 module 版本要手動更新

`make update-repo-enums` 寫進 `Generated/`（被 Git 忽略），只有 `make replace` 會把它
複製進 `Sources/BazelizeKit/BazelDep/`；兩邊不一致時沒有任何東西會發現，而它們確實已經
不一致（見 E1）。

已決定：版本仍由人手動升級，升級時閱讀 release notes。generator 直接寫進
`Sources/BazelizeKit/BazelDep/`，刪除 `make replace`。本機指令（`make check-deps`）以
顏色列出每個 module 釘住的版本與最新穩定版，`AGENTS.md` 的 `Self-review` 在上次檢查超過
一週時執行它。待決定：發布日期與最後檢查日期記錄在哪裡。建立在 D8 之上。

## D. 程式組織

### D2. 重建產生器擁有的目錄時吞掉錯誤 — #229

pull request #230。

### D3. SDK 查詢失敗被當成「沒有 SDK framework」 — #231

pull request #233。

### D4. 待決定：部署版本在多個地方各自決定

bundle rule 讀各 target 自己的設定；`config.bazelrc` 取 target 中最高的版本
（`Bazel+BazelRC.swift:61-82`）；SwiftPM 取最低的，沒有時透過 `vtool` 讀 `XCTest` 向
SDK 詢問（`SwiftPM+DeploymentLoader.swift:106-131`）；沒宣告 `platforms:` 的 package
用寫死的表（`Sources/SwiftPM/SwiftPM+Deployment.swift:35-44`）；asset symbols 退回自己
的常數（`Codegen+AssetSymbols.swift:65-68`）。

已同意：由一個 resolver 回答所有呼叫者，順序是「使用者給的值，再來是 Xcode 專案設定，
最後是 SDK」；SDK 的值讀自 `SDKSettings.plist`
（`SupportedTargets.<sdk>.MinimumDeploymentTarget`），取代寫死的表。生成的 workspace
可能用比生成時更舊的 Xcode 建置，因此寫進去的值也必須在那裡成立。

待決定：使用者如何給值。Bazel 自己的 `--ios_minimum_os`（寫在 `user.bazelrc` 或命令列）
只影響單獨建置的 library；bundle rule 的 `minimum_os_version` 會透過 rules_apple 的
transition 取代它（`apple/internal/transition_support.bzl:434-454`、`:546-551`）。同樣
待決定：專案沒設定時用 SDK 的最低版本還是預設版本，以及使用者的值是覆蓋所有 target 還是
只拉高較低的。

### D5. `Commands.xcrun` 跑的是兩個不同的 `xcrun` — #241

`Commands+Xcrun.swift:12` 用 `/usr/bin/xcrun`；`:17` 與 `:22` 透過 `PATH` 找 `xcrun`。
已決定：一律用絕對路徑，和 `xcodebuild` 一樣。

### D6. `SwiftPM+Manifest.swift` 擁有兩件事 — #242

model（`:15-1055`）和容錯 decoder（`:1056-1316`）放在同一個檔案。已決定：decoder 原封
不動移到同一 target 的 `Sources/SwiftPM/SwiftPM+Tolerant.swift`。`SwiftPM` target 本來
就只放 model，維持一個 target。

### D7. 待決定：各平台的 rule factory

同一平台內有些 factory 完全相同（`ios_framework` 與 `ios_static_framework`）；跨平台的
屬性清單則不同，與 rules_apple 的 rule 一致（`tvos_static_framework` 沒有
`families`、`hdrs`、`strings`；`ios_application` 有 19 個參數，`tvos_application` 10
個）。從程式看不出某個屬性是刻意不放還是漏掉。

### D8. `RepoEnumCore` 的 GitHub client 重複 — #243

`GitHubTagClient`（`RepoEnumCore.swift:346`）與 `GitHubReleaseClient`（`:422`）重複了
header、`GITHUB_TOKEN` 讀取、錯誤處理、分頁與強制解包的 URL。已決定：共用一個分頁請求，
在 C6 之前完成。

### D9. 靜態的預建 framework 被當成動態匯入 — #244

`Bazel+PrebuiltBUILD.swift` 只看副檔名選擇 `apple_dynamic_framework_import` 與
`apple_dynamic_xcframework_import`，SwiftPM 那邊則會讀 Mach-O header
（`SwiftPM+Binary.swift:205-250`）。已決定：共用這個判斷，靜態 binary 改用
`apple_static_framework_import` 與 `apple_static_xcframework_import`。

### D10. `Roadmap` 指的是輸出的目錄配置 — #245

`Bazel.Roadmap` 建出 `docs/Roadmap.md` 描述的目錄樹。已決定：在 #230 之後，把它、相關
helper 與文件改名為 `Layout`。

## E. Bazel 版本跟進

### E1. 釘住的版本落後最新穩定版 — #246

2026-12-15 的最新穩定版：

| Module | 目前釘住 | 最新 |
|---|---|---|
| Bazel | 9.2.0 | 9.3.3 |
| rules_apple | 5.4.0 | 5.5.0 |
| rules_swift | 4.2.2 | 4.4.0 |
| apple_support | 2.12.0 | 2.13.0 |
| rules_cc | 0.2.28 | 0.2.30 |
| rules_shell | 0.8.0 | 0.10.0 |
| buildifier | 10.1.0 | 10.3.0 |

Bazel 9.4.0 仍是候選版，不採用。

### E2. cache 旗標沒有作用到 `query` 與 `mod` — #247

`cache.bazelrc` 把旗標寫在 `build` 底下（`BazelizeConfiguration+Cache.swift:50,54`）。
`fetch` 與 `info` 會繼承 `build` 的選項；`query` 與 `mod` 不會，下載會進到 Bazel 預設的
repository cache。已決定：改寫在 `common` 底下。

### E3. 以 `--mode=` 作為 build mode 的別名 — #248

Bazel 9 的 `MODULE.bazel` `flag_alias()` 讓 `--mode=Debug` 代表 `--//:mode=Debug`
（`Bazel+RootBuild.swift`、`Bazel+BazelRC.swift:35`）。已決定：在既有的
`--config=<name>` 寫法之外加上它。

### E4. 重新產生會覆寫 `.bazelignore` — #249

`Plugin+SwiftPM.swift:268-271` 透過 `Kit.swift:313-316` 寫入 `.build`，會取代整個檔案，
使用者自己加的項目因此消失。已決定：比照 `.bazelrc`，保留既有內容並確保 `.build` 只
出現一次，並在 `AGENTS.md` 寫明這個檔案的擁有者。不採用 `REPO.bazel` 的
`ignore_directories()`。

### E5. 待實驗：`--file_write_strategy=remote`

Bazel 9.4.0rc1 新增：building without the bytes 時，file-write action 的輸出留在 remote
或 disk cache。9.4 之前沒有這個旗標，寫了會讓每個指令失敗。等 9.4 正式發布並依 E1 的流程
升級後再評估：有 remote cache 時自動寫入、提供成 cache 選項，或交給 `user.bazelrc`。
