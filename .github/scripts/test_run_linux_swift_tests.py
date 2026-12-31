import os
import subprocess
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path


SCRIPT = Path(__file__).with_name("run-linux-swift-tests.py")

# Stands in for `swift`: `test list` prints FAKE_TESTS, and a test run writes
# FAKE_XML as Swift Testing's report, records its arguments, and exits FAKE_EXIT.
FAKE_SWIFT = textwrap.dedent("""\
    #!/usr/bin/env python3
    import os, sys
    from pathlib import Path
    args = sys.argv[1:]
    if args[:2] == ["test", "list"]:
        print(os.environ["FAKE_TESTS"])
        sys.exit(0)
    Path(os.environ["FAKE_LOG"]).write_text("\\n".join(args))
    report = Path(args[args.index("--xunit-output") + 1])
    if "FAKE_XML" in os.environ:
        report.with_name(report.stem + "-swift-testing.xml").write_text(os.environ["FAKE_XML"])
    print("swift test output")
    sys.exit(int(os.environ.get("FAKE_EXIT", "0")))
    """)


def report(*cases):
    return ('<?xml version="1.0" encoding="UTF-8"?><testsuites><testsuite name="TestResults">'
            + "".join(cases) + "</testsuite></testsuites>")


def passed(name):
    return f'<testcase classname="Suite" name="{name}" time="0.1" />'


def skipped(name, reason):
    return f'<testcase classname="Suite" name="{name}"><skipped>{reason}</skipped></testcase>'


def failed(name):
    return f'<testcase classname="Suite" name="{name}"><failure message="boom" /></testcase>'


class RunLinuxSwiftTestsTests(unittest.TestCase):
    def setUp(self):
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary_directory.name)
        self.bin.mkdir()
        self.bin.joinpath("swift").write_text(FAKE_SWIFT)
        self.bin.joinpath("swift").chmod(0o755)
        self.scratch.mkdir()

    def tearDown(self):
        self.temporary_directory.cleanup()

    @property
    def bin(self):
        return self.root / "bin"

    @property
    def scratch(self):
        return self.root / "scratch"

    @property
    def skip_list(self):
        return self.root / "skipped.tsv"

    @property
    def step_summary(self):
        return self.root / "summary.md"

    @property
    def swift_test_arguments(self):
        return self.root / "swift-test-arguments"

    def run_tests(self, tests, excluded=(), xml=None, exit_status=0):
        self.skip_list.write_text("# test\treason\n" + "".join(f"{test}\tneeds xcrun\n" for test in excluded))
        env = {**os.environ, "PATH": f"{self.bin}{os.pathsep}{os.environ['PATH']}",
               "FAKE_TESTS": "\n".join(tests), "FAKE_LOG": str(self.swift_test_arguments),
               "FAKE_EXIT": str(exit_status), "GITHUB_STEP_SUMMARY": str(self.step_summary)}
        if xml is not None:
            env["FAKE_XML"] = xml
        return subprocess.run([sys.executable, str(SCRIPT), "--scratch-path", str(self.scratch),
                               "--skip-list", str(self.skip_list)],
                              env=env, text=True, capture_output=True)

    def test_runtime_skip_is_counted_apart_from_passed_with_its_reason(self):
        result = self.run_tests(["Suite/a()", "Suite/b()", "Suite/c()"], excluded=["Suite/c()"],
                                xml=report(passed("a()"), skipped("b()", "corpus is not checked out")))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Ran: 1 of 3 listed (1 passed, 0 failed)", result.stdout)
        self.assertIn("Skipped at runtime: 1\n", result.stdout)
        self.assertIn("Excluded by the skip list: 1", result.stdout)
        self.assertIn("Skipped at runtime: Suite/b(): corpus is not checked out", result.stdout)
        summary = self.step_summary.read_text()
        self.assertIn("| `Suite/b()` | corpus is not checked out |", summary)
        self.assertIn("| `Suite/c()` | needs xcrun |", summary)
        self.assertIn("--skip\n^Suite/c\\(\\)", self.swift_test_arguments.read_text())

    def test_no_executed_test_fails_the_run(self):
        cases = {
            "every test excluded": (["Suite/a()"], ["Suite/a()"], report()),
            "empty report": (["Suite/a()"], [], report()),
            "every test skipped at runtime": (["Suite/a()", "Suite/b()"], [],
                                              report(skipped("a()", "no corpus"), skipped("b()", "no corpus"))),
            "no report written": (["Suite/a()"], [], None),
        }
        for name, (tests, excluded, xml) in cases.items():
            with self.subTest(name):
                result = self.run_tests(tests, excluded=excluded, xml=xml)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("No Swift test ran", result.stderr)
                self.assertIn("Ran: 0 of", result.stdout)

    def test_failing_test_keeps_the_swift_exit_status(self):
        result = self.run_tests(["Suite/a()", "Suite/b()"],
                                xml=report(passed("a()"), failed("b()")), exit_status=7)
        self.assertEqual(result.returncode, 7)
        self.assertIn("Ran: 2 of 2 listed (1 passed, 1 failed)", result.stdout)

    def test_reported_failure_fails_even_if_swift_exits_zero(self):
        result = self.run_tests(["Suite/a()"], xml=report(failed("a()")))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("1 tests failed", result.stderr)

    def test_skip_list_entry_for_a_missing_test_fails_before_running(self):
        result = self.run_tests(["Suite/a()"], excluded=["Suite/gone()"], xml=report(passed("a()")))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Skipped tests that no longer exist:\nSuite/gone()", result.stderr)
        self.assertFalse(self.swift_test_arguments.exists())


if __name__ == "__main__":
    unittest.main()
