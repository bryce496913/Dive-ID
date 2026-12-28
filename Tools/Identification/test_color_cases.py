"""The colour evaluation: frozen fixtures, enough cases, and check totals only."""
import json
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = Path(__file__).parent / "color/make_cases.py"
REPORTS = [ROOT / "Reports/Identification" / name for name in ("ColorEvaluation.json", "Baselines/CC-007C/ColorEvaluation.json")]


class ColorCaseTests(unittest.TestCase):
    def test_fixtures_follow_their_text_and_the_protocol(self):
        done = subprocess.run([sys.executable, "-B", str(SCRIPT), "--check"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)

    def test_the_reports_cover_enough_and_name_no_check_case(self):
        for path in REPORTS:
            suites = json.loads(path.read_text())["suites"]
            self.assertEqual(len(suites), 2, path)
            self.assertGreaterEqual(sum(suite["cases"] for suite in suites), 150, path)
            check = next(suite for suite in suites if "check" in suite["suiteID"])
            self.assertNotIn("results", check, path)
            self.assertNotIn("kinds", check, path)


if __name__ == "__main__":
    unittest.main()
