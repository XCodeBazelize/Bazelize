#!/usr/bin/env python3
"""Prepare releases only from a numeric tag whose exact commit passed every required CI workflow."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tarfile
import time


VERSION = re.compile(r"v?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)")
# The release binary comes from the Swift run; Linux and Compatibility only have
# to pass for the same tag and commit.
WORKFLOWS = ("swift.yml", "compatibility.yml", "linux.yml")
# Each asset is named for the architectures its binary must contain, no more and no fewer.
ASSETS = {
    "arm64": {"arm64"},
    "x86_64": {"x86_64"},
    "universal": {"arm64", "x86_64"},
}


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def version(tag):
    match = VERSION.fullmatch(tag)
    if not match:
        raise ValueError(f"Not a stable version tag: {tag}")
    return tuple(map(int, match.groups()))


def successful_run(runs, tag, sha):
    matching = [r for r in runs if r["head_sha"] == sha
                and r["head_branch"] == tag and r["event"] == "push"]
    if not matching:
        return None
    latest = max(matching, key=lambda r: r["id"])
    if latest["status"] != "completed":
        return None
    if latest["conclusion"] != "success":
        raise ValueError(f"Required tag CI did not pass: {latest['html_url']}")
    return latest


def previous_tag(tags, tag):
    current = version(tag)
    candidates = [(version(t), t) for t in tags if VERSION.fullmatch(t)
                  and version(t) < current]
    if not candidates:
        raise ValueError("No previous numeric ancestor tag; establish the initial release manually")
    return max(candidates)[1]


def gate(args):
    if not VERSION.fullmatch(args.tag):
        print("Not a stable release tag; skipping")
        return {}
    resolved = run("git", "rev-parse", f"refs/tags/{args.tag}^{{commit}}")
    if resolved != args.sha:
        raise ValueError("Tag no longer points to the CI commit")
    subprocess.run(["git", "merge-base", "--is-ancestor", args.sha,
                    "refs/remotes/origin/master"], check=True)
    while True:
        verified = {}
        for workflow in WORKFLOWS:
            pages = json.loads(run("gh", "api", "--paginate", "--slurp",
                f"repos/{args.repository}/actions/workflows/{workflow}/runs?head_sha={args.sha}&event=push&per_page=100"))
            result = successful_run([r for page in pages for r in page["workflow_runs"]],
                                    args.tag, args.sha)
            if result is None:
                print(f"Waiting for {workflow} on {args.tag} ({args.sha})")
            else:
                verified[workflow] = result
        if len(verified) == len(WORKFLOWS):
            print("Every required tag workflow passed")
            return {"run_id": str(verified["swift.yml"]["id"])}
        time.sleep(30)


def check_binary(tag, name, binary):
    architectures = set(run("lipo", "-archs", str(binary)).split())
    if architectures != ASSETS[name]:
        raise ValueError(f"bazelize-macos-{name} must contain {sorted(ASSETS[name])}, got {sorted(architectures)}")
    # `arch` runs each slice in turn (x86_64 under Rosetta on Apple silicon).
    for architecture in sorted(architectures):
        reported = run("arch", f"-{architecture}", str(binary), "--version")
        if reported != tag.removeprefix("v"):
            raise ValueError(f"bazelize-macos-{name} ({architecture}) reports {reported}, not the tag")


def package(args):
    version(args.tag)
    binaries = {"arm64": args.arm64, "x86_64": args.x86_64, "universal": args.universal}
    for name, binary in binaries.items():
        check_binary(args.tag, name, binary.resolve())
    args.output.mkdir(parents=True, exist_ok=True)
    sums = []
    for name, binary in binaries.items():
        archive = args.output / f"bazelize-macos-{name}.tar.gz"
        with tarfile.open(archive, "w:gz") as output:
            info = output.gettarinfo(str(binary), arcname="bazelize")
            info.mode = 0o755
            with binary.open("rb") as source:
                output.addfile(info, source)
        with archive.open("rb") as source:
            digest = hashlib.file_digest(source, "sha256").hexdigest()
        sums.append(f"{digest}  {archive.name}\n")
    (args.output / "SHA256SUMS").write_text("".join(sums))
    print(f"Packaged {args.tag}: {', '.join(f'bazelize-macos-{name}.tar.gz' for name in binaries)}")
    return {}


def verify(args):
    version(args.tag)
    for name in ASSETS:
        archive = args.directory / f"bazelize-macos-{name}.tar.gz"
        target = args.directory / name
        with tarfile.open(archive) as source:
            source.extractall(target, filter="data")
        check_binary(args.tag, name, target / "bazelize")
    print(f"Verified {args.tag}: {', '.join(ASSETS)}")
    return {}


def notes(args):
    version(args.tag)
    # --merged excludes version tags on unrelated or future history; temp is not a version.
    tags = run("git", "tag", "--merged", args.sha).splitlines()
    previous = previous_tag(tags, args.tag)
    body = run("gh", "api", f"repos/{args.repository}/releases/generate-notes",
               "-f", f"tag_name={args.tag}", "-f", f"target_commitish={args.sha}",
               "-f", f"previous_tag_name={previous}", "-f",
               "configuration_file_path=.github/release.yml", "--jq", ".body")
    args.output.write_text(body + f"\n\nSource commit: `{args.sha}`.\n")
    print(f"Generated notes from {previous} to {args.tag}")
    return {}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    check = commands.add_parser("gate")
    check.add_argument("--tag", required=True)
    check.add_argument("--sha", required=True)
    check.add_argument("--repository", required=True)
    check.set_defaults(function=gate)
    archive = commands.add_parser("package")
    archive.add_argument("--tag", required=True)
    for name in ASSETS:
        archive.add_argument(f"--{name.replace('_', '-')}", type=Path, required=True)
    archive.add_argument("--output", type=Path, required=True)
    archive.set_defaults(function=package)
    extracted = commands.add_parser("verify")
    extracted.add_argument("--tag", required=True)
    extracted.add_argument("--directory", type=Path, required=True)
    extracted.set_defaults(function=verify)
    changes = commands.add_parser("notes")
    changes.add_argument("--tag", required=True)
    changes.add_argument("--sha", required=True)
    changes.add_argument("--repository", required=True)
    changes.add_argument("--output", type=Path, required=True)
    changes.set_defaults(function=notes)
    args = parser.parse_args()
    outputs = args.function(args)
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a") as output:
            for key, value in outputs.items():
                output.write(f"{key}={value}\n")


if __name__ == "__main__":
    main()
