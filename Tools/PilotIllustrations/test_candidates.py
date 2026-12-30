import csv
import hashlib
import importlib.util
import io
import json
import re
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import candidates as C  # noqa: E402
import checks  # noqa: E402
import import_pilot as P  # noqa: E402

GOBY = "10121d30-981b-5060-b3f1-1d7d1c451251"  # batch 003
FROGFISH = "17532f45-593e-5a9d-8147-f0e6e0072f0c"  # batch 075: taller than its slot
# The first question still waiting for the owner.
OPEN = re.search(r"^\| (D-CC-\d+) \|", (C.ROOT / "coordination/DECISIONS.md").read_text().split("## Waiting for the owner")[1], re.M)[1]
PINS = C.authorised()


class AuthorisedTests(unittest.TestCase):
    """What the repository holds now."""

    @classmethod
    def setUpClass(cls):
        cls.found, cls.unreadable = C.discover()
        cls.pilots = {c["speciesID"] for c in json.loads((HERE / "selection.json").read_text())["pilots"]}
        cls.files, cls.inventory, cls.problems = C.build(PINS, cls.pilots)
        cls.assets = json.loads(cls.files["Candidates/IllustrationManifest.json"])["assets"]

    def test_every_authorised_candidate_is_there_once_under_its_own_species(self):
        self.assertEqual((self.unreadable, self.problems), ([], []))
        self.assertEqual(len(self.assets), 715)
        species = [asset["speciesID"] for asset in self.assets]
        self.assertEqual(len(set(species)), 715)
        self.assertFalse(set(species) & self.pilots)
        self.assertEqual({(a["speciesID"], a["revision"], a["display"]["sha256"], a["thumbnail"]["sha256"]) for a in self.assets},
                         {(*key, pin["display"], pin["thumbnail"]) for key, (pin, _) in PINS.items()})
        records = checks.species_records()
        for asset in self.assets:
            self.assertEqual(records[asset["speciesID"]]["scientificName"], asset["scientificName"])
            self.assertIn(asset["speciesID"], asset["display"]["path"])
            self.assertEqual(hashlib.sha256(self.files["Candidates/" + asset["display"]["path"]]).hexdigest(), asset["display"]["sha256"])

    def test_only_the_batches_the_owner_named_are_allowed(self):
        self.assertEqual({(pin["batch"], decision) for pin, decision in PINS.values()}, {(f"{n:03}", "D-CC-69" if n < 3 else "D-CC-68" if n < 74 else "D-CC-79" if n < 83 else "D-CC-86") for n in range(1, 105)})
        self.assertEqual({a["pilot"]["batch"] for a in self.assets}, {f"{n:03}" for n in range(1, 105)})

    def test_a_broken_rule_is_accepted_only_where_it_is_named(self):
        accepted = {key: pin["accepts"] for key, (pin, _) in PINS.items() if pin.get("accepts")}
        self.assertEqual(len(accepted), 4)
        self.assertEqual(accepted[FROGFISH, 1], "doesn't fit presentation group 'square'")
        rows = {r["speciesID"]: r for r in csv.DictReader(io.StringIO(self.inventory))}
        for (species, revision), rule in accepted.items():
            self.assertIn(rule, C.fault(self.found[species, revision], checks.species_records()), "it does break that rule, and Codex's file is unchanged")
            self.assertEqual((rows[species]["integration"], rows[species]["problem"]), ("IN_APP", rule))
            pin, decision = PINS[species, revision]
            for wrong in ({k: v for k, v in pin.items() if k != "accepts"}, pin | {"accepts": "another rule"}):
                files, _, problems = C.build({(species, revision): (wrong, decision)}, self.pilots)
                self.assertEqual((len(files), len(problems)), (1, 1))
        # One that breaks nothing can't claim to: the note would outlive its reason.
        key, (pin, decision) = next((k, v) for k, v in PINS.items() if "accepts" not in v[0])
        self.assertIn("passes every check now", C.build({key: (pin | {"accepts": "x"}, decision)}, self.pilots)[2][0])

    def test_nothing_says_it_is_approved_and_every_hold_is_kept(self):
        for asset in self.assets:
            record = self.found[asset["speciesID"], asset["revision"]].data
            self.assertFalse(asset["productionEligible"])
            self.assertEqual((asset["pilot"]["scientificQA"], asset["pilot"]["technicalQA"]), ("PENDING", "HELD"))
            for hold in record["inspection"]["holds"]: self.assertIn(hold, asset["pilot"]["technicalIssues"])
            self.assertEqual(asset["pilot"]["issue"], record["scientificReview"])
        manifest = json.loads(self.files["Candidates/IllustrationManifest.json"])
        self.assertTrue(checks.contract.validate_manifest(manifest, checks.catalogue())[0], "the contract has no `pilot` purpose")

    def test_only_finished_pairs_and_the_manifest_are_packaged(self):
        self.assertEqual(len(self.files), 2 * 715 + 1)
        self.assertEqual({name.split("/")[1] for name in self.files}, {"display", "thumbnails", "IllustrationManifest.json"})
        self.assertEqual({asset["revision"] for asset in self.assets} - {1, 2, 3}, set())
        for asset in self.assets: self.assertFalse([n for n in self.files if asset["speciesID"] in n and f"-r{asset['revision']}" not in n])

    def test_the_same_input_gives_the_same_bytes(self):
        self.assertEqual(C.build(dict(reversed(PINS.items())), self.pilots), (self.files, self.inventory, self.problems))

    def test_the_owners_pilot_is_never_replaced(self):
        files, _, problems = C.build(dict(list(PINS.items())[:3]), {next(iter(PINS))[0]})
        self.assertEqual(len(json.loads(files["Candidates/IllustrationManifest.json"])["assets"]), 2)
        self.assertEqual(len(problems), 1)
        self.assertIn("the owner's pilot of this species stays", problems[0])


class OneCandidate(unittest.TestCase):
    """A copy of one batch with one candidate, changed in one way."""

    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.batch = self.root / C.REVIEWS / "CX-008/003"
        source = C.ROOT / C.REVIEWS / "CX-008/003"
        shutil.copytree(source / GOBY, self.batch / GOBY)
        shutil.copytree(source / "exports/contract" / GOBY, self.batch / "exports/contract" / GOBY)
        shutil.copy(source / "order.json", self.batch)
        (self.root / C.REGISTER).parent.mkdir(parents=True)
        shutil.copy(C.ROOT / C.REGISTER, self.root / C.REGISTER)
        self.record = self.batch / GOBY / "checkpoint.json"
        self.pin = {key: value for key, value in PINS.items() if key[0] == GOBY}
        C.register.cache_clear()
        self.addCleanup(C.register.cache_clear)

    def edit(self, change, path=None):
        path = path or self.record
        data = json.loads(path.read_text())
        change(data)
        path.write_text(json.dumps(data))

    def file(self, kind): return next((self.batch / "exports").rglob(f"{kind}/*.webp"))

    def problem(self, pins=None):
        files, inventory, problems = C.build(pins or self.pin, set(), self.root)
        self.assertEqual(json.loads(files["Candidates/IllustrationManifest.json"])["assets"], [])
        self.assertEqual(len(files), 1)
        self.assertEqual(len(problems), 1, problems)
        self.assertEqual(next(csv.DictReader(io.StringIO(inventory)))["integration"], "BLOCKED")
        return problems[0]

    def test_untouched_it_passes(self):
        files, _, problems = C.build(self.pin, set(), self.root)
        self.assertEqual((len(files), problems), (3, []))

    def test_damage_blocks_it_with_the_reason(self):
        def source(**values): return lambda: self.edit(lambda d: d["inspection"]["source"].update(values))
        def output(index, **values): return lambda: self.edit(lambda d: d["outputs"][index].update(values))
        def register():
            path = self.root / C.REGISTER
            path.write_text("speciesId,human\n" + GOBY + ",REJECT\n")
        cases = [
            ("the display file is missing", lambda: self.file("display").unlink()),
            ("the thumbnail file is missing", lambda: self.file("thumbnails").unlink()),
            ("display file isn't the one that was reviewed", lambda: self.file("display").write_bytes(b"damaged")),
            ("aren't the ones that were authorised", output(0, sha256="0" * 64)),
            ("size isn't the one recorded", output(0, size=[1024, 600])),
            ("isn't named for this species", output(0, path="Reports/another-illus-adult-lateral-r1.webp")),
            ("master it was made from is missing or different", lambda: (self.batch / GOBY / "native.png").write_bytes(b"other")),
            ("names another species or batch", source(speciesId="7ebe7f91-c40d-5a59-9ba7-ae78b9f3b207")),
            ("the catalogue calls this species", source(scientificName="Zanclus cornutus")),
            ("the catalogue's common name is", source(commonName="Moorish idol")),
            ("unknown variant", source(variant="juvenile")),
            ("asset ID doesn't follow", source(assetID="illus:other")),
            ("Codex's checks failed", lambda: self.edit(lambda d: d.update(errors=["colour"]))),
            ("can't be production eligible", lambda: self.edit(lambda d: d.update(productionEligible=True))),
            ("the owner's decision is REJECT", lambda: self.edit(lambda d: d.update(humanReview="REJECT"))),
            ("the owner's decision is REJECT", register),
            ("needs one display and one thumbnail", lambda: self.edit(lambda d: d["outputs"].append(d["outputs"][0] | {"key": "medium"}))),
            ("isn't there any more", lambda: self.record.unlink())]
        for expected, damage in cases:
            with self.subTest(expected):
                self.setUp()
                damage()
                self.assertIn(expected, self.problem())

    def test_a_species_outside_the_catalogue_is_refused_not_matched_by_name(self):
        unknown = "11111111-1111-4111-8111-111111111111"
        (self.batch / GOBY).rename(self.batch / unknown)
        self.record = self.batch / unknown / "checkpoint.json"
        self.edit(lambda d: (d.update(id=unknown), d["inspection"]["source"].update(speciesId=unknown)))
        self.edit(lambda order: order.__setitem__(order.index(GOBY), unknown), self.batch / "order.json")
        pin, decision = self.pin[GOBY, 1]
        self.assertIn("isn't in the catalogue", self.problem({(unknown, 1): (pin | {"speciesID": unknown}, decision)}))

    def test_a_decision_nobody_recorded_allows_nothing(self):
        pin, _ = self.pin[GOBY, 1]
        self.assertIn("isn't recorded", self.problem({(GOBY, 1): (pin, "D-CC-999")}))
        self.assertFalse(C.recorded(OPEN), "a question to the owner is not a decision")
        self.assertTrue(C.recorded("D-CC-68") and C.recorded("D-CC-69") and C.recorded("D-CX-05"))

    def second_revision(self):
        folder = self.batch / GOBY / "r2"
        folder.mkdir()
        shutil.copy(self.record, folder)
        self.edit(lambda d: d["inspection"]["source"].update(revision=2), folder / "checkpoint.json")

    def test_a_newer_revision_waits_and_the_allowed_one_stays(self):
        self.second_revision()
        files, _, problems = C.build(self.pin, set(), self.root)
        self.assertEqual(problems, [])
        self.assertEqual(json.loads(files["Candidates/IllustrationManifest.json"])["assets"][0]["revision"], 1)
        self.assertEqual([(c.key, why) for c, why in C.waiting(self.root)], [((GOBY, 2), "new revision")])
        self.assertIn("1 new revision in CX-008 batch 003", C.news(self.root)[0])

    def test_authorising_is_explicit_about_batches_revisions_and_the_decision(self):
        self.second_revision()
        path = self.root / "authorised.json"
        shutil.copy(C.AUTHORISED, path)
        before = path.read_text()
        for batches, decision in (("003", None), ("003", "D-CC-999"), ("003", OPEN), ("everything", "D-CC-68")):
            with self.assertRaises(SystemExit): C.authorise(batches, decision, root=self.root, path=path)
        self.assertEqual(C.authorise("003", "D-CC-68", root=self.root, path=path), ["authorised by D-CC-68: 0 candidates, 0 of them a new revision"])
        self.assertEqual(C.authorise("074-080", "D-CC-68", revisions=True, root=self.root, path=path)[0][:35], "authorised by D-CC-68: 0 candidates")
        self.assertEqual(path.read_text(), before)
        C.authorise("003", "D-CC-68", revisions=True, root=self.root, path=path)
        pins = [pin for group in json.loads(path.read_text())["authorisations"] for pin in group["candidates"] if pin["speciesID"] == GOBY]
        self.assertEqual([pin["revision"] for pin in pins], [2])

    def test_looking_changes_no_file(self):
        def state(): return {p: (p.stat().st_mtime_ns, p.stat().st_size) for p in [*P.OUT.rglob("*"), *P.INTEGRATION.glob("*.csv"), C.AUTHORISED]}
        before = state()
        for mode in ("--check", "--dry-run"): self.assertEqual(P.main([mode]), 0)
        self.assertEqual(state(), before)

    @unittest.skipUnless(importlib.util.find_spec("PIL"), "needs Pillow")
    def test_a_veil_left_around_the_animal_is_pointed_out(self):
        from PIL import Image, ImageDraw
        def picture(veil):
            image = Image.new("RGBA", (256, 128), (200, 200, 200, veil))
            ImageDraw.Draw(image).ellipse((60, 30, 190, 100), fill=(200, 120, 0, 255))
            data = io.BytesIO(); image.save(data, "WEBP", lossless=True, exact=True)
            return data.getvalue()
        found = C.hazy({"clean-thumb.webp": picture(0), "veiled-thumb.webp": picture(12), "veiled.webp": picture(12)})
        self.assertEqual([name for name, _ in found], ["veiled-thumb.webp"])


if __name__ == "__main__":
    unittest.main()
