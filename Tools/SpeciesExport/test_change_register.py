"""The list of corrected species for Codex (CC-007I.1)."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import change_register as R  # noqa: E402


def species(**changed):
    return {**{f: "" for f in R.LOOKS}, "scientificName": "A b", "commonName": "Fish", "appearanceSHA256": "a", "contentSHA256": "c", **changed}


class ChangeRegisterTests(unittest.TestCase):
    def one(self, impact, shown):
        fix = {"speciesID": "1", "request": "R29", "illustrationImpact": impact}
        return dict(zip(R.HEADER, next(R.rows({"1": species()}, {"1": species(colours="red", appearanceSHA256="b")}, [fix], shown))))

    def test_only_a_changed_look_asks_for_a_comparison(self):
        shown = {"1": ("CX-008 batch 037", 1)}
        self.assertEqual(self.one("The spines.", shown)["visualComparisonRequired"], "yes")
        self.assertEqual(self.one("None: range only.", shown)["visualComparisonRequired"], "no")
        self.assertEqual(self.one("The spines.", {})["visualComparisonRequired"], "not applicable")

    def test_it_names_what_changed_and_keeps_both_texts(self):
        row = self.one("The spines.", {})
        self.assertEqual((row["changedFields"], row["previousExportText"], row["currentExportText"]), ("colours", '{"colours": ""}', '{"colours": "red"}'))
        self.assertEqual((row["previousAppearanceSHA256"], row["currentAppearanceSHA256"]), ("a", "b"))

    def test_every_picture_is_known_by_its_batch(self):
        shown = R.pictures()
        self.assertEqual(len(shown), 551)
        self.assertEqual(sum(where == "pilot" for where, _ in shown.values()), 20)


if __name__ == "__main__":
    unittest.main()
