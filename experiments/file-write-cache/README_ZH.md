# 實驗：`--file_write_strategy=remote`

[English](README.md) · Issue [#309](https://github.com/XCodeBazelize/Bazelize/issues/309) · TODO E5

Bazel 9.4.0 新增 `--file_write_strategy=remote` 與
`--template_expansion_strategy=remote`
（[release notes](https://github.com/bazelbuild/bazel/releases/tag/9.4.0)、
[bazelbuild/bazel#33016](https://github.com/bazelbuild/bazel/pull/33016)）。在
building without the bytes（BwoB）下，`ctx.actions.write` 與
`ctx.actions.expand_template` 的輸出改存進 disk 或 remote cache，不寫進輸出樹。本實驗在
Bazelize 決定要不要產生這組旗標之前，先在小型 workspace 上量測它的實際效果。Bazelize 本身
沒有改動：不動生成預設、YAML key、CLI 選項或 `user.bazelrc`。

## 執行內容

`workspace/` 是沒有外部依賴的 Bazel 9.4.0 module：

- `//:writes`：1000 個 `ctx.actions.write` 與 1000 個 `ctx.actions.expand_template`
  輸出，各 16 KiB，共 32,791,890 bytes。
- `//:digest`：把 2000 個檔案雜湊成 `digest.sha256` 的 genrule，是 `toplevel` build
  唯一會下載的輸出。它的命令很長，Bazel 會另寫一個 genrule script，也是可 remote 的
  file write（總共 2001 個 write）。
- `//:direct`：另外 20 + 20 個在命令列直接要求的 written file，用來觀察 top-level 要求如何
  影響策略。

`run.py` 把 workspace 複製到實驗自有的目錄，每次 build 都以
`bazel --ignore_all_rc_files --output_user_root=$WORK/output_user_root build
--repository_cache=$WORK/repository_cache …` 執行，使用者的 rc 檔與 cache 都不參與。cache
由實驗擁有，每次重複都重新建立：一個 `--disk_cache` 目錄，以及一個以 SHA-256 釘住版本、跑在
loopback 介面的本機 [bazel-remote](https://github.com/buchgr/bazel-remote) 2.6.4
server，經 gRPC 或 HTTP 使用。

每個情境分別以預設策略（*local*，不加旗標）與
`--file_write_strategy=remote --template_expansion_strategy=remote`（*remote*）執行。每次
build 前都在已啟動的 server 上先 `bazel clean`：

| 狀態 | build 前的 cache |
| --- | --- |
| cold | 空的 |
| warm | 剛由同策略的 cold build 填入 |
| seeded | 先由 seed 策略的上傳 build 填入，之後以 read-only 使用 |

| 情境 | cache | `--remote_download_outputs` | 說明 |
| --- | --- | --- | --- |
| bwob-toplevel-disk、bwob-minimal-disk | disk | toplevel、minimal | BwoB 開 |
| bwob-toplevel-grpc、bwob-minimal-grpc | gRPC | toplevel、minimal | BwoB 開 |
| bwob-toplevel-disk-grpc | disk + gRPC | toplevel | 兩種 cache 並用，即 YAML `cache` 兩個 key 都設時的產出 |
| bwob-off-disk、bwob-off-grpc | disk、gRPC | all | BwoB 關 |
| readonly-grpc-hit | gRPC | toplevel | 先由 *remote* build 填入，再以 `--noremote_upload_local_results` 使用 |
| readonly-grpc-seeded-by-local | gRPC | toplevel | 先由 *local* build 填入，再 read-only 使用 |
| readonly-grpc-miss | gRPC | toplevel | 空 cache，read-only |
| readonly-grpc-miss-disk | disk + gRPC | toplevel | 兩個 cache 都是空的，remote cache read-only |
| readonly-http-hit | HTTP | toplevel | 先由 *remote* build 填入，再 read-only 使用 |
| upload-rejected-grpc | gRPC | toplevel | bazel-remote `--max_blob_size 1024` 拒收每個 written file |
| no-cache | 無 | 預設 | |

每次 build 在 `results/results.json` 記錄：

- 由 build event protocol 取得的最終輸出 digest，以及 `digest.sha256` 在磁碟上時的內容（E1）；
- build 後輸出樹中 2000 個中間檔與 40 個 direct 檔實際存在多少、disk cache 新增的檔案數與
  bytes，以及 bazel-remote 的紀錄（E2）。它的 access log 記錄上傳（`cas_write`）、下載
  （`cas_read`）、action cache 查詢（`ac_hit`、`ac_miss`、`ac_put`）與 `FindMissingBlobs`
  找到的 digest（`cas_found`）。bazel-remote 不記錄找不到的 digest
  （[`findmissing.go`](https://github.com/buchgr/bazel-remote/blob/v2.6.4/cache/disk/findmissing.go#L172-L203)），
  而且每次 action cache hit 會自行檢查 3 個輸出 digest；
- 非 slim profile 中 `RemoteFileWriteStrategy.writeOutputToFile` 事件數：進入 remote 策略的
  write 數，包含退回本機寫入的情況。實際寫到哪裡由磁碟上的檔案判斷；
- Bazel 的 process 摘要（consumer 是 cache hit 還是在本機執行），以及每一行
  `WARNING: Remote Cache`；
- `bazel build` 呼叫的 wall clock（E3）。

`results/summary.md` 把以上整理成表，並列出每個情境、狀態與策略的完整命令（`$WORK` 代表工作
目錄；gRPC 與 HTTP port 每個 server 各自選定）。

## 重跑方式

```sh
python3 experiments/file-write-cache/run.py            # 10 次重複，約 15 分鐘
python3 experiments/file-write-cache/run.py --repeat 3 --scenario readonly-grpc-hit
python3 experiments/file-write-cache/run.py --summarize-only   # 由 results.json 重寫 summary.md
```

需要會依 `.bazelversion` 選版本的 `bazel` launcher（Bazelisk），第一次執行需要網路下載
Bazel 9.4.0 與 bazel-remote。釘住的 bazel-remote 下載只有 macOS arm64；其他平台請用
`--bazel-remote PATH`。`--work`（預設為系統暫存目錄下的一個目錄）存放 workspace 副本、
output root、cache、每次 build 的 stderr 與 BEP 檔；腳本會覆寫 `results/`。

## 結果

紀錄中的執行：10 次重複，Bazel 9.4.0、bazel-remote 2.6.4，macOS 27.2.1、Apple M3 Max
（`results/summary.md`）。

### E1：輸出一致

全部 470 次成功的 build（所有情境、狀態、策略及 seed build）回報相同的 `digest.sha256`
digest（`6595c234…f1be349`）、有下載時內容相同（`7479240c…dd1b58`），40 個 `//:direct`
檔的 digest 也都相同。其餘 10 次是會失敗的 *remote* no-cache build（見下）。

### E2：行為

| 情境、狀態 | local：磁碟上的檔案 | remote：磁碟上的檔案 | remote：cache 流量 |
| --- | --- | --- | --- |
| BwoB 開，cold（disk、gRPC，toplevel 與 minimal） | 2000 | 2000 | 每個 write 都存進 cache，再為 consumer 讀回：disk cache +2004 檔／32.9 MB；gRPC 2004 次上傳、2001 次下載，各 32.9 MB（`minimal`：存入 2044 個，33.6 MB） |
| BwoB 開，warm | 2000 | **0** | disk：無；gRPC：找到 2004 個 digest，無傳輸 |
| disk + gRPC，warm | 2000 | **0** | disk cache hit，但每個 write 仍向 remote cache 查詢（找到 2001 個 digest） |
| BwoB 關（`all`），cold 與 warm | 2000 | 2000 | 完全不進入 remote 策略（0 個事件） |
| read-only gRPC，由 remote build 填入 | 2000 | **0** | 找到 2004 個 digest，無上傳 |
| read-only gRPC，由 local build 填入 | 2000 | 2000 | cache 從未收到 written file：local 的 seed build 只上傳 3 個 blob，即 consumer 的輸出 |
| read-only gRPC，空的 | 2000 | 2000 | 無上傳；每個 write 都退回本機寫入 |
| read-only gRPC + disk cache，空的 | 2000 | 2000 | 每個 write 存進 disk cache（+32.9 MB），再為 consumer 複製回來 |
| read-only HTTP，由 remote build 填入 | 2000 | 2000 | 一個都找不到：Bazel 的 HTTP client 一律回報 digest 不存在（[`HttpCacheClient.java`](https://github.com/bazelbuild/bazel/blob/9.4.0/src/main/java/com/google/devtools/build/lib/remote/http/HttpCacheClient.java#L752-L755)） |
| 上傳被拒 | 2000 | 2000 | 2001 次上傳失敗，每次一行 `WARNING: Remote Cache: INVALID_ARGUMENT: Blob size … exceeds maximum allowed size 1024`；build 成功 |
| 無 cache | 2000 | build 失敗 | `No context of type FileWriteActionContext registered for requested value 'remote', available identifiers are: [local]`（exit 2） |

直接要求的 written file（`//:direct`）在 `toplevel` 下兩種策略都會落地，符合策略的下載判斷；
`minimal` 下 remote 策略也讓這 40 個檔不落地（事件數 2041，而非 2001）。consumer genrule 在
所有 warm、seeded build 都是 cache hit，在所有 cold build 都在本機執行，兩種策略相同。

### E3：耗時

10 次 build 的 wall clock 中位數；成對差異比較同一次重複中前後相鄰、輪流先跑的兩種策略。

| 情境、狀態 | local 秒 | remote 秒 | 成對差異中位數 | remote 較快 |
| --- | --- | --- | --- | --- |
| bwob-toplevel-disk，warm | 0.310 | 0.250 | −0.055 秒 | 10／10 |
| bwob-minimal-disk，warm | 0.308 | 0.245 | −0.060 秒 | 10／10 |
| bwob-toplevel-grpc，warm | 0.308 | 0.246 | −0.062 秒 | 9／10 |
| bwob-minimal-grpc，warm | 0.302 | 0.244 | −0.057 秒 | 10／10 |
| readonly-grpc-hit，seeded | 0.287 | 0.242 | −0.043 秒 | 10／10 |
| bwob-toplevel-disk-grpc，warm | 0.299 | 0.296 | +0.001 秒 | 5／10 |
| readonly-http-hit，seeded | 0.319 | 0.317 | +0.001 秒 | 4／10 |
| bwob-off-disk／bwob-off-grpc，warm | 0.308／0.274 | 0.307／0.300 | +0.001／+0.005 秒 | 5／3（共 10） |
| readonly-grpc-seeded-by-local，seeded | 0.308 | 0.349 | +0.048 秒 | 1／10 |
| readonly-grpc-miss，cold | 0.515 | 0.567 | +0.046 秒 | 0／10 |
| upload-rejected-grpc，cold | 0.535 | 0.681 | +0.144 秒 | 0／10 |
| bwob-toplevel-disk，cold | 0.513 | 0.889 | +0.371 秒 | 0／10 |
| readonly-grpc-miss-disk，cold | 0.536 | 0.920 | +0.399 秒 | 0／10 |
| bwob-toplevel-grpc，cold | 0.539 | 7.204 | +6.665 秒 | 0／10 |
| bwob-toplevel-disk-grpc，cold | 0.540 | 8.657 | +8.116 秒 | 0／10 |

每一列的四分位距、最小值、最大值與標準差在 `results/summary.md`。多數列的四分位距小於
50 ms；cold 的 remote 策略各列較分散，gRPC 最寬到 0.24 秒。

cache 已有內容時的節省穩定但很小：2000 個檔、32.8 MB 約省 60 ms，每個檔約 30 µs，在本機
SSD 上。cold cache 的代價大得多：每個 write 變成一次 cache 寫入，在本機執行的 consumer 再
讀回來；disk cache 多 0.4 秒，gRPC cache 即使走 loopback 也多 6.7–8.1 秒，因為每個 16 KiB
檔案各自一次上傳、一次下載。I/O 是轉移而非減少：只有 cache 已有內容時輸出樹才少寫
32.8 MB；否則同樣的 bytes 還要再寫進 cache。

## E4：結論

**建議：只提供手動說明。** 不自動產生這組旗標，目前也不新增 YAML 或 CLI 選項。

- 沒有 disk 或 remote cache 時，這組旗標讓每個 build 失敗。生成預設必須跟著 cache 設定走；
  使用者若在 `user.bazelrc` 或命令列移除 cache，每個 build 都會壞掉。
- 效益需要 cache 已有 written 內容：warm 的本機 cache，或由同樣使用 remote 策略的 build
  填入的 read-only cache。Bazelize 在生成 workspace 時無法得知這兩者。
- 有幫助時，省下 0.3 秒 cache-hit build 的 15–20%，每個 written file 約 30 µs。cache 是
  cold 或 miss 時，耗時多 10%，最多到 16 倍。
- 以 read-only 使用的 HTTP cache 完全不會受益；disk cache 與 remote cache 並用時，本次
  量測的收益消失。
- 上傳被拒時，每個 written file 印一行警告。

之後可以在設定指南中說明：有定期填入的 gRPC 或 disk cache 且 BwoB 開啟的使用者，可自行在
`user.bazelrc` 加上這兩個旗標，並附上上述代價。是否要寫，留給 #309 的後續決策。

### 未驗證

- 真實的 remote cache 服務（網路延遲、TLS、認證、BuildBuddy、EngFlow 等）、remote
  execution 與 `--remote_cache_compression`。本實驗所有 remote cache 都是 loopback 上的
  bazel-remote。
- server 拒收 blob 大小以外的上傳失敗：server 無法連線、逾時、上傳中斷。上游文件描述了這些
  情況的 fallback；本實驗沒有執行。
- build 之後 cache 遺失 blob（eviction、TTL），以及上游所說的 action rewinding。
- Linux、Intel Mac、其他檔案系統與其他 Bazel 版本。
- Bazelize 生成的 workspace：其中 rules_apple 與 rules_swift action 產生多少 file write、
  檔案多大，沒有量測。
- `--remote_download_regex`、`bazel test`／`bazel run`、冷啟動的 Bazel server，以及
  2000 × 16 KiB 以外的檔案大小或數量。
