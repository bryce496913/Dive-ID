"""The visual-builder evaluation: frozen fixtures, enough cases, and check totals only."""
import json
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = Path(__file__).parent / "visual/make_cases.py"
REPORT = ROOT / "Reports/Identification/VisualEvaluation.json"


class VisualCaseTests(unittest.TestCase):
    def test_fixtures_follow_their_text_and_the_protocol(self):
        done = subprocess.run([sys.executable, "-B", str(SCRIPT), "--check"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)

    def test_the_report_names_no_check_case(self):
        report = json.loads(REPORT.read_text())
        suites = {suite["suiteID"]: suite for suite in report["suites"]}
        check = next(suite for name, suite in suites.items() if "check" in name)
        self.assertEqual(len(suites), 2)
        self.assertGreaterEqual(sum(suite["cases"] for suite in suites.values()), 100)
        self.assertNotIn("results", check)
        self.assertNotIn("typeTotals", check)


if __name__ == "__main__":
    unittest.main()
