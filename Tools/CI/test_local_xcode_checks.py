"""The Mac check's own logic, with stand-ins for xcodebuild, xcrun and what they build.

This proves what the script reports. It builds nothing, and says nothing about whether the app compiles.
"""
import os
import pathlib
import shutil
import subprocess
import tempfile
import unittest

from check_internal_instrumentation import HEALTH_MARKERS, LITERAL_MARKERS

ROOT = pathlib.Path(__file__).resolve().parents[2]
XCODEBUILD = r'''#!/bin/bash
[ "$1" = -version ] && { echo "Xcode ${FAKE_XCODE:-26.0}"; echo "Build version 1A1"; exit 0; }
echo "$@" >> "$FAKE_LOG"
case "$*" in *-showBuildSettings*) echo "[]"; exit 0;; esac
config=Debug; while [ $# -gt 0 ]; do case "$1" in -configuration) config="$2";; -derivedDataPath) data="$2";; esac; last="$1"; all="$all $1"; shift; done
case "$all" in
  *DiveIDTests*) echo "Executed 12 tests, with ${FAKE_TEST_FAILURES:-0} failures (0 unexpected) in 1.0 (1.0) seconds"
    [ -z "$FAKE_TEST_FAILURES" ] && exit 0; echo "Test Case '-[DiveIDTests.SomeTests testThing]' failed (0.1 seconds)."; exit 65;;
  *DiveIDUITests*) exit 0;;
esac
if [ "$FAKE_BROKEN" = "$config" ]; then echo "$HOME/x/Thing.swift:3:9: error: cannot find 'thing' in scope"; echo "** BUILD FAILED **"; exit 65; fi
app="$data/Build/Products/$config-iphonesimulator/DiveID.app"; mkdir -p "$app"; cp "$FAKE_APPS/$config" "$app/DiveID"
'''
XCRUN = r'''#!/bin/bash
[ "$1" = swift ] && { echo "Swift version 6.2"; exit 0; }
cat "$FAKE_DEVICES"
'''
DEVICES = '''{"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-26-0": [
 {"name": "iPhone 17", "udid": "BIG", "isAvailable": true}, {"name": "iPhone 16e", "udid": "SMALL", "isAvailable": true}],
 "com.apple.CoreSimulator.SimRuntime.iOS-17-5": [{"name": "iPhone SE (3rd generation)", "udid": "OLD", "isAvailable": true}]}}'''


@unittest.skipUnless(shutil.which("bash"), "needs bash")
class LocalXcodeChecksTests(unittest.TestCase):
    def setUp(self):
        self.directory = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.directory)
        self.project, fakes = self.directory / "project", self.directory / "bin"
        for path in ("Tools/CI", "Tools/PilotIllustrations", "home", "tmp", "apps"):
            (self.project / path if path.startswith("Tools") else self.directory / path).mkdir(parents=True)
        fakes.mkdir()
        for name in ("local_xcode_checks.sh", "check_internal_instrumentation.py"):
            shutil.copy(ROOT / "Tools/CI" / name, self.project / "Tools/CI" / name)
        (self.project / "Tools/CI/validate_xcode_settings.py").write_text("")
        (self.project / "Tools/PilotIllustrations/check_build.py").write_text("")
        for name, text in (("xcodebuild", XCODEBUILD), ("xcrun", XCRUN)):
            (fakes / name).write_text(text)
            (fakes / name).chmod(0o755)
        (self.directory / "devices.json").write_text(DEVICES)
        report = b"\0".join(marker.encode() for marker in HEALTH_MARKERS)
        literals = b"\0".join(marker.encode() for marker in LITERAL_MARKERS)
        for config, contents in (("Release", report), ("Internal", literals + b"\0" + report), ("Debug", literals + b"\0" + report)):
            (self.directory / "apps" / config).write_bytes(b"\xcf\xfa\xed\xfe" + contents)
        self.fakes = fakes

    def check(self, *arguments, path=None, **environment):
        log = self.directory / "calls.log"
        log.write_text("")
        done = subprocess.run(["bash", str(self.project / "Tools/CI/local_xcode_checks.sh"), *arguments], capture_output=True, text=True, env={
            "PATH": path or f"{self.fakes}:{os.environ['PATH']}", "HOME": str(self.directory / "home"), "TMPDIR": str(self.directory / "tmp"),
            "FAKE_LOG": str(log), "FAKE_APPS": str(self.directory / "apps"), "FAKE_DEVICES": str(self.directory / "devices.json"), **environment})
        report = self.project / "build/xcode-check-report.txt"
        return done, report.read_text() if report.exists() else "", log.read_text()

    def test_all_passed_leaves_only_the_report(self):
        done, report, calls = self.check()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn("RESULT: all passed", report)
        self.assertIn("Executed 12 tests", report)
        self.assertIn("Simulator: iPhone 17, iOS 26.0", report)
        self.assertIn("id=BIG", calls)
        self.assertEqual(list((self.directory / "tmp").iterdir()), [])

    def test_a_compile_error_is_in_the_report_without_the_home_folder(self):
        done, report, _ = self.check(FAKE_BROKEN="Debug")
        self.assertEqual(done.returncode, 1)
        self.assertIn("~/x/Thing.swift:3:9: error: cannot find 'thing' in scope", report)
        self.assertNotIn(str(self.directory / "home"), report)
        self.assertIn("skipped  unit-tests: the Debug build failed", report)
        self.assertIn("ok       release-build", report, "one failure doesn't hide the others")
        self.assertIn("RESULT: FAILED: debug-build", report)
        kept = list((self.directory / "tmp").iterdir())
        self.assertEqual(len(kept), 1, "the logs stay")
        self.assertFalse((kept[0] / "release").exists(), "the builds don't")

    def test_a_failed_test_is_named(self):
        done, report, _ = self.check("--no-ui", FAKE_TEST_FAILURES="1")
        self.assertEqual(done.returncode, 1)
        self.assertIn("SomeTests testThing]' failed", report)
        self.assertIn("RESULT: FAILED: unit-tests", report)

    def test_what_was_left_out_is_never_called_passed(self):
        done, report, _ = self.check("--no-ui")
        self.assertEqual(done.returncode, 0)
        self.assertNotIn("all passed", report)
        self.assertIn("Not run: ui-tests", report)

    def test_the_small_phone(self):
        _, report, calls = self.check("--small")
        self.assertIn("Small iPhone: iPhone 16e, iOS 26.0", report, "iOS 17 can't run the app")
        self.assertIn("id=SMALL", calls)

    def test_the_actions_that_damage_the_index_fail_in_release(self):
        shutil.copy(self.directory / "apps/Debug", self.directory / "apps/Release")
        done, report, _ = self.check()
        self.assertEqual(done.returncode, 1)
        self.assertIn("RESULT: FAILED: instrumentation-release", report)

    def test_an_old_or_missing_xcode_says_so(self):
        done, report, calls = self.check(FAKE_XCODE="16.4")
        self.assertEqual((done.returncode, calls), (1, ""))
        self.assertIn("Xcode 26 or later is needed", report)
        (self.fakes / "xcodebuild").unlink()
        done, report, _ = self.check()
        self.assertEqual(done.returncode, 1)
        self.assertIn("xcodebuild isn't here", report)
        self.assertNotIn("passed", report)

    def test_an_unknown_option_runs_nothing(self):
        done, _, calls = self.check("--fast")
        self.assertEqual((done.returncode, calls), (2, ""))


if __name__ == "__main__":
    unittest.main()
