#!/usr/bin/env python3
"""Compare Bazel's local and remote file-write strategies on a micro workspace.

Every build runs in an experiment-owned copy of `workspace/` with
`--ignore_all_rc_files`, its own output user root, repository cache, disk
caches and bazel-remote instances, so neither the user's rc files nor their
caches take part. Each run records the exact command, the final outputs'
digests, which file-write outputs exist on disk afterwards, how many writes the
remote strategy handled, and what the cache saw. See README.md.
"""

import argparse
import hashlib
import json
import os
import platform
import re
import shlex
import shutil
import signal
import socket
import statistics
import subprocess
import sys
import tempfile
import time
import urllib.request
from dataclasses import dataclass
from pathlib import Path

EXPERIMENT = Path(__file__).resolve().parent
BAZEL_VERSION = (EXPERIMENT / "workspace" / ".bazelversion").read_text().strip()
BAZEL_REMOTE_VERSION = "2.6.4"
BAZEL_REMOTE_SHA256 = {
    ("Darwin", "arm64"): "ebde44a9dd6fd645b1ee36b6bf5fe141c3e5aa193ae59f031b50cc390cd1a0a2",
}
TARGETS = ["//:digest", "//:direct"]
STRATEGIES = {
    "local": [],
    "remote": ["--file_write_strategy=remote", "--template_expansion_strategy=remote"],
}
REMOTE_WRITE_EVENT = "RemoteFileWriteStrategy.writeOutputToFile"


@dataclass(frozen=True)
class Scenario:
    name: str
    cache: str  # none, disk, grpc, http or disk+grpc
    download: str | None  # --remote_download_outputs
    states: tuple[str, ...]
    readonly: bool = False
    seed: str | None = None  # strategy of an uploading build that fills the cache first
    server_args: tuple[str, ...] = ()
    fails: tuple[str, ...] = ()  # strategies whose build is expected to fail

    @property
    def disk(self) -> bool:
        return "disk" in self.cache.split("+")

    @property
    def remote(self) -> str | None:
        return next((kind for kind in self.cache.split("+") if kind in ("grpc", "http")), None)


SCENARIOS = [
    Scenario("bwob-toplevel-disk", "disk", "toplevel", ("cold", "warm")),
    Scenario("bwob-minimal-disk", "disk", "minimal", ("cold", "warm")),
    Scenario("bwob-toplevel-grpc", "grpc", "toplevel", ("cold", "warm")),
    Scenario("bwob-minimal-grpc", "grpc", "minimal", ("cold", "warm")),
    Scenario("bwob-off-disk", "disk", "all", ("cold", "warm")),
    Scenario("bwob-off-grpc", "grpc", "all", ("cold", "warm")),
    Scenario("bwob-toplevel-disk-grpc", "disk+grpc", "toplevel", ("cold", "warm")),
    Scenario("readonly-grpc-hit", "grpc", "toplevel", ("seeded",), readonly=True, seed="remote"),
    Scenario("readonly-grpc-seeded-by-local", "grpc", "toplevel", ("seeded",), readonly=True, seed="local"),
    Scenario("readonly-grpc-miss", "grpc", "toplevel", ("cold",), readonly=True),
    Scenario("readonly-grpc-miss-disk", "disk+grpc", "toplevel", ("cold",), readonly=True),
    Scenario("readonly-http-hit", "http", "toplevel", ("seeded",), readonly=True, seed="remote"),
    Scenario("upload-rejected-grpc", "grpc", "toplevel", ("cold",), server_args=("--max_blob_size", "1024")),
    Scenario("no-cache", "none", None, ("cold",), fails=("remote",)),
]


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def tree_stats(root: Path) -> dict:
    files = size = 0
    if root.is_dir():
        for directory, _, names in os.walk(root):
            for name in names:
                info = os.lstat(os.path.join(directory, name))
                files += 1
                size += info.st_size
    return {"files": files, "bytes": size}


def free_port() -> int:
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


class BazelRemote:
    """A bazel-remote instance with its own storage directory and access log."""

    def __init__(self, binary: Path, root: Path, extra: tuple[str, ...]):
        self.root = root
        self.storage = root / "storage"
        self.log_path = root / "access.log"
        self.grpc_port = free_port()
        self.http_port = free_port()
        root.mkdir(parents=True)
        self.log = self.log_path.open("w")
        self.process = subprocess.Popen(
            [
                str(binary),
                "--dir", str(self.storage),
                "--max_size", "2",
                "--grpc_address", f"127.0.0.1:{self.grpc_port}",
                "--http_address", f"127.0.0.1:{self.http_port}",
                "--access_log_level", "all",
                *extra,
            ],
            stdout=self.log,
            stderr=subprocess.STDOUT,
        )
        deadline = time.monotonic() + 30
        while "Starting HTTP server" not in self.log_path.read_text():
            if self.process.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError(f"bazel-remote did not start:\n{self.log_path.read_text()}")
            time.sleep(0.05)

    def url(self, kind: str) -> str:
        return f"grpc://127.0.0.1:{self.grpc_port}" if kind == "grpc" else f"http://127.0.0.1:{self.http_port}"

    def offset(self) -> int:
        self.log.flush()
        return self.log_path.stat().st_size

    def counts(self, start: int) -> dict:
        """Classifies the access-log lines written since `start`."""
        with self.log_path.open() as stream:
            stream.seek(start)
            lines = stream.read().splitlines()
        counts: dict[str, int] = {}

        def add(key: str, amount: int = 1) -> None:
            counts[key] = counts.get(key, 0) + amount

        for line in lines:
            if " GRPC BYTESTREAM WRITE COMPLETED" in line:
                add("cas_write")
                add("cas_write_bytes", int(line.rsplit("/", 1)[1]))
            elif " GRPC BYTESTREAM WRITE FAILED" in line:
                add("cas_write_failed")
            elif " GRPC BYTESTREAM READ COMPLETED" in line:
                add("cas_read")
                add("cas_read_bytes", int(line.rsplit("/", 1)[1]))
            elif " GRPC CAS HEAD " in line:
                # Found digests only: bazel-remote does not log a missing one
                # unless it has a proxy backend.
                add("cas_found" if line.endswith(" OK") else "cas_not_found")
            elif " GRPC AC GET " in line:
                add("ac_hit" if line.endswith(" OK") else "ac_miss")
            elif " GRPC AC PUT " in line:
                add("ac_put")
            elif m := re.search(r"\s(GET|PUT|HEAD)\s+(\d+)\s+\S+\s+/(ac|cas)/", line):
                add(f"http_{m[3]}_{m[1].lower()}_{m[2]}")
            elif " GRPC " in line and "GETCAPABILITIES" not in line:
                add("grpc_other:" + line.split(" GRPC ", 1)[1][:60])
        return counts

    def stop(self) -> None:
        self.process.send_signal(signal.SIGTERM)
        self.process.wait(timeout=30)
        self.log.close()


class Experiment:
    def __init__(self, work: Path, results: Path, bazel: str, bazel_remote: Path):
        self.work = work
        self.results = results
        self.bazel = bazel
        self.bazel_remote = bazel_remote
        self.runs: list[dict] = []
        self.commands: dict[str, str] = {}

    @property
    def workspace(self) -> Path:
        return self.work / "workspace"

    @property
    def output_user_root(self) -> Path:
        return self.work / "output_user_root"

    @property
    def repository_cache(self) -> Path:
        return self.work / "repository_cache"

    @property
    def caches(self) -> Path:
        return self.work / "caches"

    @property
    def logs(self) -> Path:
        return self.work / "logs"

    @property
    def bazel_bin(self) -> Path:
        return self.workspace / "bazel-bin"

    def portable(self, text: str) -> str:
        return text.replace(str(self.work), "$WORK")

    def bazel_command(self, *arguments: str) -> list[str]:
        return [self.bazel, "--ignore_all_rc_files", f"--output_user_root={self.output_user_root}", *arguments]

    def check(self, *arguments: str) -> str:
        result = subprocess.run(
            self.bazel_command(*arguments), cwd=self.workspace, capture_output=True, text=True)
        if result.returncode != 0:
            raise RuntimeError(f"bazel {' '.join(arguments)} failed:\n{result.stderr}")
        return result.stdout

    def prepare(self) -> dict:
        shutil.rmtree(self.workspace, ignore_errors=True)
        shutil.rmtree(self.caches, ignore_errors=True)
        shutil.rmtree(self.logs, ignore_errors=True)
        shutil.copytree(EXPERIMENT / "workspace", self.workspace)
        self.logs.mkdir(parents=True)
        version = subprocess.run(
            [self.bazel, "--version"], cwd=self.workspace, capture_output=True, text=True, check=True
        ).stdout.strip()
        if version != f"bazel {BAZEL_VERSION}":
            raise SystemExit(f"expected bazel {BAZEL_VERSION} from .bazelversion, got {version!r}")
        release = self.check("info", "release").strip()
        # Fetches and analyses once so that no measured build pays for it.
        self.check("build", f"--repository_cache={self.repository_cache}", *TARGETS)
        return {
            "bazel --version": version,
            "bazel info release": release,
            "bazel-remote": BAZEL_REMOTE_VERSION,
            "bazel-remote sha256": sha256_file(self.bazel_remote),
            "os": f"{platform.system()} {platform.mac_ver()[0] or platform.release()}",
            "machine": platform.machine(),
            "cpu": subprocess.run(
                ["sysctl", "-n", "machdep.cpu.brand_string"], capture_output=True, text=True
            ).stdout.strip() if platform.system() == "Darwin" else platform.processor(),
            "python": platform.python_version(),
        }

    def build(self, rep: int, run_id: str, scenario: Scenario, state: str, strategy: str, cache: dict) -> dict:
        profile = self.logs / f"{run_id}.profile.json"
        bep = self.logs / f"{run_id}.bep.json"
        stderr_path = self.logs / f"{run_id}.stderr"
        flags = [f"--repository_cache={self.repository_cache}", "--color=no", "--curses=no"]
        if scenario.download:
            flags.append(f"--remote_download_outputs={scenario.download}")
        if scenario.disk:
            flags.append(f"--disk_cache={cache['disk']}")
        if scenario.remote:
            flags.append(f"--remote_cache={cache['server'].url(scenario.remote)}")
        if scenario.readonly and state != "seed":
            flags.append("--noremote_upload_local_results")
        flags += STRATEGIES[strategy]
        # A slim profile merges short events; keeping build-event files local
        # stops the profile itself from being uploaded to the cache.
        flags += [
            "--noslim_profile",
            f"--profile={profile}",
            f"--build_event_json_file={bep}",
            "--experimental_build_event_upload_strategy=local",
        ]
        command = self.bazel_command("build", *flags, *TARGETS)

        self.check("clean")
        disk_before = tree_stats(Path(cache["disk"]) / "cas") if scenario.disk else None
        server = cache.get("server")
        offset = server.offset() if server else 0
        started = time.perf_counter()
        result = subprocess.run(command, cwd=self.workspace, capture_output=True, text=True)
        wall = time.perf_counter() - started
        stderr_path.write_text(result.stderr)
        key = f"{scenario.name}/{state}/{strategy}"
        self.commands.setdefault(key, self.portable(shlex.join(command)))
        expected_failure = state != "seed" and strategy in scenario.fails
        if (result.returncode != 0) != expected_failure:
            raise RuntimeError(f"{run_id}: unexpected exit {result.returncode}:\n{result.stderr}")
        if expected_failure:
            run = {
                "id": run_id,
                "rep": rep,
                "scenario": scenario.name,
                "state": state,
                "strategy": strategy,
                "exit_code": result.returncode,
                "errors": [line for line in result.stderr.splitlines() if "ERROR" in line or "No context" in line],
            }
            self.runs.append(run)
            print(f"{run_id:58} exit {result.returncode} (expected)", flush=True)
            return run

        elapsed = re.search(r"Elapsed time: ([\d.]+)s, Critical Path: ([\d.]+)s", result.stderr)
        processes = re.search(r"INFO: (\d+ process(?:es)?: .*)", result.stderr)
        digest_local = self.bazel_bin / "digest.sha256"
        run = {
            "id": run_id,
            "rep": rep,
            "scenario": scenario.name,
            "state": state,
            "strategy": strategy,
            "exit_code": 0,
            "wall_s": round(wall, 4),
            "bazel_elapsed_s": float(elapsed[1]),
            "critical_path_s": float(elapsed[2]),
            "processes": processes[1] if processes else None,
            "remote_cache_warnings": result.stderr.count("WARNING: Remote Cache"),
            "remote_cache_warning_sample": next(
                (line for line in result.stderr.splitlines() if "WARNING: Remote Cache" in line), None),
            "remote_file_writes": self.remote_writes(profile),
            "outputs": self.outputs(bep),
            "digest_on_disk": digest_local.is_file(),
            "digest_content": digest_local.read_text().strip() if digest_local.is_file() else None,
            "landed_writes": tree_stats(self.bazel_bin / "writes"),
            "landed_direct": tree_stats(self.bazel_bin / "direct"),
        }
        if disk_before is not None:
            after = tree_stats(Path(cache["disk"]) / "cas")
            run["disk_cache_cas_added"] = {k: after[k] - disk_before[k] for k in after}
        if server:
            run["server"] = server.counts(offset)
        profile.unlink()
        self.runs.append(run)
        print(
            f"{run_id:58} {run['wall_s']:7.3f}s writes_landed={run['landed_writes']['files']:5}"
            f" remote_writes={run['remote_file_writes']:5} {run['processes']}",
            flush=True,
        )
        return run

    @staticmethod
    def remote_writes(profile: Path) -> int:
        events = json.loads(profile.read_text())["traceEvents"]
        return sum(1 for event in events if event.get("name") == REMOTE_WRITE_EVENT)

    @staticmethod
    def outputs(bep: Path) -> dict:
        """The final outputs' digests as Bazel reported them, downloaded or not."""
        files = {}
        for line in bep.read_text().splitlines():
            event = json.loads(line)
            for entry in event.get("namedSetOfFiles", {}).get("files", []):
                files[entry["name"]] = entry["digest"]
        direct = hashlib.sha256()
        for name in sorted(n for n in files if n.startswith("direct/")):
            direct.update(f"{name} {files[name]}\n".encode())
        return {
            "digest.sha256": files.get("digest.sha256"),
            "direct_files": sum(1 for n in files if n.startswith("direct/")),
            "direct_manifest_sha256": direct.hexdigest(),
        }

    def fresh_cache(self, run_id: str, scenario: Scenario) -> dict:
        root = self.caches / run_id
        cache: dict = {}
        if scenario.disk:
            cache["disk"] = root / "disk"
        if scenario.remote:
            cache["server"] = BazelRemote(self.bazel_remote, root / "server", scenario.server_args)
        return cache

    def run(self, repeat: int, selected: list[Scenario]) -> None:
        for rep in range(repeat):
            order = list(STRATEGIES) if rep % 2 == 0 else list(reversed(STRATEGIES))
            for scenario in selected:
                for strategy in order:
                    prefix = f"{rep:02d}-{scenario.name}-{strategy}"
                    cache = self.fresh_cache(prefix, scenario)
                    try:
                        if scenario.seed:
                            self.build(rep, f"{prefix}-seeding", scenario, "seed", scenario.seed, cache)
                        for state in scenario.states:
                            self.build(rep, f"{prefix}-{state}", scenario, state, strategy, cache)
                    finally:
                        if "server" in cache:
                            cache["server"].stop()
                        shutil.rmtree(self.caches / prefix, ignore_errors=True)


def summarize(runs: list[dict]) -> list[dict]:
    groups: dict[tuple, list[dict]] = {}
    for run in runs:
        groups.setdefault((run["scenario"], run["state"], run["strategy"]), []).append(run)
    rows = []
    for (scenario, state, strategy), items in groups.items():
        def distinct(key, items=items):
            return sorted({json.dumps(key(r), sort_keys=True) for r in items})

        row = {"scenario": scenario, "state": state, "strategy": strategy, "n": len(items),
               "exit_codes": distinct(lambda r: r["exit_code"])}
        if any(r["exit_code"] != 0 for r in items):
            row["errors"] = distinct(lambda r: r.get("errors"))
            rows.append(row)
            continue
        walls = [r["wall_s"] for r in items]
        elapsed = [r["bazel_elapsed_s"] for r in items]
        row |= {
            "wall_median_s": round(statistics.median(walls), 3),
            "wall_min_s": round(min(walls), 3),
            "wall_max_s": round(max(walls), 3),
            "wall_stdev_s": round(statistics.stdev(walls), 3) if len(walls) > 1 else None,
            "wall_quartiles_s": [round(q, 3) for q in statistics.quantiles(walls, n=4)] if len(walls) > 1 else None,
            "bazel_elapsed_median_s": round(statistics.median(elapsed), 3),
            "remote_file_writes": distinct(lambda r: r["remote_file_writes"]),
            "landed_writes_files": distinct(lambda r: r["landed_writes"]["files"]),
            "landed_writes_bytes": distinct(lambda r: r["landed_writes"]["bytes"]),
            "landed_direct_files": distinct(lambda r: r["landed_direct"]["files"]),
            "digest_on_disk": distinct(lambda r: r["digest_on_disk"]),
            "processes": distinct(lambda r: r["processes"]),
            "remote_cache_warnings": distinct(lambda r: r["remote_cache_warnings"]),
            "remote_cache_warning_sample": distinct(lambda r: r["remote_cache_warning_sample"]),
            "disk_cache_cas_added": distinct(lambda r: r.get("disk_cache_cas_added")),
            "server": distinct(lambda r: r.get("server")),
        }
        rows.append(row)
    return rows


def markdown(environment: dict, rows: list[dict], runs: list[dict], commands: dict) -> str:
    def cell(values: list[str]) -> str:
        rendered = []
        for value in values:
            value = json.loads(value)
            if isinstance(value, dict):
                value = ", ".join(f"{k}={v}" for k, v in value.items()) or "no requests"
            rendered.append("—" if value is None else str(value).replace("|", "/"))
        return "<br>".join(rendered)

    built = [r for r in runs if r["exit_code"] == 0]
    digests = sorted({r["outputs"]["digest.sha256"] for r in built})
    contents = sorted({r["digest_content"] for r in built if r["digest_content"]})
    manifests = sorted({r["outputs"]["direct_manifest_sha256"] for r in built})
    lines = ["# Results", "", "Generated by `run.py`; README.md explains how to read them.", "", "## Environment", ""]
    lines += [f"- {key}: `{value}`" for key, value in environment.items()]
    lines += [
        "",
        "## E1: final outputs",
        "",
        f"- successful builds: {len(built)} of {len(runs)}, seed builds included",
        f"- distinct `digest.sha256` digests reported by BEP: {len(digests)}: " + ", ".join(f"`{d}`" for d in digests),
        f"- distinct `digest.sha256` contents read from disk: {len(contents)}: " + ", ".join(f"`{c}`" for c in contents),
        f"- distinct manifests of the `//:direct` output digests: {len(manifests)}: "
        + ", ".join(f"`{m}`" for m in manifests),
        "",
        "## E2: behaviour per scenario",
        "",
        "Each cell lists the distinct values seen over all repetitions. A `seed` row is the uploading build",
        "that fills the cache of a read-only scenario, with the seed's own strategy.",
        "*Remote-strategy calls* counts",
        f"`{REMOTE_WRITE_EVENT}` profile events, fallbacks to a local write included;",
        "the files on disk show where each write ended up.",
        "",
        "| scenario | state | strategy | remote-strategy calls | `writes/` files on disk | `direct/` files on disk "
        "| digest on disk | processes | cache activity | Remote Cache warnings |",
        "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |",
    ]
    for row in rows:
        if "errors" in row:
            lines.append(
                f"| {row['scenario']} | {row['state']} | {row['strategy']} | build failed, exit "
                f"{cell(row['exit_codes'])}: {cell(row['errors'])} | | | | | | |")
            continue
        activity = "<br>".join(
            f"{label}: {cell(row[key])}" for label, key in (("disk cache CAS added", "disk_cache_cas_added"),
                                                             ("bazel-remote", "server"))
            if row[key] != ["null"]) or "—"
        lines.append(
            f"| {row['scenario']} | {row['state']} | {row['strategy']} | {cell(row['remote_file_writes'])} "
            f"| {cell(row['landed_writes_files'])} | {cell(row['landed_direct_files'])} "
            f"| {cell(row['digest_on_disk'])} | {cell(row['processes'])} | {activity} "
            f"| {cell(row['remote_cache_warnings'])} |")
    samples = sorted({s for row in rows for s in row.get("remote_cache_warning_sample", []) if s != "null"})
    if samples:
        lines += ["", "Warning samples:", ""] + [f"- `{json.loads(s)}`" for s in samples]
    lines += [
        "",
        "## E3: timing",
        "",
        "Wall clock of `bazel build` after `bazel clean` on a running server, per scenario, state and strategy.",
        "",
        "| scenario | state | strategy | n | median s | interquartile s | min s | max s | stdev s "
        "| Bazel elapsed median s | `writes/` bytes on disk |",
        "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |",
    ]
    timed = [row for row in rows if "errors" not in row]
    for row in timed:
        lines.append(
            f"| {row['scenario']} | {row['state']} | {row['strategy']} | {row['n']} | {row['wall_median_s']} "
            f"| {row['wall_quartiles_s'][0]}–{row['wall_quartiles_s'][2]} | {row['wall_min_s']} | {row['wall_max_s']} "
            f"| {row['wall_stdev_s']} | {row['bazel_elapsed_median_s']} | {cell(row['landed_writes_bytes'])} |")
    lines += [
        "",
        "Remote against local, same scenario and state. Both strategies of a repetition run back to back,",
        "alternating which goes first, so the paired columns compare builds made under the same conditions.",
        "",
        "| scenario | state | local median s | remote median s | median difference | median paired difference s "
        "| remote faster in | ranges overlap |",
        "| --- | --- | --- | --- | --- | --- | --- | --- |",
    ]
    by_key = {(row["scenario"], row["state"], row["strategy"]): row for row in timed}
    walls = {(r["scenario"], r["state"], r["strategy"], r["rep"]): r["wall_s"] for r in runs if r["exit_code"] == 0}
    for (scenario, state, strategy), local in by_key.items():
        remote = by_key.get((scenario, state, "remote"))
        if strategy != "local" or not remote:
            continue
        change = (remote["wall_median_s"] - local["wall_median_s"]) / local["wall_median_s"]
        overlap = remote["wall_min_s"] <= local["wall_max_s"] and local["wall_min_s"] <= remote["wall_max_s"]
        paired = [
            walls[(scenario, state, "remote", rep)] - walls[(scenario, state, "local", rep)]
            for (s, st, strat, rep) in walls
            if (s, st, strat) == (scenario, state, "local") and (scenario, state, "remote", rep) in walls
        ]
        lines.append(
            f"| {scenario} | {state} | {local['wall_median_s']} | {remote['wall_median_s']} | {change:+.1%} "
            f"| {statistics.median(paired):+.3f} | {sum(d < 0 for d in paired)} of {len(paired)} "
            f"| {'yes' if overlap else 'no'} |")
    lines += ["", "## Commands", "", "`$WORK` is the `--work` directory.", ""]
    for key, command in commands.items():
        lines += [f"- {key}", "", "  ```sh", f"  {command}", "  ```"]
    return "\n".join(lines) + "\n"


def fetch_bazel_remote(tools: Path) -> Path:
    key = (platform.system(), platform.machine())
    if key not in BAZEL_REMOTE_SHA256:
        raise SystemExit(f"no pinned bazel-remote binary for {key}; pass --bazel-remote")
    binary = tools / f"bazel-remote-{BAZEL_REMOTE_VERSION}"
    if not binary.is_file() or sha256_file(binary) != BAZEL_REMOTE_SHA256[key]:
        tools.mkdir(parents=True, exist_ok=True)
        name = f"bazel-remote-{BAZEL_REMOTE_VERSION}-{key[0].lower()}-{key[1]}"
        url = f"https://github.com/buchgr/bazel-remote/releases/download/v{BAZEL_REMOTE_VERSION}/{name}"
        with urllib.request.urlopen(url) as response, binary.open("wb") as stream:
            shutil.copyfileobj(response, stream)
        if sha256_file(binary) != BAZEL_REMOTE_SHA256[key]:
            binary.unlink()
            raise SystemExit(f"{url} does not match the pinned sha256")
        binary.chmod(0o755)
    return binary


def write_results(results: Path, environment: dict, repeat: int, commands: dict, runs: list[dict]) -> None:
    rows = summarize(runs)
    results.mkdir(parents=True, exist_ok=True)
    (results / "results.json").write_text(json.dumps(
        {"environment": environment, "repeat": repeat, "commands": commands, "summary": rows, "runs": runs},
        indent=1) + "\n")
    (results / "summary.md").write_text(markdown(environment, rows, runs, commands))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--work", type=Path, default=Path(tempfile.gettempdir()) / "bazelize-file-write-cache",
                        help="experiment-owned directory for the workspace copy, output root and caches")
    parser.add_argument("--results", type=Path, default=EXPERIMENT / "results",
                        help="where results.json and summary.md are written")
    parser.add_argument("--repeat", type=int, default=10, help="repetitions of every scenario and strategy")
    parser.add_argument("--scenario", action="append", choices=[s.name for s in SCENARIOS],
                        help="run only these scenarios (repeatable)")
    parser.add_argument("--bazel", default="bazel", help="a Bazel launcher that honours .bazelversion")
    parser.add_argument("--bazel-remote", type=Path, help="a bazel-remote binary instead of the pinned download")
    parser.add_argument("--summarize-only", action="store_true",
                        help="rewrite summary.md from an existing results.json without building")
    args = parser.parse_args()

    results = args.results.resolve()
    if args.summarize_only:
        recorded = json.loads((results / "results.json").read_text())
        write_results(results, recorded["environment"], recorded["repeat"], recorded["commands"], recorded["runs"])
        return

    work = args.work.resolve()
    bazel_remote = args.bazel_remote.resolve() if args.bazel_remote else fetch_bazel_remote(work / "tools")
    experiment = Experiment(work, results, args.bazel, bazel_remote)
    environment = experiment.prepare()
    print(json.dumps(environment, indent=2), flush=True)
    selected = [s for s in SCENARIOS if not args.scenario or s.name in args.scenario]
    try:
        experiment.run(args.repeat, selected)
    finally:
        subprocess.run(experiment.bazel_command("shutdown"), cwd=experiment.workspace, check=False)
    write_results(results, environment, args.repeat, experiment.commands, experiment.runs)
    print(f"wrote {results}", file=sys.stderr)


if __name__ == "__main__":
    main()
