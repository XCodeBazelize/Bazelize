# SwiftPM

## 目標

由 bazelize 自己產生專案裡 Swift package 的 Bazel 規則。以前是在 `MODULE.bazel`
裡宣告 `rules_swift_package_manager`（以下 rspm）、寫一份合成的 `Package.swift`，
package 的 BUILD 由 rspm 在 fetch 階段產生在 external repo 裡。

這份文件描述**輸出結構**、SwiftPM 概念到規則的對應，以及這次替換的分階段做法。
它只談產物形狀與責任邊界，不談實作細節。

## 為什麼要換

1. rspm 產出的 BUILD 有幾處對真實專案不夠用，當時用 4 個 vendored patch 補
   （`Patches/rspm-*.patch` + `single_version_override`），還得帶版本守門。
2. 我們被釘在 rspm 1.15.0：≥1.16 會把每個 SwiftPM target 轉場到它自己宣告的
   platform floor，然後在依賴宣告更高版本時 analysis 失敗——Xcode 從不這樣做。
   平台語義本來就是 bazelize 的主場，自己產生就不會打架。
3. Xcode target 的 header／resource／plist 處理已經在 bazelize 裡了，package
   target 走同一套才會行為一致。
4. 產物是簽入的檔案，出問題直接讀檔，不必追 repo rule。
5. 少一段 `bazel mod tidy` 補 `use_repo` 清單的流程。

代價：SwiftPM 的語義（traits、registry、binary target、plugin、macro）從此是
我們的責任；還沒做到的那一項——package 自己的 platform floor——寫在文件最後。

## 以前的輸出（rspm 版，作為對照）

```text
App/
├── MODULE.bazel              # bazel_dep(rules_swift_package_manager)
│                             # + swift_deps.from_package + use_repo(...)
│                             # + single_version_override(patches = …)
├── Patches/                  # vendored rspm patch（版本守門）
│   ├── BUILD
│   └── rspm-*.patch
├── Package.swift             # 給 rspm 讀的合成 manifest
├── Package.resolved          # 由 Xcode 的 Package.resolved 播種
├── config.bazelrc
├── traits.bazelrc            # 每個 package trait 一個 `--config`
├── BUILD
├── Prebuilt/                 # 專案自帶的 .framework/.a/.dylib（symlink）
└── Targets/<XcodeTarget>/
    ├── BUILD
    ├── Sources/              # 指向原始碼的 symlink 樹
    ├── Headers/<Module>/     # 扁平化 header 樹
    ├── Generated/            # BazelizeDefines.h、entitlements、asset symbols
    └── CopyFiles/<dest>/     # copy phase 目的地
```

package 的 BUILD 不在那裡，而在
`external/rules_swift_package_manager++swift_deps+swiftpkg_<name>/`。

## 輸出

輸入可以是 `.xcodeproj`，也可以是 `Package.swift`——直接傳進來的 package 會被當成
「一個什麼都沒有的 project 底下唯一那個本地 package」來載入，所以以下結構兩種輸入都
一樣。Package 輸入多出來的是自己的測試 targets：一個放原始碼、test-only 的
library，加上符合平台的 Apple test bundles。`bazel test //...` 在預設 macOS
host 會選到 `macos_unit_test`；明確指定 Apple Simulator target platform 時則選到
生成的 iOS、tvOS、watchOS 或 visionOS variant。列了 `.macCatalyst` 的 package 另外會
有 `<Target>_maccatalyst` variant，要用名稱指定（見下）。

```text
App/
├── MODULE.bazel              # 不再有 rspm
├── Package.swift             # 生成：宣告專案依賴的 manifest
├── Package.resolved          # input root 有檔案時連結它；否則只用 Xcode 的 pin
│                             # 初始化一次，後續歸 SwiftPM 管理
├── .bazelrc                  # 保留：使用者 flag 加上生成 rc 的 import
├── config.bazelrc            # 生成：configuration，以及 deployment floor——由專案
│                             # 自己的 target 決定；直接傳 package 時則取該 graph 的 floor
├── traits.bazelrc            # 生成：每個 package trait 一個 config
├── languages.bazelrc         # 生成：每個 localization 一個 config
├── cache.bazelrc             # 生成：由 `bazelize.yaml` 與 CLI 產生的 cache flag，每次
│                             # 重寫；`user.bazelrc` 仍歸使用者所有
├── user.bazelrc              # 選用，使用者所有；最後載入以覆寫生成設定
├── .bazelignore              # 把 SwiftPM 的工作目錄排除在 Bazel 之外
├── .bazelversion
├── BUILD
├── lint.sh                   # 回報固定版本 buildifier 的全部 warning
├── lint-ci.sh                # 執行會影響行為的 warning allowlist
├── format.sh                 # 同一支 buildifier，改寫成它的格式
├── plugins.sh                # 進入 Bazel 建出的 SwiftPM plugin host
├── plugin-host.swift         # 由 Bazel 編成 `//:plugins` 的 host
├── plugin-plan.json          # plugin request 與 runfile 路徑
├── tools/                    # Bazel 原生的 workspace 查詢指令
├── Prebuilt/
├── Targets/<XcodeTarget>/    # 完全不變
└── Packages/                 # ★ 新增
    ├── BUILD                 # trait flag、config_setting 與它們的 group
    ├── swiftpm_resource_bundle.bzl   # 將 macOS resource bundle 實體化為目錄
    ├── swiftpm_dynamic_library.bzl   # dynamic library product 背後的規則
    ├── swiftpm_plugin_tools.bzl      # 以 host 設定建置 plugin 與其 tool
    └── <PackageName>/
        ├── BUILD             # 該 package 全部 target 的規則（我們產生）
        ├── Generated/        # resource bundle accessor、module map、plist
        ├── Sources/<Target>  # 指向該 target 原始碼的 symlink
        └── Artifacts/<Target>/<Name>.xcframework   # binary target，或它帶的
                                                    # `.artifactbundle`
```

`Patches/` 整組消失。

生成時會保留 workspace root 與既有的 `.bazelrc` 內容，並確保每條生成 rc 的
import 只出現一次。`Targets/`、`Prebuilt/`、`Packages/` 由生成器管理、每次整棵
重建；專案自己管理的檔案應放在 root。

### 這個 workspace 可以被問什麼

| 指令 | 做什麼 |
|---|---|
| `bazel run //:plugins` | 讓 Bazel 建這個 workspace 的 build tool plugin 與它們的工具、執行它們，把產生的檔案寫回 `Packages/*/Generated/` |
| `bazel run //:lint` | 下載該 host（`uname -s` 與 `uname -m`）對應的固定版本 buildifier、驗證 checksum，並回報全部生成 Starlark warning |
| `bazel run //:lint-ci` | 只檢查經審核、會影響行為的 warning category，作為 repository 的 CI 規則 |
| `bazel run //:format` | 同一支 buildifier，把那些檔案改寫成它的格式 |
| `bazel run //tools:list-config` | 這個 workspace 定義了哪些 `--config=<name>`，以及每次 build 一定會拿到的 flag |
| `bazel run //tools:list-trait` | 它的 package 宣告了哪些 trait、哪些是開的，以及切換各自要用哪個 `--config` |
| `bazel run //tools:list-language` | 它的 package 與 target 帶了哪些 localization，以及挑一個要用哪個 `--config` |

Lint、format、plugin 與清單指令都是產生出來的 target。Bazelize 會直接依照固定
版本 buildifier 的標準格式寫出 Starlark。`//:lint` 提供完整報告；`//:lint-ci`
只讓 `constant-glob`、`duplicated-name`、`no-effect`、`return-value`、
`uninitialized` 與 `unreachable` 失敗。Buildifier 只有 warning category，沒有
嚴重度；新 category 必須先審核，才可加入 CI 規則。兩個指令都不因排版差異失敗。
`//:format` 可重寫生成後被修改的檔案。
`//:plugins` 用 Bazel 建 host、plugin 與工具，接著完全從它們的 runfiles
執行，不會再去 `PATH` 找 `bazelize`。清單答案來自產生 package rules 時使用的
同一份 resolved workspace 與設定檔。產生的 `tools/bazel` wrapper 仍保留較短的
`bazel list config|trait|language` alias，其他指令則原封不動往下傳。

### package 的原始碼怎麼進來

每個 package——遠端或本地——都是這個 workspace 裡的一個目錄，裡面放我們產生的
`BUILD`，以及每個 target 一條指向 SwiftPM 既有原始碼的 symlink：

```text
Packages/SFSafeSymbols/
├── BUILD
└── Sources/
    └── SFSafeSymbols -> <workspace>/.build/checkouts/SFSafeSymbols/Sources/SFSafeSymbols
```

所以 target 的原始碼就是 `Sources/<Target>/**/*.swift`。本地 package 指向它
manifest 所在的位置，就地讀取。

這個選擇的性質：

- 和 `Targets/` 同一個形狀：symlink 樹加上旁邊產生的 `BUILD`，只有一套機制。
- 沒有 external repository，所以沒有 `use_repo` 清單，也不需要 `bazel mod tidy`。
- 解析仍然是 SwiftPM 的事：bazelize 跑 `swift package resolve`，再用
  `swift package dump-package` 讀每個 checkout 的 manifest——離線、而且橫跨
  依賴圖裡所有 tools version。
- 一個 target 一條 symlink（而不是整包 checkout 一條），checkout 其餘部分就不會
  進到 build 裡——package 可能自己帶 `BUILD` 檔。

另一個選項是每個遠端 package 產生一個 `git_repository`，用 `Package.resolved`
的 revision 釘住：那是 hermetic 的，但又把 external repo 帶回來，還會重抓一份
Bazel 手上已經有的原始碼。

生成的 `Package.swift` 宣告專案的 remote 與 local packages。Input root 有
`Package.resolved` 時會連結它；否則只有 output 尚無檔案時才用 Xcode 的 pin 初始化，
後續 pin 由解析流程管理。Xcode 輸入會在 output 跑 `swift package resolve`，把
`.build/checkouts` 還原在那裡；package 輸入則在原始 package root 跑，原始碼來自該處的
`.build/checkouts`，而且解析 root 才會抓到只有測試使用的依賴。新 clone 或清掉 `.build`
之後，也要在同一個目錄解析。Bazel 不讀這些 manifest 或 pin；以前的 rspm 才需要
`swift = "//:Package.swift"` label，module extension 每次評估都在它所在目錄跑 SwiftPM。

### SwiftPM 由誰執行

每一步 SwiftPM 都是使用者安裝的 toolchain 的 `swift` 指令：`swift package resolve`
取得 checkouts、每個 checkout 一次 `swift package dump-package` 讀 manifest。不是
libSwiftPM——本 package 現在完全不依賴它。

建置 Bazelize 本身需要 Swift 6.4 以上（Xcode 27 世代），建置出的工具需要 macOS 27：
`dump-package` manifest、plugin 訊息與其他 JSON 都經由 swift-serialization 處理，
而它需要 macOS 27。YAML 設定仍以 Yams 讀取。CI 使用 ARM `xcode-27`
image 並明確選定 Xcode 27.2；SwiftPM build、test、run 指令使用其預設的
`swiftbuild`，沒有 build-system override。消費端 fixture manifest 保留各自的
tools version。

- 這兩步就是 SwiftPM 在這裡剩下的全部：build tool plugin 由 bazelize 產生、
  Bazel 建置的 host 執行，所以產生流程沒有任何一步需要 SwiftPM 的 build system。
- 要依賴它就得釘一個對上 toolchain 的 branch，而 libSwiftPM 自己聲明 API 不穩定、
  隨時可能改。`dump-package` 的 JSON 橫跨依賴圖裡所有 tools version，而且只被解碼成
  產生器真正要讀的那幾個欄位。
- 成本量過了：一份 manifest 0.6 秒，18 個 checkout 共 10.8 秒。改成併發
  更慢而不是更快——同時跑八個是 14.5 秒，和共用 manifest cache 的競爭一致——所以迴圈
  維持序列。語料裡一個 app 大約十個 package，那六秒就是換成一次 `loadPackageGraph`
  能省下的全部。

### Label 命名

所有 package product——遠端或本地——在 `Targets/*/BUILD` 裡都是同一個形狀：

| 對象 | 之前 | 現在 |
|---|---|---|
| 遠端 package 的 product | `@swiftpkg_sfsafesymbols//:SFSafeSymbols` | `//Packages/SFSafeSymbols:SFSafeSymbols` |
| 本地 package 的 product | `@swiftpkg_account//:Account` | `//Packages/Account:Account` |

目錄名取人看得懂的 package 名（remote 用 URL 最後一段去掉 `.git`，local 用
目錄名），所以 `//Packages/GRMustache.swift:Mustache` 這種帶點的名字也成立。

不論規則是誰產生的，product 就是這個 label——這也是這次替換只動 `Packages/` 的
原因：label 形狀先落地（當時是指向 rspm 的 alias），之後換成規則本體，沒有任何
target 的 `deps` 需要改。測試也不釘 package 的規則是怎麼產生的。

## SwiftPM 概念 → 產出的規則

| SwiftPM | 產出 |
|---|---|
| Swift target | `swift_library` |
| clang target（C/ObjC/C++） | `objc_library` + `swift_interop_hint`，package 沒帶 module map 時我們產生一份 |
| 同一個 target 內 clang 加 Swift（tools version 6.5 以上） | `mixed_language_library`：Swift 與 C 系兩半互相看得到的單一 module，Swift、C 系或跨 package 的使用端都只 import 一次；混合的 executable 或 macro target 會被回報，因為它的 C 系原始碼不會被編譯 |
| system-library target | `cc_library` + `swift_interop_hint`，用 package 自己帶的 module map |
| binary target（xcframework） | `apple_dynamic_xcframework_import` / `apple_static_xcframework_import` |
| binary target（artifact bundle） | `native_binary`，取 bundle 宣告的 triple 裡本機跑得動的那個 variant |
| binary target（遠端 artifact） | SwiftPM 解壓到 `.build/artifacts`，bazelize 再連結成 `Artifacts/<Target>/`，然後同上 |
| executable target | `swift_binary` |
| 傳進來那個 package 的測試 target | 一個 testonly 的原始碼 library（`<Target>_library`）：`swift_library`，target 混合語言時是 `mixed_language_library`，target 裡沒有 Swift 時則是 `objc_library`——再加上 macOS、所有 Apple Simulator，以及 package 列了 `.macCatalyst` 時的 Mac Catalyst（`<Target>_maccatalyst`）test variants，以及 build-only 的 iOS／tvOS／watchOS／visionOS device bundles；各 variant 的 `minimum_os_version` 取該 package 對該平台要求的版本。只有 macOS bundle 會帶上它所用到的 dynamic library product 的 dylib（放在 `Frameworks`） |
| executable product | `alias` 指向該 target 的 binary |
| library product，automatic 或 `.static`，單一 target | `alias` |
| library product，automatic 或 `.static`，多個 target | `swift_library_group` |
| library product，`.dynamic` | `cc_binary(linkshared)` 建出 `lib<Product>.dylib`、對它的 `cc_import`，以及以 product 名稱命名的 `swiftpm_dynamic_library` facade：使用端用各 target 的 module 編譯，只連結那份 dylib |
| `.process` / `.copy` resources | `apple_resource_bundle` + `Generated/<Target>ResourceBundleAccessor.swift`；C 系 target 則是一組 `.h`/`.m`；macOS configuration 下 bundle 改由 `macos_bundle` 建成 `<Name>.bundle/Contents/{Info.plist,Resources}`，即 SwiftPM 與 Xcode 產出的結構，其他平台仍用 `apple_resource_bundle` 的扁平結構 |
| 被程式連結到的 target 的 resources | 實體化的 macOS bundle 目錄也放進該執行檔的 runfiles：`apple_resource_bundle` 只會傳給 Apple bundler，而 command line tool 沒有 |
| `.embedInCode` resources | `Generated/<Target>EmbeddedResources.swift`：把 bytes 變成 `PackageResources`，bundle 裡什麼都不放 |
| auto-discovered resources（xib／xcassets／xcdatamodel(d)／xcmappingmodel／metal／xcstrings／`.lproj`） | 同上；Core Data model 與 mapping model 由 bundler 編譯（`.mom`／`.momd`、`.cdm`）；有 `.metal` 時該 target 的 header 也一起進 resource group，因為 bundler 會把它們當 Metal header 編 |
| `defines` | `-D` flag，不用 `defines` 屬性——那會往每個下游傳；`.define("A", to: "1")` 是一個 flag：`-DA=1` |
| `headerSearchPath` | `includes`，而且該目錄被 `exclude` 丟掉時 header 仍然留作輸入 |
| `linkedLibrary` / `linkedFramework` | `linkopts` |
| `swiftLanguageMode` | `-swift-version`；沒有宣告的 package 以其 tools version 推出的模式編譯——那是 SwiftPM 的行為，不是編譯器的預設值 |
| `enableUpcomingFeature` / `enableExperimentalFeature` | `-enable-upcoming-feature` / `-enable-experimental-feature` |
| `defaultIsolation` | `-default-isolation <value>` |
| `interoperabilityMode` | `.Cxx` 給 `-cxx-interoperability-mode=default`；`.C` 什麼都不給，那本來就是編譯器的行為 |
| `cLanguageStandard` / `cxxLanguageStandard` | `-std=`，看 target 實際寫的是哪種語言；同時編 C 與 C++ 的 target 兩個都不給，並具名回報——一條規則只有一個 `-std` |
| `strictMemorySafety` | `-strict-memory-safety` |
| `unsafeFlags` | `copts` |
| 外部依賴的 Swift warning | `-suppress-warnings`，不套用該依賴的 `treatAllWarnings` / `treatWarning` 設定；root 與本地 path package 保留自己的 warning 控制，與 SwiftPM 一致 |
| build tool plugin（自己的 package） | host、plugin 與工具都由 Bazel 建置並執行（`bazel run //:plugins`）；它寫出來的東西由規則 glob 進「要求它的那個 target」 |
| build tool plugin（依賴的 package） | 不執行；結束時把該 plugin 的名字講出來 |
| command plugin | 按需執行的 `sh_binary` wrapper：`bazel run //Packages/<Package>:<verb> -- <arguments>` 透過 workspace host 執行 Bazel 建置的 plugin；與 product 名稱衝突時重複加上 `_command` 直到唯一。會印出要求的權限，不以 sandbox 限制它 |
| macro target | `swift_compiler_plugin`，並在宣告該 macro 的 target 上加 `plugins` |
| traits（SE-0450） | 一個 trait 一個 `bool_flag`，預設值就是 manifest 解析出來的結果，旁邊配一個會把它打開的 `--config=<Package>.<Trait>`；開著的 trait 會為該 package 的 Swift 原始碼定義同名條件，跟 SwiftPM 一樣 |
| setting 或依賴上的 `.when(platforms:)` | 變成掛在 `@platforms//os` 上的 `select`，由 build 當下的 target platform 決定；多個 platform 產生 `config_setting_group`，Mac Catalyst 另外比對 Apple support 的 Catalyst constraint |
| setting 或依賴上的 `.when(traits:)` | 變成掛在該 trait flag 上的 `select`；條件寫了多個 trait 就產生 `config_setting_group` |
| setting 上的 `.when(configuration:)` | 變成掛在 Bazel compilation mode 上的 `select` |

混合語言 target 支援無條件的 `bridgingHeader`；有條件的則回報、不產生。
`spm/MixedLanguage` 用 SwiftPM 與 Bazel 檢查單一 module 的 import、callback 與下游
使用端。它的 CI job 使用 ARM `xcode-27` image 並明確選定 Xcode 27.2，Swift 低於
6.5 時會跳過 fixture，不會為了取得這部分 coverage 安裝較新的 toolchain。
Xcode 27.2 的 Swift 6.4 會跳過此 fixture。

### 選擇 package test 平台

Host platform 維持預設值，因此在受支援的 macOS host 上，既有 command 與 test labels
仍維持 macOS 行為：

```sh
bazel test //...
```

透過 Bazel 的 target-platform flag 選擇生成的 Simulator variant：

```sh
bazel test //... --platforms=@apple_support//platforms:ios_sim_arm64
bazel test //... --platforms=@apple_support//platforms:tvos_sim_arm64
bazel test //... --platforms=@apple_support//platforms:watchos_arm64
bazel test //... --platforms=@apple_support//platforms:visionos_sim_arm64
```

平台專用的 test labels 是實作細節。`target_compatible_with` 會讓 wildcard expansion
跳過其他 variants。每個 variant 使用各自的 Apple bundle rule 與 platform
transition。iOS variant 使用 rules_apple 的 runner。rules_apple 5.2.0 刻意沒有實作
tvOS、watchOS 與 visionOS runners，因此 Bazelize 會生成 runner：啟動可用的
Simulator，再把 test bundle 交給 `xcodebuild test-without-building`。

GitHub-hosted runner 有尚未解決的 visionOS Simulator attach／boot 問題
（[actions/runner-images#13129](https://github.com/actions/runner-images/issues/13129)），
而且 CI 完全不啟動 Simulator。它會執行 macOS 與 Mac Catalyst variants，只編譯
visionOS Simulator variant 與 iOS、tvOS、watchOS、visionOS 的 device bundles
（`.github/workflows/platform-builds.yml`）；Simulator 的 runtime coverage 請在本機
執行上面的指令。

Mac Catalyst 不是 Bazel platform：apple_support 雖定義了它的 target environment，卻
沒有提供 Catalyst platform 或 Swift/C++ toolchain，rules_apple 也沒有 Catalyst
unit-test rule。因此列了 `.macCatalyst` 的 package，其測試 target 會得到
`<Target>_maccatalyst` rule，它 transition 到 macOS toolchain 並使用 `macabi`
triple；wildcard 不會建置它，要用名稱指定：

```sh
bazel test //Packages/Platform:PlatformTests_maccatalyst
```

README 的「Mac Catalyst」一節說明這個 rule 與它尚未帶過去的部分。實機執行則需要已連線
並完成 provisioning 的裝置與 device runner。Bazelize 會提供 device bundles，讓 build
驗證是真的、又不會假報 runtime test：

```sh
bazel build //Packages/Package:Tests_ios_device_bundle \
  --platforms=@apple_support//platforms:ios_arm64
bazel build //Packages/Package:Tests_tvos_device_bundle \
  --platforms=@apple_support//platforms:tvos_arm64
bazel build //Packages/Package:Tests_watchos_device_bundle \
  --platforms=@apple_support//platforms:watchos_device_arm64
bazel build //Packages/Package:Tests_xros_device_bundle \
  --platforms=@apple_support//platforms:visionos_arm64
```

同一個 `.when` 裡的不同維度會產生 `match_all` 的
`config_setting_group`：例如 iOS debug setting 必須同時符合 iOS constraint 與
debug compilation mode。沒有對應 Bazel constraint 的 platform 名稱，會保留在一個
任何產生出的 target platform 都不會帶的條件後面；產生時會回報這個限制，而不是把
該值誤當成無條件套用。

每個產生的 `swift_library` 都對齊兩個 SwiftPM 行為：`alwayslink`，因為 SwiftPM
一律整份連結 package library；還有 `always_include_developer_search_paths`，
`RxTest` 這種測試輔助 library 就是靠它找到 XCTest。每個產生的規則另外都標
`manual`：package target 是透過會轉場到某個平台的 bundle 規則建起來的，wildcard
pattern 不該把 iOS-only 的 package 拿去編 host。

C 系 target 的公開 header 會連結到一個產生出來的 interface 目錄，module map 就放在
同一層，而那個目錄就是 header search path。clang 只在「找到 header 的那個目錄」找
`module.modulemap`，所以 map 必須和 header 同層，而 checkout 不是我們能寫的地方。

module map 決定 C 系模組叫什麼。沒有它，模組名會由 label 推導出來，原始碼就沒辦法
用自己寫的名字 import；package 自己帶的 map 優先，因為那是它想提供的介面。用 header
search path 找得到，是每個消費端都能解到模組的原因——Swift 或 C 系、同一個 package、
別的 package、或 Xcode target 都一樣，因為只有 Swift 端的模組是規則給的。

package 的原始碼是一個 target 一條 symlink，checkout 其餘部分不會進 build；
`.bazelignore` 也把 SwiftPM 的工作目錄排除在外。兩件事同一個理由：package 可能
自己帶 `BUILD` 檔，Bazel 會把它當成這個 workspace 的 package 去載。

package 自己宣告的 platform floor 是**故意忽略**的——逐 package 遵守它，正是把
我們釘在 rspm 1.15.0 的那個行為。代價寫在下面階段 2 的結果裡。

## 階段 0 的結果（已量測）

語料：12 個 app 目前展開出的 **119 個 package／208 個非測試 target**（讀 rspm
產生在 external repo 裡的 `dump.json` 與 `desc.json`，也就是
`swift package dump-package` 與 `describe` 的輸出）。

### target 種類

| module type | 數量 |
|---|---|
| SwiftTarget | 170 |
| ClangTarget | 50 |
| BinaryTarget | 2 |
| SystemLibraryTarget | 2 |
| PluginTarget | 1 |

沒有 macro target，也沒有混合語言 target（SwiftPM 6.5 之前本來就不允許）。語料裡沒有任何
東西會「靠建起來」驗證 macro 或會產生原始碼的 plugin，這兩件事由
`spm/` 守著——一個主題一個 package，測試只有在那件事產對了才會過。

### build settings（用到的 target 數／package 數）

| setting | targets | packages |
|---|---|---|
| `swift.enableUpcomingFeature` | 116 | 5 |
| `c.headerSearchPath` | 44 | 28 |
| `swift.strictMemorySafety` | 23 | 4 |
| `swift.enableExperimentalFeature` | 21 | 14 |
| `swift.define` | 14 | 4 |
| `swift.swiftLanguageMode` | 13 | 13 |
| `swift.defaultIsolation` | 10 | 10 |
| `c.define` | 6 | 3 |
| `linker.linkedLibrary` | 1 | 1 |
| `linker.linkedFramework` | 1 | 1 |
| `swift.unsafeFlags` | 1 | 1 |

### 其他形狀

- **resources**：32 個 package（`.copy` 37 處、`.process` 4 處）→ 需要 resource
  bundle 與 `Bundle.module` accessor。
- **manifest 形狀**：明列 `sources` 30 個 target、`exclude` 32、
  `publicHeadersPath` 33 → clang target 的檔案收集不能只靠慣例。
- **tools-version** 從 4.2 到 6.3 都有（最多的是 5.3，30 個）。
- **plugin 使用**：9 個 package，**全部是 SwiftLint**（`SwiftLintPlugin` 5 個、
  `SwiftLintPlugins` 4 個）——只做 lint，不產生原始碼。
- **plugin target**：只有 1 個，swift-argument-parser 的 `GenerateManual`，
  語料裡沒有人消費它。
- **binary target**：2 個（Sparkle 的遠端 xcframework、CodeEditLanguages 的本地
  `.zip`）。

### 這代表什麼

把「lint-only 的 build tool plugin 略過（印警告）」和「不產生沒人消費的 plugin
target」當成規則，語料裡**119 個 package 全部落在階段 1–2**：

| 階段支援的範圍 | 覆蓋 package |
|---|---|
| 純 Swift library、無 resource | 58 |
| ＋ clang／resources／binary／system | 61（累計 119） |
| macro、會產生原始碼的 plugin | 0（語料裡沒有；由 `spm/Macro` 與 `spm/BuildToolPlugin` 守著） |

每個 app 需要的最低階段（用各 workspace 的 `Package.resolved` 展開）：

| app | pins | 需要到 |
|---|---|---|
| Rectangle | 2 | 階段 2 |
| SwiftBar | 5 | 階段 2 |
| MonitorControl | 6 | 階段 2 |
| iina | 4 | 階段 2 |
| IceCubesApp | 20 | 階段 2 |
| VirtualBuddy | 6 | 階段 2（只差 argument-parser 的 plugin target 要略過） |
| UTM | 15 | 階段 2（同上） |
| PlayCover | 8 | 階段 2（同上） |
| CotEditor | 29 | 階段 2（＋SwiftLint plugin 略過） |
| CodeEdit | 34 | 階段 2（＋SwiftLint plugin 略過） |

也就是說：**macro 與真 plugin 可以整段延後**，階段 2 做完就能覆蓋全部語料。

## 階段 1 的結果（已量測）

這個階段只產生純 Swift 的 package target，由一個 flag 切換，預設仍是 rspm。還不
支援的種類會略過
並印警告，依賴它的 target 也一起略過：一個少了它要連結的 target 的 library，
比根本不存在更糟。

7 個原本綠燈的 macOS app 跑 `bazel build //...`：

| app | 結果 | 卡住的 target 種類 |
|---|---|---|
| stats | 建得起來 | — |
| MacPass | 建得起來 | — |
| MonitorControl | 需要階段 2 | Sparkle，binary target |
| SwiftBar | 需要階段 2 | Sparkle，binary target |
| Rectangle | 需要階段 2 | MASShortcut，clang target |
| iina | 需要階段 2 | GRMustache.swift 的 `GRMustacheKeyAccess`，clang target |
| VirtualBuddy | 需要階段 2 | BuddyKit，clang target |

每個失敗都是「少了一種 target 種類」，不是規則產錯：唯一解不到的 label 就是
那些指向被略過 target 的 product。

## 階段 2 的結果（已量測）

語料裡 package 會用到的每一種 target 都會產生了：C 系、帶 resource、binary、
system library，加上原本的 Swift。

跑 `bazel build //...`，再啟動 app：

| app | 結果 |
|---|---|
| MonitorControl、SwiftBar、stats、Rectangle、MacPass、iina、VirtualBuddy | 建得起來也跑得起來 |
| CodeEdit | package 全部建得起來；app 自己的原始碼被 Swift 6.4 擋下 |
| CotEditor | package 全部建得起來；app 自己的原始碼被 Swift 6.4 擋下 |
| IceCubesApp | package 全部建得起來；app 自己的原始碼和 iOS 27 SDK 撞名（`SwiftUI.Document`） |
| UTM | package 都建得起來；app 本身需要預先 build 的 sysroot，另有一處原始碼靠 Xcode 的 project headermap 用檔名 include header |
| PlayCover | `swift package resolve` 在 package 自己的 manifest 上就失敗 |

沒建起來的四個，失敗點都不在我們產生的東西裡：三個是自己的原始碼碰上更新的
compiler 與 SDK，一個是上游 manifest。

### 平台版本

package 會宣告自己支援的平台版本，SwiftPM 編它的 target 時取「自己宣告的」和
「使用端的」之中較高的那個。bazelize 一律用專案的 deployment target 編所有 package
target：版本存在於「拉它進來的 bundle 規則」的 platform transition 裡，library
規則本身沒有版本這個屬性。逐 target 遵守它，正是 rspm 依賴當時被釘在 1.15.0 的
原因——之後的版本會把每個 target 轉場到它自己的 floor，然後在依賴宣告更高版本時
analysis 失敗。

package 要求的版本還是會算出來，算法和 SwiftPM 一樣：

1. manifest 的 `platforms:` 對該平台宣告的值；
2. 沒宣告就用 SwiftPM 建該平台的最低版本——macOS 12、iOS 與 tvOS 15、watchOS 9、
   visionOS 1、Mac Catalyst 15、DriverKit 21；
3. 專案有建該平台但沒寫版本時，問已安裝的 SDK：它附的 `XCTest` 的 deployment
   target，就是 SwiftPM 問同一個問題的方式。

算出來的值會和「專案自己的 target 之中最低的 deployment target」比。package 要求
更高時，會在執行結束時把兩個版本一起講出來——不然失敗會以「別人原始碼深處的
availability 錯誤」的形式出現。

「用 package 要求的版本去編它」並不是解法，因為 SwiftPM 自己也不這樣做——它直接拒絕
這張圖：

```text
error: The package product 'Dep-product' requires minimum platform version 14.0
for the macOS platform, but this target supports 12.0
```

為較新平台建出來的模組，較舊平台不能 import（Swift 也是直接報錯），所以唯一的解法
是專案拉高自己的 deployment target，或 package 降低它宣告的版本。把「是哪個 package、
哪兩個版本」講出來，就是這件事的全部。

同一個實驗也顯示 SwiftPM 比較之前會把**兩邊**都拉到它自己的最低版本（上面那個專案
宣告 macOS 11，錯誤訊息裡是 12），所以「沒宣告」的 package 永遠不會是圖被拒絕的原因。
因此這裡只回報 manifest 明確宣告的版本。

### build tool plugin

plugin 會讀 package 目錄下任何它想讀的檔案，而且產物是塞進**使用它的那個 target**，
不是塞回自己。`spm/BuildToolPlugin` 就是這個形狀：plugin 用的工具是同一個 package 的
executable target，它讀 package 根的一個 `.tb` 檔——那個檔不屬於任何 target，還被
`exclude` 掉——然後為這個 package 的測試 target 產生一份原始碼。

要把這些告訴 Bazel，就得知道「只有 plugin 能產生」的那些 command；而 plugin 產生它們
走的是 SwiftPM 的私有協定：host 透過 pipe 向 plugin 要 build command，請求裡帶著整張
package graph，用 SwiftPM 自己的 `HostToPluginMessage` 格式。

plugin 本身是一個對著 toolchain 的 `PackagePlugin` 編譯的 `swift_binary`，而那個
module 在哪裡並不是用「產生 workspace 那台機器的路徑」寫死的：`copts` 用
`__BAZEL_SWIFT_TOOLCHAIN_PATH__`，由 `rules_swift` 的 worker 換成該 action 解析到的
toolchain；`linkopts` 用 `__BAZEL_XCODE_DEVELOPER_DIR__`，由 `apple_support` 的
`wrapped_clang` 換成 `DEVELOPER_DIR`。所以 plugin 是對著「跑這次 build 的那個
Xcode」編的——跟 workspace 裡每個 `swift_library` 用的是同一個——而不是對著「產生
workspace 的那個 Xcode」。

所以這個 workspace 自己帶一個 host。bazelize 寫出 `plugin-host.swift`——只實作
build tool plugin 會用到的那段 wire protocol——以及 `plugin-plan.json`，裡面一個
plugin 執行一筆 request。host、plugin 與 plugin 的工具都由 Bazel 建；
`bazel run //:plugins` 從它們的 runfiles 逐筆執行，plugin 寫出來的東西直接落在
`Packages/<Package>/Generated/<Target>Plugin/`。產生流程結束時會自動跑一次。協定屬於
toolchain，所以解不開的訊息會如實回報，而不是被當成「沒有 command」。

這些檔案按 SwiftPM 自己的分法交給「要求該 plugin 的那個 target」：

- target 自己編的副檔名（Swift target 的 `.swift`、C 系 target 的 `.c`/`.m`/…）進
  `srcs`。
- header 既不編也不打包，它是「它旁邊那份產生原始碼」的輸入——那份原始碼用檔名 include
  它，而 SwiftPM 也只允許這樣：手寫的原始碼 include 不到產生的 header。
- 其餘一切都是 resource，進該 target 的 resource bundle。只有 plugin 產生 resource 的
  target 也因此會有 bundle，和 SwiftPM 一樣。

換到什麼、付出什麼：

- plugin 的輸入完全不用宣告；`prebuildCommand` 寫出一整個目錄也不需要 tree artifact：
  跑完再 glob 就好。
- 產生的原始碼在「重跑 bazelize」時更新，不是在輸入改變時更新——這對 bazelize 寫出來的
  每個檔案本來都成立。
- 只對「專案自己 repository 裡的 package」這樣做。跑一次 plugin 等於用 Bazel 建一次
  host、該 plugin 與 plugin 自己的工具；對每個只做 lint 的依賴都建一次會讓產生工作
  癱掉，所以依賴的 plugin 是在結束時具名告知。
- 跑不起來也會具名告知：那個 target 少掉的是 plugin 該產生的檔案，而 Bazel 端的編譯
  錯誤只會提到那些檔案，不會提到 plugin。

## 分階段與通過條件

每一階段的通過條件都一樣：**12 個 app 至少維持現狀**（7 個綠的仍綠、blocked 的
理由不變），加上單元測試，以及 `fixture/iOS`、`spm/TargetResource`、`spm/Platform`
三個輸入各自「一次 run 寫出什麼」的 snapshot。

| 階段 | 範圍 | 目標 |
|---|---|---|
| 0 ✅ | 量測語料 | 見上 |
| 0.5 ✅ | `//Packages` facade（alias 指向 rspm） | 所有 app，label 形狀定案 |
| 1 ✅ | 純 Swift library target、`swiftLanguageMode`／`define`／upcoming・experimental feature／`strictMemorySafety`／`defaultIsolation`／`interoperabilityMode`／`unsafeFlags`；不支援的種類連同它的下游一起略過並警告；由一個 flag 切換，預設仍 rspm | 58 個 package 能單獨建起來 |
| 2 ✅ | clang target（`headerSearchPath`／`publicHeadersPath`／明列 `sources`／`exclude`／module map）、resources + `Bundle.module` accessor、binary target（遠端 xcframework 與本地 archive）、system library | 7 個綠燈 app 建得起來也跑得起來；另外五個的 package 全部建得起來 |
| 3 ✅ | macro target；逐 target 的平台版本（不需要做——SwiftPM 自己就會拒絕這種圖，所以回報就是答案）；build tool plugin 與 host 都由 Bazel 建置執行 | `spm/BuildToolPlugin` 的測試靠 plugin 產生的原始碼通過 |
| 4 ✅ | rspm 依賴、`Patches/`、版本守門與模式 flag 全部移除 | 7 個綠燈 app 建得起來也跑得起來 |

階段 4 是把另一條路整個移除，而不是留一個 flag：兩條路就是兩張依賴圖，而語料裡
每個 app 用自製產生器的結果都不比 rspm 差。

## Registry package

用 registry identity（`.package(id:)`）指名的 dependency，和其他 dependency 一樣會
產生規則。SwiftPM 把它解析成解壓在
`.build/registry/downloads/<scope>/<name>/<version>` 的 archive，所以規則指向的就是
磁碟上的那個目錄；package 目錄名用它被歸檔的 identity `scope.name`，dependency 寫該
identity 或裸名稱都解得到。

resolve 本身是 SwiftPM 的事，需要該 scope 設定好 registry。resolve 不成功的那次 run
會以已經解壓的內容繼續做完，並在結尾講出來，而不是安靜地少一個 dependency。

`spm/RegistryPackage` 有離線的 Bazel build/test CI lane。這個 repository 連不到任何
registry，所以 CI 把 fixture 簽入的 registry 內容放進生成 workspace 的
`.build/registry/downloads`，沿用 unit test 的設置，並跳過原生 SwiftPM build/test
對照。fetch、checksum 驗證與版本選擇因此不在覆蓋範圍內。
