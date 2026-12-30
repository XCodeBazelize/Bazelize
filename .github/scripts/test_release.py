#!/usr/bin/env python3
"""Release eligibility and previous-version selection are publishing boundaries."""

from argparse import Namespace
import importlib.util
import json
from pathlib import Path
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("release", Path(__file__).with_name("release.py"))
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


def ci_run(identifier=1, **changes):
    result = dict(id=identifier, head_sha="commit", head_branch="0.2.0", event="push",
                  status="completed", conclusion="success", html_url="https://example.test/run")
    result.update(changes)
    return result


def ci_runs(*runs):
    return json.dumps([{"workflow_runs": runs}])


def tag_ci(**polls):
    """`release.run` answering the tag lookup, then each workflow's runs poll by poll.

    A workflow's last answer repeats, so each one is written only until it settles.
    """
    remaining = {f"{name}.yml": list(answers) for name, answers in polls.items()}

    def answer(*args):
        if args[0] == "git":
            return "commit"
        workflow = next(name for name in remaining if f"/workflows/{name}/" in args[-1])
        answers = remaining[workflow]
        return ci_runs(*(answers.pop(0) if len(answers) > 1 else answers[0]))

    return answer


class ReleaseTests(unittest.TestCase):
    def test_only_matching_tag_push_can_qualify(self):
        unrelated = [ci_run(head_sha="other"), ci_run(head_branch="master"),
                     ci_run(event="pull_request"), ci_run(head_branch="v0.2.0")]
        self.assertIsNone(release.successful_run(unrelated, "0.2.0", "commit"))
        matching = ci_run(2)
        self.assertEqual(release.successful_run(unrelated + [matching], "0.2.0", "commit"), matching)

    def test_newer_pending_run_does_not_reuse_old_success(self):
        self.assertIsNone(release.successful_run(
            [ci_run(), ci_run(2, status="in_progress", conclusion=None)], "0.2.0", "commit"))

    def test_newer_failed_or_cancelled_run_blocks_publication(self):
        for conclusion in ["failure", "cancelled", "skipped", "timed_out"]:
            with self.subTest(conclusion=conclusion), self.assertRaises(ValueError):
                release.successful_run([ci_run(), ci_run(2, conclusion=conclusion)], "0.2.0", "commit")

    def test_gate_waits_for_every_workflow_then_selects_swift_artifact(self):
        args = Namespace(tag="0.2.0", sha="commit", repository="owner/repo")
        answer = tag_ci(
            swift=[[ci_run(head_branch="master")], [ci_run(2)]],
            compatibility=[[ci_run(status="queued", conclusion=None)],
                           [ci_run(status="in_progress", conclusion=None)], [ci_run(3)]],
            linux=[[], [ci_run(9)]])
        with patch.object(release, "run", side_effect=answer), \
                patch.object(release.subprocess, "run"), \
                patch.object(release.time, "sleep") as sleep:
            self.assertEqual(release.gate(args), {"run_id": "2"})
        self.assertEqual(sleep.call_count, 2)

    def test_gate_fails_if_compatibility_fails_while_swift_is_pending(self):
        args = Namespace(tag="0.2.0", sha="commit", repository="owner/repo")
        for conclusion in ["failure", "cancelled"]:
            answer = tag_ci(swift=[[ci_run(status="in_progress", conclusion=None)]],
                            compatibility=[[ci_run(conclusion=conclusion)]],
                            linux=[[ci_run()]])
            with self.subTest(conclusion=conclusion), \
                    patch.object(release, "run", side_effect=answer), \
                    patch.object(release.subprocess, "run"), \
                    patch.object(release.time, "sleep") as sleep:
                with self.assertRaises(ValueError):
                    release.gate(args)
                sleep.assert_not_called()

    def test_gate_fails_if_linux_fails_although_the_macos_workflows_pass(self):
        args = Namespace(tag="0.2.0", sha="commit", repository="owner/repo")
        for conclusion in ["failure", "cancelled", "timed_out"]:
            answer = tag_ci(swift=[[ci_run()]], compatibility=[[ci_run()]],
                            linux=[[ci_run(conclusion=conclusion)]])
            with self.subTest(conclusion=conclusion), \
                    patch.object(release, "run", side_effect=answer), \
                    patch.object(release.subprocess, "run"), \
                    patch.object(release.time, "sleep"):
                with self.assertRaises(ValueError):
                    release.gate(args)

    def test_gate_waits_while_linux_has_only_runs_that_cannot_qualify(self):
        args = Namespace(tag="0.2.0", sha="commit", repository="owner/repo")
        # A manual run, a pull request run, another commit and a pending run all
        # leave the tag without its Linux result.
        unqualified = [ci_run(5, event="workflow_dispatch"), ci_run(6, event="pull_request"),
                       ci_run(7, head_sha="other"), ci_run(8, status="in_progress", conclusion=None)]
        answer = tag_ci(swift=[[ci_run(2)]], compatibility=[[ci_run(3)]],
                        linux=[unqualified, unqualified, unqualified + [ci_run(9)]])
        with patch.object(release, "run", side_effect=answer), \
                patch.object(release.subprocess, "run"), \
                patch.object(release.time, "sleep") as sleep:
            self.assertEqual(release.gate(args), {"run_id": "2"})
        self.assertEqual(sleep.call_count, 2)

    def test_gate_rejects_nonstable_tags_before_waiting(self):
        for tag in ["master", "0.2.0-rc.1", "v01.2.3"]:
            with self.subTest(tag=tag), patch.object(release, "run") as command:
                args = Namespace(tag=tag, sha="commit", repository="owner/repo")
                self.assertEqual(release.gate(args), {})
                command.assert_not_called()

    def test_previous_tag_is_numeric_and_older(self):
        self.assertEqual(release.previous_tag(
            ["temp", "0.0.4", "0.1.0", "v0.1.9", "0.1.10", "0.2.0", "1.0.0"], "v0.2.0"), "0.1.10")

    def test_initial_release_requires_explicit_setup(self):
        with self.assertRaises(ValueError):
            release.previous_tag(["temp", "0.2.0"], "0.2.0")

    def test_asset_must_hold_exactly_the_architectures_its_name_says(self):
        mismatches = [("arm64", "x86_64"), ("x86_64", "arm64 x86_64"), ("universal", "arm64"),
                      ("universal", "x86_64"), ("arm64", "arm64 x86_64")]
        for name, archs in mismatches:
            with self.subTest(name=name, archs=archs), \
                    patch.object(release, "run", return_value=archs) as command:
                with self.assertRaises(ValueError):
                    release.check_binary("0.2.0", name, Path("bazelize"))
                command.assert_called_once()

    def test_every_slice_must_report_the_tag_version(self):
        def run(*args):
            if args[0] == "lipo":
                return "arm64 x86_64"
            return "0.1.9" if args[1] == "-x86_64" else "0.2.0"
        with patch.object(release, "run", side_effect=run):
            with self.assertRaises(ValueError):
                release.check_binary("v0.2.0", "universal", Path("bazelize"))

    def test_matching_asset_runs_each_slice_with_arch(self):
        calls = []

        def run(*args):
            calls.append(args)
            return "arm64 x86_64" if args[0] == "lipo" else "0.2.0"
        with patch.object(release, "run", side_effect=run):
            release.check_binary("v0.2.0", "universal", Path("bazelize"))
        self.assertEqual([c[1] for c in calls if c[0] == "arch"], ["-arm64", "-x86_64"])

    def test_nonstable_tags_do_not_become_releases(self):
        for tag in ["temp", "01.2.3", "0.2.0-rc.1", "0.2.0/extra"]:
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                release.version(tag)


if __name__ == "__main__":
    unittest.main()
