"""What must hold for every staged set after the first, and between the sets."""
import json
import subprocess
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import expansion as X  # noqa: E402

LATER = sorted(n for n in X.SETS if n > 1)


def tool(*words):
    return subprocess.run([sys.executable, "-B", str(HERE / "expansion.py"), *words], capture_output=True, text=True)


class LaterSets(unittest.TestCase):
    def setUp(self):
        self.addCleanup(X.use, X.NUMBER)

    def each(self):
        for number in LATER:
            X.use(number)
            with self.subTest(set=number):
                yield X.assemble()

    def test_the_files_are_built_from_what_was_written_and_every_rule_passes(self):
        for number in LATER:
            with self.subTest(set=number):
                self.assertEqual(tool("--set", str(number), "build", "--check").returncode, 0)
                self.assertIn("0 problems", tool("--set", str(number), "check").stdout)

    def test_ids_batches_and_names_are_shared_with_no_other_set(self):
        seen, batches = {}, set()
        for number in sorted(X.SETS):
            X.use(number)
            self.assertNotIn(X.BATCH, batches)
            batches.add(X.BATCH)
            for record in json.loads(X.RECORDS.read_text(encoding="utf-8")):
                for key in {record["id"], record["scientificName"].lower(), record["commonName"].lower()}:  # the same word where it has no English name
                    self.assertFalse(key in seen, f"{key} is in set {seen.get(key)} and {number}")
                    seen[key] = number

    def test_they_are_drafts_without_a_person_or_a_picture(self):
        for _, records, _ in self.each():
            for r in records:
                self.assertEqual((r["review"]["status"], r["review"]["verifiedBy"], r["review"]["reviewDate"], r["bundledImage"], r["imageAssetName"]), ("draft", None, None, None, None), r["scientificName"])

    def test_every_statement_has_a_source_that_was_read(self):
        for entries, records, rows in self.each():
            sources = json.loads(X.SOURCES.read_text(encoding="utf-8"))["species"]
            for e in entries:
                self.assertTrue(set(e["s"].split()) <= set(sources[e["name"]]), e["name"])
                self.assertTrue([k for k in e["s"].split() if k != "b"], f"{e['name']} was only looked up in a table")
            self.assertEqual({r["id"] for r in records}, {r["id"] for r in records if r["dataSources"]})

    def test_what_no_source_says_stays_empty(self):
        for entries, records, _ in self.each():
            for e, r in zip(entries, records):
                self.assertEqual("z" in e, r["maximumSizeCentimeters"] is not None, e["name"])
                if not {"c", "p"} & set(e):
                    self.assertEqual((r["colors"], r["markings"]), ([], []))

    def test_only_true_nudibranchs_and_mantis_shrimps_are_in_set_2(self):
        X.use(2)
        orders = {(e["group"], r["taxonomy"]["order"]) for e, r in zip(*X.assemble()[:2])}
        self.assertEqual(orders, {("nudibranch", "Nudibranchia"), ("nudibranch", "Doridida"), ("mantis shrimp", "Stomatopoda")})

    def test_rejected_candidates_have_reasons_and_are_not_staged(self):
        for number in LATER:
            out = subprocess.run([sys.executable, "-B", "-c", f"import expansion as X; X.use({number})\nimport json, reports as R\nprint(json.dumps(list(R.rejected())))"], cwd=HERE, capture_output=True, text=True)
            rows = json.loads(out.stdout)
            X.use(number)
            staged = {e["name"] for e in X.assemble()[0]}
            self.assertTrue(rows)
            self.assertEqual(len({name for _, name, _, _ in rows}), len(rows))
            for _, name, outcome, reason in rows:
                self.assertTrue(outcome and reason, name)
                self.assertNotIn(name, staged)

    def test_the_reports_are_current(self):
        for number in LATER:
            code = f"import expansion as X; X.use({number})\nimport rosters\nfiles, pairs, _ = rosters.outputs()\nbad = [n for n, t in files.items() if (X.REPORTS / n).read_text(encoding='utf-8') != t]\nbad += [] if (X.REPORTS / 'LookalikeAnalysis.md').read_text(encoding='utf-8').endswith(pairs) else ['LookalikeAnalysis.md']\nprint(bad)"
            out = subprocess.run([sys.executable, "-B", "-c", code], cwd=HERE, capture_output=True, text=True)
            self.assertEqual(out.stdout.strip(), "[]", out.stderr[-500:])

    def test_the_trial_was_of_these_records_and_could_be_undone(self):
        import hashlib
        for number in LATER:
            X.use(number)
            trial = json.loads((X.FOLDER / "Trial.json").read_text(encoding="utf-8"))
            self.assertEqual(trial["staged"], hashlib.sha256(X.RECORDS.read_bytes()).hexdigest())
            self.assertTrue(trial["existingIDsKept"] and trial["existingRecordsUnchanged"] and trial["addedAreAllDrafts"] and trial["afterRollback"]["sameCatalogue"])
            self.assertEqual((trial["changedWithoutActivation"], trial["addedWithAnImage"]), ([], 0))
            # The species export is written anew each way, and carries the commit it was made at.
            different = [n for n in trial["afterRollback"]["differentFiles"] if not n.startswith("exports/species/")]
            self.assertEqual((different, trial["afterRollback"]["exportDiffersOnlyInItsStamp"]), ([], True))

    def test_set_2_waits_for_a_named_person(self):
        X.use(2)
        path = X.FOLDER / "Activation.json"
        catalogue = {r["id"] for r in json.loads((X.PACK / "Creatures.json").read_text(encoding="utf-8"))}
        mine = {r["id"] for r in json.loads(X.RECORDS.read_text(encoding="utf-8"))}
        if path.is_file():
            decision = json.loads(path.read_text(encoding="utf-8"))
            self.assertTrue(decision["authorizedBy"] and decision["decision"])
        else:
            self.assertFalse(mine & catalogue, "staged species are in the app without a decision")


if __name__ == "__main__":
    unittest.main()
