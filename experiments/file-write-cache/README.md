# Experiment: `--file_write_strategy=remote`

[中文](README_ZH.md) · Issue [#309](https://github.com/XCodeBazelize/Bazelize/issues/309) · TODO E5

Bazel 9.4.0 added `--file_write_strategy=remote` and
`--template_expansion_strategy=remote`
([release notes](https://github.com/bazelbuild/bazel/releases/tag/9.4.0),
[bazelbuild/bazel#33016](https://github.com/bazelbuild/bazel/pull/33016)). With
building without the bytes (BwoB), the outputs of `ctx.actions.write` and
`ctx.actions.expand_template` go to the disk or remote cache instead of the
output tree. This experiment measures what that does on a small workspace before
Bazelize decides whether to emit it. Bazelize itself is unchanged: no generated
default, YAML key, CLI option or `user.bazelrc` is touched.

## What runs

`workspace/` is a Bazel 9.4.0 module with no external dependencies:

- `//:writes`: 1000 `ctx.actions.write` and 1000 `ctx.actions.expand_template`
  outputs of 16 KiB each, 32,791,890 bytes in total.
- `//:digest`: a genrule that hashes all 2000 files into `digest.sha256`, the
  only output a `toplevel` build downloads. Its long command makes Bazel write a
  genrule script, one more remotable file write (2001 writes in total).
- `//:direct`: 20 + 20 more written files requested directly on the command
  line, to see how a top-level request changes the strategy.

`run.py` copies the workspace to an experiment-owned directory and runs every
build as
`bazel --ignore_all_rc_files --output_user_root=$WORK/output_user_root build
--repository_cache=$WORK/repository_cache …`, so no rc file or cache of the user
takes part. Caches are experiment-owned and fresh for every repetition: a
`--disk_cache` directory and a local [bazel-remote](https://github.com/buchgr/bazel-remote)
2.6.4 server (pinned by SHA-256) on the loopback interface, used over gRPC or
HTTP.

Each scenario runs with the default strategy (*local*, no flag) and with
`--file_write_strategy=remote --template_expansion_strategy=remote` (*remote*).
Every build runs after `bazel clean` on an already running server:

| state | cache before the build |
| --- | --- |
| cold | empty |
| warm | filled by the cold build of the same strategy just before |
| seeded | filled by an uploading build of the seed strategy, then used read-only |

| scenario | cache | `--remote_download_outputs` | notes |
| --- | --- | --- | --- |
| bwob-toplevel-disk, bwob-minimal-disk | disk | toplevel, minimal | BwoB on |
| bwob-toplevel-grpc, bwob-minimal-grpc | gRPC | toplevel, minimal | BwoB on |
| bwob-toplevel-disk-grpc | disk + gRPC | toplevel | both caches, as a YAML `cache` with both keys emits |
| bwob-off-disk, bwob-off-grpc | disk, gRPC | all | BwoB off |
| readonly-grpc-hit | gRPC | toplevel | seeded by a *remote* build, then `--noremote_upload_local_results` |
| readonly-grpc-seeded-by-local | gRPC | toplevel | seeded by a *local* build, then read-only |
| readonly-grpc-miss | gRPC | toplevel | empty cache, read-only |
| readonly-grpc-miss-disk | disk + gRPC | toplevel | empty caches, remote cache read-only |
| readonly-http-hit | HTTP | toplevel | seeded by a *remote* build, then read-only |
| upload-rejected-grpc | gRPC | toplevel | bazel-remote `--max_blob_size 1024` rejects every written file |
| no-cache | none | default | |

Each build records, in `results/results.json`:

- the final outputs' digests from the build event protocol, and the content of
  `digest.sha256` when it is on disk (E1);
- how many of the 2000 intermediate and 40 direct written files exist in the
  output tree afterwards, the files and bytes added to the disk cache, and what
  bazel-remote logged (E2). Its access log has uploads (`cas_write`), downloads
  (`cas_read`), action-cache lookups (`ac_hit`, `ac_miss`, `ac_put`) and the
  digests a `FindMissingBlobs` call found (`cas_found`). bazel-remote does not
  log digests it did not find
  ([`findmissing.go`](https://github.com/buchgr/bazel-remote/blob/v2.6.4/cache/disk/findmissing.go#L172-L203)),
  and checks 3 output digests itself on every action-cache hit;
- the number of `RemoteFileWriteStrategy.writeOutputToFile` events in a
  non-slim profile: writes that entered the remote strategy, fallbacks to a
  local write included. The files on disk show where each write ended up;
- Bazel's process summary (the consumer's cache hit or local execution) and
  every `WARNING: Remote Cache` line;
- the wall clock of the `bazel build` invocation (E3).

`results/summary.md` tabulates all of it, with the exact command of every
scenario, state and strategy (`$WORK` stands for the work directory; gRPC and
HTTP ports are chosen per server).

## Running it

```sh
python3 experiments/file-write-cache/run.py            # 10 repetitions, about 15 minutes
python3 experiments/file-write-cache/run.py --repeat 3 --scenario readonly-grpc-hit
python3 experiments/file-write-cache/run.py --summarize-only   # rewrite summary.md from results.json
```

It needs a `bazel` launcher that honours `.bazelversion` (Bazelisk) and network
access for Bazel 9.4.0 and bazel-remote on the first run. The pinned bazel-remote
download is for macOS arm64; elsewhere pass `--bazel-remote PATH`. `--work`
(default: a directory under the system temp directory) holds the workspace copy,
output root, caches, per-build stderr and BEP files; the script overwrites
`results/`.

## Results

Recorded run: 10 repetitions, Bazel 9.4.0, bazel-remote 2.6.4, macOS 27.2.1 on
an Apple M3 Max (`results/summary.md`).

### E1: outputs agree

All 470 successful builds — every scenario, state, strategy and seed build —
report the same `digest.sha256` digest
(`6595c234…f1be349`), the same content where it was downloaded
(`7479240c…dd1b58`), and the same digests for the 40 `//:direct` files. The
other 10 builds are the *remote* no-cache builds, which fail (below).

### E2: behaviour

| scenario, state | local: files on disk | remote: files on disk | remote: cache traffic |
| --- | --- | --- | --- |
| BwoB on, cold (disk, gRPC, toplevel and minimal) | 2000 | 2000 | every write stored in the cache, then read back for the consumer: disk cache +2004 files / 32.9 MB; gRPC 2004 uploads and 2001 downloads, 32.9 MB each way (`minimal`: 2044 stores, 33.6 MB) |
| BwoB on, warm | 2000 | **0** | disk: nothing; gRPC: 2004 digests found, no transfer |
| disk + gRPC, warm | 2000 | **0** | disk cache hit, yet every write still asks the remote cache (2001 digests found) |
| BwoB off (`all`), cold and warm | 2000 | 2000 | the remote strategy is never entered (0 events) |
| read-only gRPC, seeded by a remote build | 2000 | **0** | 2004 digests found, no upload |
| read-only gRPC, seeded by a local build | 2000 | 2000 | the cache never received the written files: the local seed build uploaded 3 blobs, the consumer's outputs |
| read-only gRPC, empty | 2000 | 2000 | no upload; every write falls back to local |
| read-only gRPC + disk cache, empty | 2000 | 2000 | every write stored in the disk cache (+32.9 MB), then copied back for the consumer |
| read-only HTTP, seeded by a remote build | 2000 | 2000 | nothing found: Bazel's HTTP client reports every digest missing ([`HttpCacheClient.java`](https://github.com/bazelbuild/bazel/blob/9.4.0/src/main/java/com/google/devtools/build/lib/remote/http/HttpCacheClient.java#L752-L755)) |
| upload rejected | 2000 | 2000 | 2001 failed uploads, one `WARNING: Remote Cache: INVALID_ARGUMENT: Blob size … exceeds maximum allowed size 1024` line each; the build succeeds |
| no cache | 2000 | build fails | `No context of type FileWriteActionContext registered for requested value 'remote', available identifiers are: [local]` (exit 2) |

Directly requested written files (`//:direct`) stay on disk under `toplevel`
with either strategy, as the strategy's download check intends; under `minimal`
the remote strategy keeps those 40 off disk too (2041 events instead of 2001).
The consumer genrule is a cache hit in every warm and seeded build and runs
locally in every cold one, with either strategy.

### E3: timing

Median wall clock of 10 builds; the paired difference compares the two
strategies of the same repetition, run back to back with alternating order.

| scenario, state | local s | remote s | median paired difference | remote faster |
| --- | --- | --- | --- | --- |
| bwob-toplevel-disk, warm | 0.310 | 0.250 | −0.055 s | 10 of 10 |
| bwob-minimal-disk, warm | 0.308 | 0.245 | −0.060 s | 10 of 10 |
| bwob-toplevel-grpc, warm | 0.308 | 0.246 | −0.062 s | 9 of 10 |
| bwob-minimal-grpc, warm | 0.302 | 0.244 | −0.057 s | 10 of 10 |
| readonly-grpc-hit, seeded | 0.287 | 0.242 | −0.043 s | 10 of 10 |
| bwob-toplevel-disk-grpc, warm | 0.299 | 0.296 | +0.001 s | 5 of 10 |
| readonly-http-hit, seeded | 0.319 | 0.317 | +0.001 s | 4 of 10 |
| bwob-off-disk / bwob-off-grpc, warm | 0.308 / 0.274 | 0.307 / 0.300 | +0.001 / +0.005 s | 5 / 3 of 10 |
| readonly-grpc-seeded-by-local, seeded | 0.308 | 0.349 | +0.048 s | 1 of 10 |
| readonly-grpc-miss, cold | 0.515 | 0.567 | +0.046 s | 0 of 10 |
| upload-rejected-grpc, cold | 0.535 | 0.681 | +0.144 s | 0 of 10 |
| bwob-toplevel-disk, cold | 0.513 | 0.889 | +0.371 s | 0 of 10 |
| readonly-grpc-miss-disk, cold | 0.536 | 0.920 | +0.399 s | 0 of 10 |
| bwob-toplevel-grpc, cold | 0.539 | 7.204 | +6.665 s | 0 of 10 |
| bwob-toplevel-disk-grpc, cold | 0.540 | 8.657 | +8.116 s | 0 of 10 |

Interquartile ranges, minima, maxima and standard deviations for every row are
in `results/summary.md`. Most rows have an interquartile range under 50 ms; the
cold remote-strategy rows spread wider, up to 0.24 s with gRPC.

The saving where the cache already holds the contents is consistent but small:
about 60 ms for 2000 files and 32.8 MB, some 30 µs per file, on a local SSD. A
cold cache costs far more: every write becomes a cache store that the locally
running consumer then reads back, 0.4 s more with a disk cache and 6.7–8.1 s
more with a gRPC cache even on the loopback interface, because each 16 KiB file
is its own upload and download. I/O moves rather than shrinks: the output tree
loses 32.8 MB only when the cache already has it; otherwise the same bytes are
written to the cache as well.

## E4: conclusion

**Recommendation: manual guidance only.** Do not emit the flags automatically
and do not add a YAML or CLI option for them now.

- The flags fail every build that has no disk or remote cache. A generated
  default would have to follow the cache configuration, and a user who removes
  the cache in `user.bazelrc` or on the command line would break every build.
- The benefit needs a cache that already holds the written contents: a warm
  local cache, or a read-only cache filled by builds that themselves use the
  remote strategy. Bazelize cannot know either when it generates a workspace.
- Where it helps, it saved 15–20% of a 0.3 s cache-hit build, some 30 µs per
  written file. Where the cache was cold or missed, builds took 10% longer up to
  16 times as long.
- An HTTP cache used read-only never benefits, and a disk cache next to a
  remote cache removed the gain in this run.
- A rejected upload prints one warning per written file.

A later note in the configuration guide could tell users with a regularly
filled gRPC or disk cache and BwoB on that they may add both flags to
`user.bazelrc`, with these costs. Whether to write it is left to the decision on
#309.

### Not verified

- Real remote cache services (network latency, TLS, authentication, BuildBuddy,
  EngFlow and similar), remote execution, and `--remote_cache_compression`.
  Every remote cache here is bazel-remote on loopback.
- Upload failures other than a server rejecting blob size: an unreachable
  server, timeouts, interrupted uploads. Upstream documents the fallback for
  them; this experiment did not run them.
- A cache losing blobs after the build (eviction, TTL) and the action rewinding
  upstream describes for it.
- Linux, Intel Macs, other file systems and other Bazel versions.
- Bazelize-generated workspaces: how many file writes rules_apple and
  rules_swift actions produce there, and how large they are, was not measured.
- `--remote_download_regex`, `bazel test` / `bazel run`, a cold Bazel server,
  and file sizes or counts other than 2000 × 16 KiB.
