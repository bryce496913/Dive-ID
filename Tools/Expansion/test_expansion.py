"""python3 -m unittest discover -s Tools/Expansion -p 'test_*.py'"""
import copy
import json
import re
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import expansion as X  # noqa: E402
import staged  # noqa: E402

try:
    import reports
except ImportError:  # pragma: no cover
    reports = None


class StagedSet(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.entries, cls.records, cls.rows = X.assemble()
        mine = {r["id"] for r in cls.records}
        cls.catalogue = [r for r in json.loads((X.PACK / "Creatures.json").read_text()) if r["id"] not in mine]

    def check(self, records=None, entries=None, rows=None):
        return X.problems(entries or self.entries, records or self.records, rows or self.rows, self.catalogue)

    def changed(self, **values):
        records = copy.deepcopy(self.records)
        records[0].update(values)
        return [(rule) for _, rule, _ in self.check(records=records)]

    def test_the_files_are_built_from_what_was_written(self):
        for path, text in X.outputs():
            self.assertEqual(path.read_text(encoding="utf-8"), text, path.name)

    def test_the_reports_are_current(self):
        for name, text in reports.outputs()[0].items():
            self.assertEqual((X.REPORTS / name).read_text(encoding="utf-8"), text, name)

    def test_every_rule_passes(self):
        self.assertEqual(self.check(), [])

    def test_no_record_claims_a_person_or_a_picture(self):
        for r in self.records:
            self.assertEqual((r["review"]["status"], r["review"]["verifiedBy"], r["review"]["reviewDate"], r["bundledImage"]), ("draft", None, None, None))
            self.assertIn("no person has reviewed it", r["review"]["reviewerNotes"])

    def test_every_statement_has_a_source(self):
        sources = json.loads(X.SOURCES.read_text())["species"]
        for e, r in zip(self.entries, self.records):
            for key in e["s"].split():
                self.assertIn(key, sources[e["name"]], e["name"])
            self.assertTrue(all(s["sourceURL"].startswith("https://") and s["accessedDate"] for s in r["dataSources"]))
            if X.colours_of(e) or X.patterns_of(e):
                self.assertTrue([k for k in e["s"].split()], e["name"])

    def test_what_is_unknown_stays_empty(self):
        for e, r in zip(self.entries, self.records):
            if "z" not in e:
                self.assertIsNone(r["maximumSizeCentimeters"])
                self.assertIsNone(r["measurements"])

    def test_the_borrowed_shell_is_never_a_trait(self):
        for e, row in zip(self.entries, self.rows):
            if e["group"] == "hermit crab":
                self.assertNotIn("shell", {o.get("region") for o in row["observations"]} | {o.get("value") for o in row["observations"]}, e["name"])

    def test_ids_never_depend_on_a_name(self):
        entry = {"name": "Old name"}
        source = {"server": "slb", "code": 5}
        self.assertEqual(X.species_id(entry, source), X.species_id({"name": "New name"}, source))
        self.assertFalse({r["id"] for r in self.records} & {r["id"] for r in self.catalogue})

    def test_duplicates_are_found(self):
        first = self.catalogue[0]
        self.assertIn("duplicate", self.changed(scientificName=first["scientificName"]))
        self.assertIn("identity", self.changed(id=first["id"]))
        self.assertIn("common name", self.changed(commonName=first["commonName"].lower().replace(" ", "-", 1)))
        self.assertIn("duplicate", self.changed(aliases=[first["scientificName"]]))
        self.assertIn("duplicate", self.changed(scientificName=self.records[1]["scientificName"]))
        self.assertEqual(X.epithet_key("Linckia multiforii"), X.epithet_key("Linckia multifori"))

    def test_bad_values_are_found(self):
        self.assertTrue(self.changed(minimumDepthMeters=50.0, maximumDepthMeters=10.0))
        self.assertIn("review", self.changed(review={"status": "verified", "reviewerNotes": "", "reviewDate": None, "verifiedBy": "An agent"}))
        self.assertIn("image", self.changed(imageAssetName="picture"))
        entries = copy.deepcopy(self.entries)
        star = next(i for i, e in enumerate(entries) if e["group"] == "sea star")
        entries[star]["f"] = "fiveArms manyArms"
        self.assertIn("contradiction", [rule for _, rule, _ in self.check(entries=entries)])
        entries[star]["f"] = "smoothSkin"
        self.assertIn("contradiction", [rule for _, rule, _ in self.check(entries=entries)], "no number of arms")
        entries[star].pop("t")
        self.assertIn("evidence", [rule for _, rule, _ in self.check(entries=entries)])
        entries[star]["z"] = "20 totalLength"
        self.assertIn("measurement", [rule for _, rule, _ in self.check(entries=entries)])

    def test_mistakes_in_the_written_file_stop_the_build(self):
        for text in ("@ A b | C | \n", "== sea star\n@ A b | C\n", "== sea star\n@ A b | C | \nq what\n", "== sea star\n@ A b | C | \nc body:red\nc body:blue\n", "== dragons\n"):
            with self.assertRaises(X.ExpansionError, msg=text):
                X.read_species(text)
        with self.assertRaises(X.ExpansionError):
            X.patterns_of({"name": "A b", "p": "spots:mauvish"})

    def test_rejected_candidates_have_reasons_and_are_not_staged(self):
        rows, names = list(reports.rejected()), {r["scientificName"] for r in self.records}
        self.assertEqual(len({r[1] for r in rows}), len(rows))
        for group, name, outcome, reason in rows:
            self.assertTrue(outcome and reason.endswith("."), name)
            self.assertNotIn(name, names)
            self.assertRegex(name, r"^[A-Z][a-z]+ [a-z]+$")

    def test_no_sentence_is_copied_from_a_record_of_the_catalogue(self):
        known = {t for r in self.catalogue for t in r["distinguishingFeatures"]}
        for r in self.records:
            self.assertFalse(known & set(r["distinguishingFeatures"]) - {"Active at night."}, r["scientificName"])


class Activation(unittest.TestCase):
    def folder(self, records, **decision):
        root = Path(tempfile.mkdtemp())
        self.addCleanup(__import__("shutil").rmtree, root)
        (root / "Expansion1").mkdir()
        text = X.records_text(records)
        (root / "Expansion1/Records.json").write_text(text, encoding="utf-8")
        import hashlib
        if decision:
            (root / "Expansion1" / staged.ACTIVATION).write_text(json.dumps({"authorizedBy": "Test", "date": "2026-01-01", "decision": "Test", "recordsSHA256": hashlib.sha256(text.encode()).hexdigest(), "batch": X.BATCH, "exclude": [], **decision}))
        return root

    def records(self):
        return copy.deepcopy(json.loads(X.RECORDS.read_text())[:3])

    def test_nothing_counts_without_a_decision(self):
        self.assertEqual(staged.activated(self.folder(self.records())), [])
        self.assertEqual(staged.risk(self.folder(self.records())), {})

    def test_an_authorised_set_counts_less_what_was_left_out(self):
        records = self.records()
        root = self.folder(records, exclude=[records[1]["id"]])
        kept = staged.activated(root)[0]["records"]
        self.assertEqual([r["id"] for r in kept], [records[0]["id"], records[2]["id"]])
        self.assertFalse(any(s["speciesID"] == records[1]["id"] for r in kept for s in r["similarSpecies"]))
        self.assertEqual({row["batch"] for row in staged.risk(root).values()}, {X.BATCH})

    def test_a_record_changed_after_the_decision_stops_everything(self):
        root = self.folder(self.records(), date="2026-01-02")
        path = root / "Expansion1/Records.json"
        path.write_text(re.sub("Reaches", "Grows to", path.read_text(encoding="utf-8")), encoding="utf-8")
        with self.assertRaises(staged.ActivationError):
            staged.activated(root)

    def test_the_repository_has_no_hidden_activation(self):
        """Drafts enter only with the owner's decision on record."""
        for item in staged.activated():
            self.assertTrue(item["decision"]["authorizedBy"] and item["decision"]["decision"])
            self.assertNotEqual(item["decision"]["authorizedBy"], "trial import")

    def test_the_set_is_in_as_drafts_and_nobody_has_approved_it(self):
        ids = {r["id"] for r in json.loads(X.RECORDS.read_text())}
        shown = {r["id"]: r for r in json.loads((X.PACK / "Creatures.json").read_text())}
        self.assertEqual(ids - set(shown), {i for item in staged.activated() for i in item["decision"]["exclude"]})
        self.assertEqual({shown[i]["review"]["status"] for i in ids & set(shown)}, {"draft"})
        manifest = json.loads((X.PACK / "PackManifest.json").read_text())
        self.assertEqual(manifest["publicationEligibleRecordCount"], len(set(shown) - ids))

    def test_the_trial_was_of_these_records(self):
        import hashlib
        trial = json.loads((X.FOLDER / "Trial.json").read_text())
        self.assertEqual(trial["staged"], hashlib.sha256(X.RECORDS.read_bytes()).hexdigest(), "run expansion.py trial again")
        self.assertTrue(trial["existingIDsKept"] and trial["existingRecordsUnchanged"] and trial["existingSearchEvidenceUnchanged"])
        self.assertEqual(trial["changedWithoutActivation"], [])
        self.assertTrue(trial["afterRollback"]["sameCatalogue"] and trial["afterRollback"]["sameSearchEvidence"])
        self.assertTrue(all(trial.get("sameAsHere", {}).values()))


if __name__ == "__main__":
    unittest.main()
