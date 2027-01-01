# TODO（中文版）

英文版：[TODO.md](TODO.md)。兩份內容相同。

bazelize 在 Xcode 與 SwiftPM 兩邊的待辦。支援的套件形狀、fixture 覆蓋範圍與已知限制
記載於 [SwiftPM 文件](docs/SPM_ZH.md)與 [fixture 指南](spm/README.md)；真實 app 的
lane 說明見 [Compatibility](docs/Compatibility_ZH.md)。

依「使用者最先踩到什麼」排序。已完成、決定不做或交給使用者的項目會移除，紀錄在 git
歷史與 issue。項目編號是其他文件與 issue 會引用的識別碼，所以不重新編號、也不重用，
缺號是正常的。標示「待實驗」的項目是實驗：處理掉它的 pull request 會一併移除該項。
標示「待決定」的項目還沒有共識的方向，因此還沒有 issue。標示「低優先度」的項目先記錄
以免遺漏，其他項目處理完之後才會處理。

上游已宣布、尚未發生、會改變 Bazelize 比對基準的變化，記錄在 [Upstream](docs/Upstream_ZH.md)；
發生之前它們不是待辦。

## A. 產生器行為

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

### A17. Linker flag 殘留 Xcode toolchain 變數 — [#273](https://github.com/XCodeBazelize/Bazelize/issues/273)

`OTHER_LDFLAGS` 可能以 `-L$$(DT_TOOLCHAIN_DIR)/usr/lib/swift/macosx` 傳入產生的
rule。靜態預建 fixture 可建置並輸出 `42`，但 ld 會警告該字面值搜尋路徑不存在。
在為 Bazel 跳脫前解析可支援的 build-setting 與 toolchain 引用，保留 symbol 中的
字面值 dollar sign，並回報仍無法解析的引用。可執行的驗收條件已記錄於 issue。

### A18. 依 configuration 而異的 build setting 被壓成單一值 — [#275](https://github.com/XCodeBazelize/Bazelize/issues/275)

`OTHER_CFLAGS[config=Debug]` 與 `[config=Release]` 這類設定，在產生的 rule 中只剩一個值，
也沒有任何產生的 target 對 `//:Debug` 或 `//:Release` 做 select。`--mode`、`--config`、
`--//:mode` 都會設定 `//:mode`，但都不會改變 compiler 或 linker 輸入。應將不同的值以對
configuration setting 的 `select()` 輸出；可執行的驗收條件已記錄於 issue。

### A21. Build setting 的 `$(inherited)` 丟掉下層的值 — [#301](https://github.com/XCodeBazelize/Bazelize/issues/301)

Xcode 把 `$(inherited)` 換成下一層（target xcconfig、target、project xcconfig、project、
預設值）同一個 setting 的值。`BuildSettings.merged(with:)` 與
`ConfigListLoader.resolvedSettings` 卻是整個取代，`BuildSettings.words` 再刪掉這個標記，
所以 target 寫 `HEADER_SEARCH_PATHS = $(inherited) Vendor` 會無聲丟掉 project 層的項目；
所有 list setting 都受影響，包括 `MTL_*`。合併時應把標記換成下一層的值；可執行的驗收
條件已記錄於 issue。

### A23. 帶 `Skills.skillsbundle` 的 app 無法 `bazel build` — [#310](https://github.com/XCodeBazelize/Bazelize/issues/310)

Bazelize 把 Xcode 的 skills bundle 當成 folder reference 放進 `structured_resources`，
而 rules_apple 5.5.0 在 analysis 階段拒絕任何原始 `.skillsbundle` 資源；產生時不會輸出
任何訊息。[App Skills 實驗](experiments/app-skills/README_ZH.md)顯示，以 bundle 的
`Skills/*/SKILL.md` 建立 `apple_skills_bundle`，放進 app 的 App Intents library 的
`aspect_hints`，對一個 iOS Simulator app 可得到與 Xcode 27.3 相同的已編譯
`Skills.skillsc`。支援它需要：把 bundle 移出 resources、掛到帶 App Intents hint 的
library（依 E7 得不到 hint 的 target 在執行結束時點名），並限制在 Xcode 27.3 以上的 iOS、
macOS、visionOS。是否支援尚未決定。

### A19. 低優先度：不接受 `.xcworkspace` 作為輸入 — [#282](https://github.com/XCodeBazelize/Bazelize/issues/282)

`--input` 只接受一個 `.xcodeproj` 或一個 Swift package。`Sources` 唯一讀取的 workspace
路徑是 `.xcodeproj` 內的 `Package.resolved`（`Plugin+SwiftPM.swift:191,201`），所以把多個
專案放在同一個 workspace、且某專案的 target 依賴另一專案 target 的 app，無法一次轉換。
應讀取 `contents.xcworkspacedata` 列出的專案並逐一載入，產生一個跨專案依賴能解析成
label 的 workspace；可執行的驗收條件已記錄於 issue。

### A20. 低優先度、待決定：從專案推導 root module 名稱

#228 移除 `module(name = "example")` 後，root module 是 `<root>`。名稱可以取自
`.xcodeproj` 名稱（A19 完成後為 `.xcworkspace` 名稱）或 `Package(name:)`，轉換成 Bazel
module 名稱的規則（小寫、合法字元、字母開頭），與 `bazel_dep` 撞名時不寫，且不寫
version；或由 `bazelize.yaml` 讓使用者指定。目前只有 `bazel mod graph` 會顯示這個名稱，
沒有需求之前不做。

### A22. 低優先度：Xcode 27 要求 Clang module 名稱唯一 — [#288](https://github.com/XCodeBazelize/Bazelize/issues/288)

同一次掃描看得到的兩份 module map 宣告同名 Clang module 時，Xcode 27 的 Swift dependency
scanner 可能報錯；先前的 scanner 會容忍（[Xcode 27 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes)，
Swift Compiler，136303612）。目前沒有已知的 Bazelize 輸入碰到。可能碰到的地方有兩處：
compatibility lane 與 CompareBundles 的 `xcodebuild` 端，以及 Bazelize 自己寫的 module map
（SwiftPM Clang header 鏡像、`systemLibrary` target、`Prebuilt/`），rules_swift 是否經過
同一個 scanner 尚未驗證。有輸入碰到時再處理；方向與可執行的驗收條件已記錄於 issue。

## D. 程式組織

### D2. 重建產生器擁有的目錄時吞掉錯誤 — #229

pull request #230。

### D3. SDK 查詢失敗被當成「沒有 SDK framework」 — #231

pull request #233。

## E. Bazel 版本跟進

### E5. 待實驗：`--file_write_strategy=remote`

Bazel 9.4.0rc1 新增：building without the bytes 時，file-write action 的輸出留在 remote
或 disk cache。9.4 之前沒有這個旗標，寫了會讓每個指令失敗。等 9.4 正式發布並依 E1 的流程
升級後再評估：有 remote cache 時自動寫入、提供成 cache 選項，或交給 `user.bazelrc`。

### E7. 等 rules_apple：App Intents hint 依宣告而非 import 加上 — [#240](https://github.com/XCodeBazelize/Bazelize/issues/240)

rules_apple 5.5.0 在帶 hint 的圖內沒有任何 intent 宣告時讓 bundle 失敗：metadata
processor 沒有輸出（`skipping writing output`），wrapper 接著排序不存在的
`version.json`。app 的 intent 全都屬於它嵌入的 framework 時也會失敗。因此 Bazelize 只為
語法上宣告了 intent 的 library 加 hint，rules_apple 會拒絕的圖則不加 hint，並在執行結束時
列出。base protocol 只在其他 module 可見（預建 binary、SDK interface 以外的 module）時，
其 conformance 沒有 metadata。rules_apple 之後的版本若接受沒有 intent 的圖，可放寬為
「import AppIntents 的 library 即加 hint」。

