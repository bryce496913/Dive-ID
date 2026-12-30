"""The species export, and the rule that no species has an image (CC-002A)."""
import contextlib
import copy
import csv
import hashlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
sys.path[:0] = [str(HERE), str(HERE.parent / "SpeciesPhotos"), str(HERE.parent / "AssetContract")]
import contract  # noqa: E402
import export_species as E  # noqa: E402
import legacy_images  # noqa: E402

OCELLARIS = "7ebe7f91-c40d-5a59-9ba7-ae78b9f3b207"
# Every record without its image field, as on aeb377d before the images went. Set anew only for an edit on record:
# last for the 165 drafts and the 12 corrections of CC-007I.1 (D-CC-78, D-CC-80).
RECORDS_WITHOUT_IMAGES = "5a14cfb8424d90631031620afe83a2a649220e3942d745257f80ac007ae4b764"
SPECIES = 4963


def load_all():
    records, manifest, regions = E.load_catalogue()
    return records, manifest, regions, json.loads(E.RISK.read_text())["records"], json.loads(E.LEGACY.read_text())


def original(m):
    """The catalogue record rebuilt from its export: possible only if nothing was lost or altered."""
    stages = {v: k for k, v in {k: v[2] for k, v in E.VARIANTS.items()}.items()}
    forms = m["lifeStages"] + ((m["sexualDimorphism"] or {}).get("forms") or [])
    size = m["size"]
    return {
        "id": m["speciesId"], "commonName": m["commonName"], "scientificName": m["scientificName"], "aliases": m["alternativeNames"],
        "categories": m["categories"], "colors": m["colours"], "markings": m["patterns"], "bodyShapes": m["bodyShape"],
        "habitats": m["habitat"]["types"], "regions": m["distribution"]["oceans"], "behaviors": m["behaviour"], "keywords": m["keywords"],
        "minimumSizeCentimeters": size["minimumCentimeters"], "maximumSizeCentimeters": size["maximumCentimeters"],
        "minimumDepthMeters": m["depth"]["minimumMeters"], "maximumDepthMeters": m["depth"]["maximumMeters"],
        "summary": m["description"], "distinguishingFeatures": m["distinguishingFeatures"], "typicalHabitat": m["habitat"]["typical"],
        "geographicRange": m["distribution"]["range"], "cautions": m["cautions"], "regionalOccurrence": m["distribution"]["occurrence"],
        "regionalOccurrenceNotes": m["distribution"]["occurrenceNotes"], "subregions": m["distribution"]["areas"],
        "appearanceVariants": [{"id": v["catalogueVariantId"], "lifeStage": stages[v["variantKey"]], "colors": v["colours"], "markings": v["patterns"],
                                "bodyShapes": v["bodyShape"], "minimumSizeCentimeters": v["minimumSizeCentimeters"],
                                "maximumSizeCentimeters": v["maximumSizeCentimeters"], "description": v["description"],
                                "distinguishingFeatures": v["distinguishingFeatures"]} for v in forms],
        "similarSpecies": [{"speciesID": s["speciesId"], "distinguishingText": s["distinguishingText"]} for s in m["similarSpecies"]],
        "dataSources": m["sourceReferences"], "review": m["review"], "taxonomy": m["taxonomy"],
        "measurements": {"typicalObservedMinimumCentimeters": size["typicalMinimumCentimeters"],
                         "typicalObservedMaximumCentimeters": size["typicalMaximumCentimeters"],
                         "maximumRecordedCentimeters": size["maximumRecordedCentimeters"], "type": size["measurementType"]} if size["measurementRecorded"] else None,
        "tailShape": m["tailShape"], "mouthAndHeadShape": m["mouthAndHeadShape"], "finAndSpineClues": m["finCharacteristics"],
    }


def comparable(record):
    record = {k: v for k, v in record.items() if k not in E.IMAGE_FIELDS}
    record["appearanceVariants"] = sorted(record["appearanceVariants"], key=lambda v: v["id"])
    return record


class ImageCleanupTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.records, _, cls.regions, _, cls.legacy = load_all()

    def test_no_species_has_an_image(self):
        self.assertEqual([r["id"] for r in self.records if any(r.get(f) is not None for f in E.IMAGE_FIELDS)], [])

    def test_the_app_carries_no_species_image_file(self):
        found = [p.relative_to(E.PACKS).as_posix() for p in E.PACKS.rglob("*") if p.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp", ".heic", ".svg"}]
        self.assertEqual([p for p in found if not p.startswith(("Global/PhotoRecognition/", "Global/Illustrations/"))], [])

    def test_removing_the_images_changed_nothing_else(self):
        """Expected to change with the next reviewed catalogue edit: update the digest then."""
        plain = [{k: v for k, v in r.items() if k != "bundledImage"} for r in self.records]
        self.assertEqual(len(plain), SPECIES)
        self.assertEqual(E.digest(plain), RECORDS_WITHOUT_IMAGES)

    def test_every_retired_photo_is_recoverable(self):
        self.assertEqual(self.legacy["count"], len(self.legacy["images"]))
        self.assertEqual(self.legacy["count"], 3926)
        self.assertEqual(legacy_images.problems(self.legacy), [])

    def test_the_legacy_manifest_keeps_credit_licence_and_approval(self):
        known = {r["id"] for r in self.records}
        for e in self.legacy["images"]:
            self.assertIn(e["speciesID"], known)
            for field in ("scientificName", "commonName", "imageID", "formerPath", "originalURL", "sourcePageURL", "photographer", "licence", "licenceURL", "attribution", "sha256"):
                self.assertTrue(e[field], (e["speciesID"], field))
            self.assertTrue(e["review"]["reviewedBy"] and e["review"]["batchID"])

    def test_the_archive_is_outside_the_app(self):
        self.assertFalse(E.LEGACY.is_relative_to(REPO / "DiveID"))
        self.assertNotIn("archive", (REPO / "Package.swift").read_text())
        self.assertNotIn("legacy-species-images", (REPO / "DiveID.xcodeproj/project.pbxproj").read_text())

    def test_branding_is_untouched(self):
        assets = REPO / "DiveID/Resources/Assets.xcassets"
        for name in ("AppIcon.appiconset", "LaunchLogo.imageset"):
            self.assertTrue(any((assets / name).glob("*.png")), name)


class ExportTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.inputs = load_all()
        cls.records = cls.inputs[0]
        cls.master, cls.queue, cls.rows = E.build(*cls.inputs)
        cls.saved = json.loads((E.OUT / "species_master_export.json").read_text(encoding="utf-8"))
        cls.saved_queue = json.loads((E.OUT / "image_generation_queue.json").read_text(encoding="utf-8"))

    def test_the_committed_files_match_the_catalogue(self):
        files = E.render(self.master, self.queue, self.rows, self.inputs[4], self.saved["provenance"])
        self.assertEqual(E.differences(files, E.OUT), [], "run python3 Tools/SpeciesExport/export_species.py")

    def test_the_same_catalogue_gives_the_same_files(self):
        stamp = {"exportDate": "2026-01-01", "sourceRevision": "x", "sourceWorkingTree": "unmodified"}
        shuffled = list(reversed(self.records))
        again = E.build(shuffled, *self.inputs[1:])
        # Digests, because unittest would take minutes to print a difference between 20 MB strings.
        digests = lambda built: {name: hashlib.sha256(text.encode()).hexdigest() for name, text in E.render(*built, self.inputs[4], stamp).items()}
        self.assertEqual(digests((self.master, self.queue, self.rows)), digests(again))

    def test_every_species_is_exported_once_and_totals_agree(self):
        ids = sorted(r["id"] for r in self.records)
        self.assertEqual([m["speciesId"] for m in self.saved["species"]], ids)
        self.assertEqual(self.saved["uniqueSpecies"], SPECIES)
        self.assertEqual(self.saved["catalogueEntries"], sum(c["entries"] for c in self.saved["catalogues"]))
        self.assertEqual(sum(self.saved["speciesPerCategory"].values()), SPECIES)
        listed = sum(len(m["regions"]) for m in self.saved["species"])
        self.assertEqual(listed + SPECIES, self.saved["catalogueEntries"])

    def test_nothing_is_lost_or_altered(self):
        exported = {m["speciesId"]: m for m in self.saved["species"]}
        for r in self.records:
            self.assertEqual(comparable(original(exported[r["id"]])), comparable(r))

    def test_each_species_has_one_primary_request_and_none_is_started(self):
        requests = self.saved_queue["requests"]
        self.assertEqual([q["speciesId"] for q in requests], [m["speciesId"] for m in self.saved["species"]])
        self.assertEqual(len({q["requestId"] for q in requests}), SPECIES)
        for q in requests:
            self.assertEqual((q["variant"], q["generationStatus"], q["reviewStatus"], q["approvalStatus"], q["assetRevision"], q["productionAsset"], q["thumbnailAsset"], q["anatomicalTemplate"]),
                             ("primary", "requested", "not_reviewed", "not_approved", 0, None, None, None))
            self.assertIn(q["generationReadiness"], E.READINESS)

    def test_variant_keys_follow_the_asset_contract(self):
        for q in self.saved_queue["requests"]:
            for v in q["availableVariants"]:
                attributes = {"lifeStage": v["lifeStage"], "sex": v["sex"], "phase": None, "breeding": False, "morph": None, "regionalForm": None}
                self.assertEqual(contract.variant_key(attributes), v["variantKey"])

    def test_the_csv_has_the_same_species_and_whole_descriptions(self):
        with open(E.OUT / "species_master_export.csv", encoding="utf-8", newline="") as file:
            rows = list(csv.DictReader(file))
        self.assertEqual([(r["speciesId"], r["description"]) for r in rows], [(m["speciesId"], m["description"]) for m in self.saved["species"]])
        self.assertEqual({r["imageStatus"] for r in rows}, {"unassigned"})

    def test_csv_text_survives_commas_quotes_lines_and_accents(self):
        value = 'Señorita, "big"\nsecond line — ½'
        row = next(csv.DictReader(io.StringIO(E.csv_text(["a", "b"], [{"a": value, "b": ""}]))))
        self.assertEqual(row, {"a": value, "b": ""})

    def test_the_clownfish_is_there(self):
        record = next(m for m in self.saved["species"] if m["speciesId"] == OCELLARIS)
        self.assertEqual((record["scientificName"], record["commonName"], record["generationReadiness"]), ("Amphiprion ocellaris", "Clown anemonefish", E.READY))


class QualityTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.records = [copy.deepcopy(r) for r in load_all()[0] if r["id"] == OCELLARIS]

    def sample(self, **changes):
        return dict(copy.deepcopy(self.records[0]), **changes)

    def result(self, *records, risk=None):
        issues = E.quality_issues(list(records), risk or {})
        return {i[0] for i in issues[records[0]["id"]]}, E.readiness(records[0], issues[records[0]["id"]])

    def test_a_complete_record_is_ready(self):
        self.assertEqual(self.result(self.sample())[1], E.READY)

    def test_what_is_missing_is_flagged(self):
        for changes, issue, ready in [
            ({"summary": ""}, "missing_description", E.DESCRIPTION), ({"summary": "Caf\ufffd"}, "unclear_text", E.DESCRIPTION),
            ({"colors": [], "markings": []}, "missing_colour_and_markings", E.DESCRIPTION), ({"colors": []}, "missing_colours", E.READY),
            ({"distinguishingFeatures": []}, "limited_description", E.READY), ({"commonName": "Amphiprion ocellaris"}, "missing_common_name", E.READY),
            ({"scientificName": "Amphiprion sp."}, "invalid_identity", E.IDENTITY), ({"maximumSizeCentimeters": None}, "missing_size", E.READY),
        ]:
            found, state = self.result(self.sample(**changes))
            self.assertIn(issue, found)
            self.assertEqual(state, ready, changes)
        self.assertEqual(self.result(self.sample(scientificName="", commonName=""))[1], E.BLOCKED)

    def test_a_shared_name_or_source_needs_an_identity_review(self):
        found, state = self.result(self.sample(), self.sample(id="other"))
        self.assertIn("potential_duplicate", found)
        self.assertEqual(state, E.IDENTITY)

    def test_an_import_warning_is_passed_on_but_does_not_change_readiness(self):
        found, state = self.result(self.sample(), risk={OCELLARIS: {"flags": ["trait_ambiguous:colors/fins"]}})
        self.assertIn("low_confidence_transcription", found)
        self.assertEqual(state, E.READY)

    def test_every_issue_has_an_action_and_an_assigned_image_is_refused(self):
        self.assertLessEqual(set(E.BASIS) | E.IDENTITY_ISSUES | E.DESCRIPTION_ISSUES, set(E.ACTIONS))
        with self.assertRaisesRegex(SystemExit, "retired"):
            E.master_record(self.sample(bundledImage={"fileName": "a.jpg"}), [], {}, [])


class RegenerationTests(unittest.TestCase):
    def test_codex_progress_survives_and_is_reported(self):
        """The tool reads Codex's records and leaves every byte of them alone."""
        with tempfile.TemporaryDirectory() as temporary:
            records = Path(temporary) / "Records"
            records.mkdir()
            for example in (HERE.parent / "AssetContract/examples/records").glob("*.json"):
                (records / example.name).write_bytes(example.read_bytes())
            before = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in records.iterdir()}
            states = E.illustration_states(records)
            self.assertEqual(before, {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in records.iterdir()})
            self.assertEqual(set(states), {Path(n).stem for n in before})
            approved = [i for i, s in states.items() if "approved" in s]
            self.assertTrue(approved, "the example has an approved revision")
            old = json.loads((E.OUT / "species_master_export.json").read_text())
            new = copy.deepcopy(old)
            changed = next(m for m in new["species"] if m["speciesId"] == approved[0])
            changed["description"] += " Edited."
            changed["appearanceSHA256"] = "0"
            renamed = next(m for m in new["species"] if m["speciesId"] == OCELLARIS)
            renamed["identitySHA256"] = "0"
            gone = next(m for m in new["species"] if m["speciesId"] not in states and m is not renamed)
            new["species"].remove(gone)
            new["species"].append(dict(gone, speciesId="new"))
            result = E.changes(old, new, states)
            self.assertEqual(result["newSpecies"], ["new"])
            self.assertEqual(result["removedSpecies"], [gone["speciesId"]])
            self.assertEqual(result["updatedDescriptions"], approved[:1])
            self.assertEqual(result["changedNamesOrTaxonomy"], [OCELLARIS])
            self.assertEqual(result["withApprovedIllustrations"], sorted(approved))
            self.assertEqual(result["illustrationsNeedingRenewedReview"], approved[:1])

    def test_running_again_writes_nothing(self):
        with tempfile.TemporaryDirectory() as temporary, contextlib.redirect_stdout(io.StringIO()) as printed:
            E.main(["--out", temporary, "--date", "2026-01-01"])
            before = {p.name: p.stat().st_mtime_ns for p in Path(temporary).iterdir()}
            self.assertEqual(len(before), 5)
            E.main(["--out", temporary, "--date", "2026-02-02"])
            self.assertEqual({p.name: p.stat().st_mtime_ns for p in Path(temporary).iterdir()}, before, "the first date is kept")
            self.assertEqual(E.main(["--out", temporary, "--check"]), 0)
        self.assertIn("already current", printed.getvalue())


if __name__ == "__main__":
    unittest.main()
