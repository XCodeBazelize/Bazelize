#!/usr/bin/env python3
"""Build the App Skills fixture with Xcode and with Bazel, then compare products.

Steps (each prints the command it runs):

1. Generate `AppSkills.xcodeproj` with Tuist and build `SkillsApp` and
   `ControlApp` with `xcodebuild` for the iOS Simulator.
2. Generate a Bazel workspace with Bazelize into `Generated/` and build both
   apps unchanged. The current generator's `SkillsApp` is expected to fail
   analysis; the failure is recorded, not hidden.
3. Replace `Generated/Targets/SkillsApp/BUILD` with the hand-written
   `prototype/SkillsApp.BUILD` (`apple_skills_bundle` in the App Intents
   library's `aspect_hints`) and build `SkillsApp` again.
4. Compare the compiled Skills metadata (`Metadata.appintents/Skills.skillsc`,
   decoded as a property list) and `xcrun sirimetadataanalyzer --format json`
   between the Xcode and the Bazel product, check both against the source
   `SKILL.md`, and compare the control app's intents metadata and resources.

Every tool runs with `DEVELOPER_DIR` set to the Xcode given by `--xcode`; the
global `xcode-select` choice is neither read nor changed. Results go to
`build/results.json`; the exit status is non-zero when an expectation fails.
"""

import argparse
import hashlib
import json
import os
import plistlib
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPOSITORY = HERE.parents[1]
PROJECT = HERE / "AppSkills.xcodeproj"
GENERATED = HERE / "Generated"
PROTOTYPE = HERE / "prototype" / "SkillsApp.BUILD"
SOURCE_SKILL = HERE / "SkillsApp/Resources/Skills.skillsbundle/Skills/demo-skill/SKILL.md"
BUILD = HERE / "build"
DERIVED_DATA = BUILD / "xcode"
XCODE_PRODUCTS = DERIVED_DATA / "Build/Products/Debug-iphonesimulator"
BAZEL_PRODUCTS = BUILD / "bazel"
LOGS = BUILD / "logs"
RESULTS = BUILD / "results.json"

APPS = ("SkillsApp", "ControlApp")
RAW_REJECTION = "Raw .skillsbundle directories are not supported as resources"
BAZEL_FLAGS = ("--config=Debug", "--ios_multi_cpus=sim_arm64")


class Runner:
    def __init__(self, developer_dir: Path, bazelize: Path):
        self.env = os.environ | {"DEVELOPER_DIR": str(developer_dir)}
        self.bazelize = bazelize

    def run(self, name: str, arguments: list[str], cwd: Path, check: bool = True) -> subprocess.CompletedProcess:
        print(f"$ (cd {cwd.relative_to(REPOSITORY) if cwd.is_relative_to(REPOSITORY) else cwd} && "
              f"{' '.join(arguments)})", flush=True)
        result = subprocess.run(arguments, cwd=cwd, env=self.env, capture_output=True, text=True)
        (LOGS / f"{name}.log").write_text(result.stdout + result.stderr)
        if check and result.returncode != 0:
            sys.stderr.write(result.stdout[-4000:] + result.stderr[-4000:])
            raise SystemExit(f"{name} failed with exit status {result.returncode}; see {LOGS / name}.log")
        return result

    def output(self, name: str, arguments: list[str], cwd: Path = HERE) -> str:
        return self.run(name, arguments, cwd).stdout


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def tree(app: Path) -> list[str]:
    return sorted(
        path.relative_to(app).as_posix()
        for path in app.rglob("*")
        if "_CodeSignature" not in path.parts)


def decode_plist(value):
    """A binary plist as JSON: `data` values (the `_HEADER`) become hex strings."""
    if isinstance(value, bytes):
        return value.hex()
    if isinstance(value, dict):
        return {key: decode_plist(item) for key, item in value.items()}
    if isinstance(value, list):
        return [decode_plist(item) for item in value]
    return value


def parse_skill(path: Path) -> dict:
    """The `name`, `description` and body of a `SKILL.md`, read independently of Apple's tools."""
    text = path.read_text()
    _, front, body = text.split("---\n", 2)
    fields = dict(line.split(": ", 1) for line in front.splitlines() if line)
    return {"identifier": fields["name"], "description": fields["description"], "content": body}


def build_xcode(runner: Runner) -> dict:
    runner.run("tuist-generate", ["tuist", "generate", "--no-open"], HERE)
    for app in APPS:
        runner.run(f"xcodebuild-{app}", [
            "xcodebuild", "-project", PROJECT.name, "-scheme", app,
            "-configuration", "Debug", "-sdk", "iphonesimulator",
            "-destination", "generic/platform=iOS Simulator",
            "-derivedDataPath", str(DERIVED_DATA),
            "CODE_SIGNING_ALLOWED=NO", "ENABLE_DEBUG_DYLIB=NO", "ARCHS=arm64", "ONLY_ACTIVE_ARCH=YES",
            "build",
        ], HERE)
    log = (LOGS / "xcodebuild-SkillsApp.log").read_text()
    return {
        "skills_step": [line for line in log.splitlines() if line.startswith("ProcessSkillsBundle ")],
        "skills_command": [line.strip() for line in log.splitlines() if "appintentsskillsprocessor " in line],
    }


def bazel_bundle(runner: Runner, app: str, name: str, flags: list[str]) -> Path:
    files = runner.output(f"cquery-{name}", [
        "bazel", "cquery", f"//Targets/{app}", *flags, "--output=files"], GENERATED)
    ipa = GENERATED / next(line for line in files.splitlines() if line.endswith(".ipa"))
    destination = BAZEL_PRODUCTS / name
    shutil.rmtree(destination, ignore_errors=True)
    with zipfile.ZipFile(ipa) as archive:
        archive.extractall(destination)
    return destination / "Payload" / f"{app}.app"


def build_bazel(runner: Runner, xcode_version: str) -> dict:
    runner.run("bazelize-generate", [str(runner.bazelize), "--input", PROJECT.name, "--output", GENERATED.name], HERE)
    flags = [*BAZEL_FLAGS, f"--xcode_version={xcode_version}"]

    current = runner.run("bazel-current-SkillsApp", ["bazel", "build", "//Targets/SkillsApp", *flags],
                         GENERATED, check=False)
    rejection = [line for line in (current.stdout + current.stderr).splitlines() if RAW_REJECTION in line]

    runner.run("bazel-ControlApp", ["bazel", "build", "//Targets/ControlApp", *flags], GENERATED)
    control = bazel_bundle(runner, "ControlApp", "ControlApp", flags)

    generated_control = (GENERATED / "Targets/ControlApp/BUILD").read_bytes()
    shutil.copyfile(PROTOTYPE, GENERATED / "Targets/SkillsApp/BUILD")
    runner.run("bazel-prototype-SkillsApp", ["bazel", "build", "//Targets/SkillsApp", *flags], GENERATED)
    skills = bazel_bundle(runner, "SkillsApp", "SkillsApp", flags)
    actions = runner.output("aquery-skills", [
        "bazel", "aquery", "mnemonic(AppIntentsSkillsProcessor, //Targets/SkillsApp)", *flags,
        "--output=jsonproto"], GENERATED)
    action = json.loads(actions)["actions"][0]

    return {
        "current_generator": {
            "exit_status": current.returncode,
            "rejection": rejection,
        },
        "control_build_unchanged_by_prototype": generated_control == (GENERATED / "Targets/ControlApp/BUILD").read_bytes(),
        "skills_action": {
            "arguments": action["arguments"],
            "environment": {item["key"]: item["value"] for item in action.get("environmentVariables", [])
                            if item["key"].startswith(("XCODE", "APPLE_SDK"))},
        },
        "products": {"ControlApp": control, "SkillsApp": skills},
    }


def metadata(runner: Runner, app: Path, name: str) -> dict:
    root = app / "Metadata.appintents"
    skillsc = root / "Skills.skillsc"
    analyzer = json.loads(runner.output(f"sirimetadataanalyzer-{name}", [
        "xcrun", "sirimetadataanalyzer", str(app), "--format", "json"]))
    decoded = decode_plist(plistlib.loads(skillsc.read_bytes())) if skillsc.exists() else None
    return {
        "tree": tree(app),
        "raw_skillsbundle_entries": [entry for entry in tree(app) if ".skillsbundle" in entry.lower()],
        "skillsc_sha256": sha256(skillsc) if skillsc.exists() else None,
        "skillsc": decoded,
        "version": json.loads((root / "version.json").read_text()),
        "actions": json.loads((root / "extract.actionsdata").read_text()),
        "analyzer_skills": sorted(analyzer["toolbox"]["skills"], key=lambda skill: skill["identifier"]),
        "analyzer_summary": analyzer["summary"],
        "analyzer_digest": analyzer["metadataDigest"],
        "greeting_sha256": sha256(app / "Greeting.txt"),
    }


def compare(xcode: dict, bazel: dict) -> dict:
    return {
        "same_tree": xcode["tree"] == bazel["tree"],
        "only_in_xcode": sorted(set(xcode["tree"]) - set(bazel["tree"])),
        "only_in_bazel": sorted(set(bazel["tree"]) - set(xcode["tree"])),
        "same_skillsc_bytes": xcode["skillsc_sha256"] == bazel["skillsc_sha256"],
        "same_skillsc_contents": xcode["skillsc"] == bazel["skillsc"],
        "same_analyzer_skills": xcode["analyzer_skills"] == bazel["analyzer_skills"],
        "same_analyzer_summary": xcode["analyzer_summary"] == bazel["analyzer_summary"],
        "same_analyzer_digest": xcode["analyzer_digest"] == bazel["analyzer_digest"],
        "same_actions": xcode["actions"] == bazel["actions"],
        "same_version": xcode["version"] == bazel["version"],
        "same_greeting": xcode["greeting_sha256"] == bazel["greeting_sha256"],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--xcode", type=Path, default=Path("/Applications/Xcode-27.3.0.app"))
    parser.add_argument("--bazelize", type=Path, default=REPOSITORY / ".build/debug/bazelize")
    arguments = parser.parse_args()

    shutil.rmtree(BUILD, ignore_errors=True)
    LOGS.mkdir(parents=True)
    runner = Runner(arguments.xcode / "Contents/Developer", arguments.bazelize.resolve())

    xcodebuild_version = runner.output("xcodebuild-version", ["xcodebuild", "-version"]).split()
    xcode_version = xcodebuild_version[1]
    toolchain = {
        "developer_dir": runner.env["DEVELOPER_DIR"],
        "xcodebuild": " ".join(xcodebuild_version),
        "bazel": runner.output("bazel-version", ["bazel", "--version"]).strip(),
        "tuist": runner.output("tuist-version", ["tuist", "version"]).strip(),
        "bazelize": runner.output("bazelize-version", [str(runner.bazelize), "--version"]).strip(),
        "bazelize_commit": runner.output("git-head", ["git", "rev-parse", "HEAD"], REPOSITORY).strip(),
    }

    xcode_build = build_xcode(runner)
    bazel_build = build_bazel(runner, xcode_version)
    products = bazel_build.pop("products")

    expected_skill = parse_skill(SOURCE_SKILL)
    apps = {}
    for app in APPS:
        xcode = metadata(runner, XCODE_PRODUCTS / f"{app}.app", f"xcode-{app}")
        bazel = metadata(runner, products[app], f"bazel-{app}")
        apps[app] = {"xcode": xcode, "bazel": bazel, "comparison": compare(xcode, bazel)}

    skills, control = apps["SkillsApp"], apps["ControlApp"]
    expectations = {
        "S1 Xcode compiled the skills bundle": bool(xcode_build["skills_command"]),
        "S1 Bazel used the selected Xcode":
            bazel_build["skills_action"]["environment"].get("XCODE_VERSION_OVERRIDE", "").startswith(xcode_version),
        "Current generator: SkillsApp rejected by rules_apple":
            bazel_build["current_generator"]["exit_status"] != 0 and bool(bazel_build["current_generator"]["rejection"]),
        "S2 Xcode skill matches SKILL.md": skills["xcode"]["analyzer_skills"] == [expected_skill],
        "S2 Bazel skill matches SKILL.md": skills["bazel"]["analyzer_skills"] == [expected_skill],
        "S2 Skills.skillsc contents equal": skills["comparison"]["same_skillsc_contents"],
        "S2 analyzer skills equal": skills["comparison"]["same_analyzer_skills"],
        "S2 no raw .skillsbundle in either product":
            not skills["xcode"]["raw_skillsbundle_entries"] and not skills["bazel"]["raw_skillsbundle_entries"],
        "S2 intents metadata equal": skills["comparison"]["same_actions"],
        "S2 resource equal": skills["comparison"]["same_greeting"],
        "S3 control has no skills in either product":
            control["xcode"]["skillsc"] is None and control["bazel"]["skillsc"] is None
            and not control["xcode"]["analyzer_skills"] and not control["bazel"]["analyzer_skills"],
        "S3 control intents metadata equal": control["comparison"]["same_actions"],
        "S3 control resource equal": control["comparison"]["same_greeting"],
        "S3 control tree equal": control["comparison"]["same_tree"],
        "S3 control BUILD untouched by the prototype": bazel_build["control_build_unchanged_by_prototype"],
    }

    RESULTS.write_text(json.dumps({
        "toolchain": toolchain,
        "xcode_build": xcode_build,
        "bazel_build": bazel_build,
        "expected_skill": expected_skill,
        "apps": apps,
        "expectations": expectations,
    }, indent=2, sort_keys=True) + "\n")

    print(json.dumps(toolchain, indent=2))
    for app, result in apps.items():
        print(f"{app}: {json.dumps(result['comparison'], indent=2)}")
    for name, passed in expectations.items():
        print(f"{'PASS' if passed else 'FAIL'}  {name}")
    print(f"Results: {RESULTS.relative_to(REPOSITORY)}")
    return 0 if all(expectations.values()) else 1


if __name__ == "__main__":
    sys.exit(main())
