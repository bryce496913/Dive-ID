"""The guided reports follow their measurements, and frozen sessions never appear in them."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FOLDER = ROOT / "Reports/Identification/CC-007F"
MEASURED = FOLDER / "GuidedComparison.json"
SCRIPT = Path(__file__).parent / "guided/report.py"


class ReportTests(unittest.TestCase):
    def test_reports_are_up_to_date(self):
        with tempfile.TemporaryDirectory() as folder:
            subprocess.run([sys.executable, "-B", str(SCRIPT), str(MEASURED), "--out", folder], check=True)
            for name in ("GuidedComparison.md", "QuestionEffectiveness.md", "GuidedRegressions.md"):
                self.assertEqual((Path(folder) / name).read_text(), (FOLDER / name).read_text(), f"run report.py again: {name}")

    def test_check_suites_carry_totals_only(self):
        results = json.loads(MEASURED.read_text())["results"]
        self.assertTrue(any("check" in r["suite"] for r in results))
        for result in results:
            if "check" in result["suite"]:
                self.assertNotIn("sessions", result, result["suite"])

    def test_a_policy_that_was_not_measured_is_refused(self):
        with tempfile.TemporaryDirectory() as folder:
            done = subprocess.run([sys.executable, "-B", str(SCRIPT), str(MEASURED), "--after", "other", "--out", folder], capture_output=True, text=True)
        self.assertNotEqual(done.returncode, 0)
        self.assertIn("not measured: other", done.stderr)


if __name__ == "__main__":
    unittest.main()
