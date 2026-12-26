import csv
import io
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import check_build  # noqa: E402
import import_pilot as P  # noqa: E402

contract = P.contract
SELECTION = json.loads((HERE / "selection.json").read_text())
PACK = P.ROOT / SELECTION["collection"]


class ImportTests(unittest.TestCase):
    """The committed folder, then what happens to a damaged copy of the review pack."""

    @classmethod
    def setUpClass(cls):
        cls.files, cls.inventory, cls.problems = P.build(SELECTION)
        cls.manifest = json.loads(cls.files[P.MANIFEST])

    def test_the_committed_folder_is_current(self):
        self.assertEqual(self.problems, [])
        self.assertEqual(P.differences(self.files, self.inventory), [])

    def test_all_twenty_are_there_once_as_reviewed(self):
        rows = list(csv.DictReader((PACK / "human-review.csv").open(newline="")))
        self.assertEqual({(a["pilot"]["number"], a["speciesID"], a["revision"], a["display"]["sha256"], a["thumbnail"]["sha256"]) for a in self.manifest["assets"]},
                         {(r["id"], r["speciesId"], int(r["revision"]), r["displaySHA256"], r["thumbnailSHA256"]) for r in rows})
        self.assertEqual(len(rows), 20)
        self.assertEqual(len(self.files), 41, "two pictures each and the manifest: no masters, sheets or records")
        for asset in self.manifest["assets"]:
            row = next(r for r in rows if r["id"] == asset["pilot"]["number"])
            for status in ("scientificQA", "technicalQA", "visualQA", "severity"): self.assertEqual(asset["pilot"][status], row[status])

    def test_the_manifest_follows_the_contract_but_can_never_be_a_production_one(self):
        catalogue = P.catalogue()
        self.assertTrue(contract.validate_manifest(self.manifest, catalogue)[0], "the contract has no `pilot` purpose")
        plain = self.manifest | {"purpose": "example", "assets": [{k: v for k, v in a.items() if k != "pilot"} for a in self.manifest["assets"]]}
        self.assertEqual(contract.validate_manifest(plain, catalogue, files=P.OUT), ([], []))
        for purpose in ("example", "production"):
            self.assertTrue(contract.validate_manifest(plain | {"purpose": purpose}, catalogue, P.OUT, production=True)[0])
        self.assertFalse(any(a["productionEligible"] for a in self.manifest["assets"]))

    def test_a_second_run_changes_nothing_and_leftovers_are_removed(self):
        with tempfile.TemporaryDirectory() as directory:
            out, inventory = Path(directory) / "out", Path(directory) / "inventory.csv"
            P.write(self.files, self.inventory, out, inventory)
            before = {p: p.stat().st_mtime_ns for p in out.rglob("*.webp")}
            old = out / "display/superseded-r1.webp"
            old.write_bytes(b"old")
            self.assertEqual(P.differences(self.files, self.inventory, out, inventory), ["not selected: display/superseded-r1.webp"])
            P.write(self.files, self.inventory, out, inventory)
            self.assertEqual({p: p.stat().st_mtime_ns for p in out.rglob("*.webp")}, before)
            self.assertEqual(P.differences(self.files, self.inventory, out, inventory), [])
            self.assertEqual(P.build(SELECTION), (self.files, self.inventory, self.problems))

    def blocked(self, change, selection=None):
        """The problem reported for pilot 02 when `change` is made to a copy of the pack; the others are unaffected."""
        with tempfile.TemporaryDirectory() as directory:
            pack = Path(directory) / "pack"
            pack.mkdir()
            shutil.copy(PACK / "human-review.csv", pack)
            for folder in ("display", "thumbnails"): shutil.copytree(PACK / folder, pack / folder)
            for choice in SELECTION["pilots"]:
                (pack / choice["id"]).mkdir()
                shutil.copy(PACK / choice["id"] / "review.json", pack / choice["id"])
            change(pack)
            files, inventory, problems = P.build((selection or SELECTION) | {"collection": "pack"}, root=Path(directory))
        self.assertEqual(len(problems), 1, problems)
        self.assertTrue(problems[0].startswith("02: "))
        self.assertEqual(len(json.loads(files[P.MANIFEST])["assets"]), 19)
        row = next(r for r in csv.DictReader(io.StringIO(inventory)) if r["pilot"] == "02")
        self.assertEqual(row["integration"], "BLOCKED")
        self.assertIn(row["problem"], problems[0])
        return problems[0]

    def edit(self, **values):
        """A change to pilot 02 in both of Codex's records."""
        def change(pack):
            path = pack / "02/review.json"
            path.write_text(json.dumps(json.loads(path.read_text()) | values))
            with (pack / "human-review.csv").open(newline="") as handle: rows = list(csv.DictReader(handle))
            for row in rows:
                if row["id"] == "02": row.update({k: str(v) for k, v in values.items() if k in row})
            with (pack / "human-review.csv").open("w", newline="") as handle:
                writer = csv.DictWriter(handle, rows[0].keys()); writer.writeheader(); writer.writerows(rows)
        return change

    def test_a_missing_damaged_or_swapped_file_blocks_only_that_candidate(self):
        display = next((PACK / "display").glob("c0054f78*")).name
        thumbnail = next((PACK / "thumbnails").glob("c0054f78*")).name
        self.assertIn("display file is missing", self.blocked(lambda p: (p / "display" / display).unlink()))
        self.assertIn("thumbnail file is missing", self.blocked(lambda p: (p / "thumbnails" / thumbnail).unlink()))
        self.assertIn("isn't the one that was reviewed", self.blocked(lambda p: (p / "display" / display).write_bytes(b"damaged")))
        other = next((PACK / "display").glob("7ebe7f91*"))
        self.assertIn("isn't the one that was reviewed", self.blocked(lambda p: shutil.copy(other, p / "display" / display)))

    def test_another_species_name_or_revision_is_never_substituted(self):
        self.assertIn("the catalogue calls this species", self.blocked(self.edit(scientificName="Zanclus cornutus")))
        self.assertIn("name another species", self.blocked(self.edit(speciesId="5f7f428a-5382-5056-af3c-c86af81e06d1")))
        self.assertIn("r2 is selected but the review is at r3", self.blocked(self.edit(revision=3)))
        first = SELECTION | {"pilots": [c | {"revision": 1} if c["id"] == "02" else c for c in SELECTION["pilots"]]}
        self.assertIn("r1 is selected but the review is at r2", self.blocked(lambda p: None, first))

    def test_a_species_that_isnt_in_the_catalogue_is_reported_not_matched_by_name(self):
        unknown = "11111111-1111-4111-8111-111111111111"
        selection = SELECTION | {"pilots": [c | {"speciesID": unknown} if c["id"] == "02" else c for c in SELECTION["pilots"]]}
        self.assertIn("isn't in the catalogue", self.blocked(self.edit(speciesId=unknown), selection))

    def test_a_candidate_the_owner_turned_down_is_left_out(self):
        self.assertIn("the owner's decision is REVISE", self.blocked(self.edit(humanDecision="REVISE")))

    def test_only_what_is_selected_is_imported(self):
        files, _, problems = P.build(SELECTION | {"pilots": SELECTION["pilots"][:3]})
        self.assertEqual((len(files), problems), (7, []))
        with self.assertRaises(SystemExit): P.build(SELECTION | {"pilots": SELECTION["pilots"][:1] * 2})


class BuildTests(unittest.TestCase):
    def test_nothing_from_the_pilot_is_in_the_folder_every_build_bundles(self):
        self.assertEqual([f for f in check_build.pilot_files_in(P.ROOT / "DiveID") if not f.endswith(".swift")], [])

    def test_a_built_app_is_checked_both_ways(self):
        with tempfile.TemporaryDirectory() as directory:
            app = Path(directory) / "DiveID.app"
            app.mkdir()
            self.assertIsNone(check_build.check(app, "absent"))
            self.assertIn("41 of 41", check_build.check(app, "present"))
            shutil.copytree(P.OUT, app / "PilotIllustrations")
            self.assertIsNone(check_build.check(app, "present"))
            self.assertIn("41 pilot files", check_build.check(app, "absent"))
            next((app / "PilotIllustrations/display").iterdir()).write_bytes(b"damaged")
            self.assertIn("1 of 41", check_build.check(app, "present"))
        with tempfile.TemporaryDirectory() as directory:
            app = Path(directory)
            shutil.copy(next((P.OUT / "display").iterdir()), app / "renamed.webp")
            self.assertEqual(check_build.pilot_files_in(app), ["renamed.webp"], "moved and renamed, still found")
        self.assertIn("no app", check_build.check(Path("/nowhere.app"), "absent"))


if __name__ == "__main__":
    unittest.main()
