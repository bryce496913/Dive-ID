"""The asset contract: examples pass, every invalid fixture is rejected for its own reason,
and nothing marked as an example can pass a production check. No network, no extra packages."""
import contextlib
import copy
import hashlib
import io
import json
import re
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import contract  # noqa: E402

EXAMPLE = json.loads((HERE / "examples/manifest.example.json").read_text())
RECORDS = {p.name: json.loads(p.read_text()) for p in sorted((HERE / "examples/records").glob("*.json"))}
CATALOGUE = contract.Catalogue()


def changed(base, case):
    """base with the case's dotted paths set, and one deleted."""
    document = copy.deepcopy(base)

    def holder(path):
        *parents, last = path.split(".")
        node = document
        for part in parents: node = node[int(part) if isinstance(node, list) else part]
        return node, int(last) if isinstance(node, list) else last
    for path, value in case["set"].items():
        node, key = holder(path)
        node[key] = value
    if "delete" in case:
        node, key = holder(case["delete"])
        del node[key]
    return document


def webp(width, height, alpha=True, filler=b""):
    """A WebP header with these dimensions. Enough for header checks; it isn't a picture."""
    body = b"WEBPVP8X" + (10).to_bytes(4, "little") + bytes([0x10 if alpha else 0, 0, 0, 0]) + (width - 1).to_bytes(3, "little") + (height - 1).to_bytes(3, "little") + filler
    return b"RIFF" + len(body).to_bytes(4, "little") + body


class Batch:
    """The angelfish example as a production batch with real files on disk."""
    def __init__(self, folder):
        self.files = Path(folder)
        name = "5cc1021f-8f93-5324-91d2-97e94ced46ae.json"
        self.record = copy.deepcopy(RECORDS[name]); self.record["purpose"] = "production"
        self.manifest = copy.deepcopy(EXAMPLE); self.manifest["purpose"] = "production"
        self.manifest["assets"] = [a for a in self.manifest["assets"] if a["speciesID"] == self.record["speciesID"]]
        for asset, entry in zip(self.record["assets"], self.manifest["assets"]):
            revision = asset["revisions"][0]
            for kind in ("display", "thumbnail"):
                image = revision[kind]
                data = webp(image["width"], image["height"], filler=image["path"].encode())
                path = self.files / image["path"]
                path.parent.mkdir(exist_ok=True); path.write_bytes(data)
                image.update(bytes=len(data), sha256=hashlib.sha256(data).hexdigest())
                entry[kind] = dict(image)
            revision["approval"]["fingerprint"] = contract.approval_fingerprint(asset, revision)
            entry["productionEligible"] = True

    def check(self):
        return contract.validate_manifest(self.manifest, CATALOGUE, self.files, True, [self.record])[0]


class ExampleTests(unittest.TestCase):
    def test_the_examples_are_valid(self):
        self.assertEqual(contract.validate_manifest(EXAMPLE, CATALOGUE), ([], []))
        self.assertEqual(contract.validate_records(RECORDS, CATALOGUE), ([], []))
        self.assertEqual(contract.shape_errors(json.loads((HERE / "examples/integration.example.json").read_text()), "integration-record.schema.json"), [])

    def test_the_examples_cover_a_species_without_an_illustration(self):
        self.assertIn("3d6c7362-8272-5bbe-86c5-ba8f1cbaf475.json", RECORDS)
        self.assertNotIn("3d6c7362-8272-5bbe-86c5-ba8f1cbaf475", {a["speciesID"] for a in EXAMPLE["assets"]})

    def test_schemas_agree_with_the_jsonschema_package(self):
        """contract.py reads the schemas itself; this compares it with the reference reader where installed."""
        try:
            import jsonschema
            import referencing
        except ImportError:
            self.skipTest("jsonschema isn't installed (optional)")
        store = referencing.Registry().with_resources([(p.name, referencing.Resource.from_contents(json.loads(p.read_text()))) for p in contract.SCHEMAS.glob("*.json")])
        for schema_name, fixture in (("illustration-manifest.schema.json", "invalid_manifests.json"), ("illustration-record.schema.json", "invalid_records.json")):
            reference = jsonschema.Draft202012Validator(contract.load_schema(schema_name), registry=store)
            fixtures = json.loads((HERE / "fixtures" / fixture).read_text())
            base = json.loads((HERE / fixtures["base"]).read_text())
            for document in [base] + [changed(base, c) for c in fixtures["cases"]]:
                self.assertEqual(reference.is_valid(document), not contract.shape_errors(document, schema_name))


class RejectionTests(unittest.TestCase):
    def reject_all(self, fixture, validate):
        fixtures = json.loads((HERE / "fixtures" / fixture).read_text())
        base = json.loads((HERE / fixtures["base"]).read_text())
        for case in fixtures["cases"]:
            with self.subTest(case["name"]):
                errors = validate(changed(base, case))
                self.assertTrue(any(case["expect"] in e for e in errors), errors)

    def test_invalid_manifests(self):
        self.reject_all("invalid_manifests.json", lambda d: contract.validate_manifest(d, CATALOGUE)[0])

    def test_invalid_records(self):
        self.reject_all("invalid_records.json", lambda d: contract.validate_record(d, CATALOGUE)[0])

    def test_a_duplicate_asset(self):
        document = copy.deepcopy(EXAMPLE); document["assets"].append(document["assets"][2])
        self.assertTrue(any("duplicate asset" in e for e in contract.validate_manifest(document, CATALOGUE)[0]))

    def test_a_renamed_species_is_a_warning(self):
        document = changed(EXAMPLE, {"set": {"assets.0.scientificName": "Teuthis coeruleus"}})
        errors, warnings = contract.validate_manifest(document, CATALOGUE)
        self.assertEqual((errors, len(warnings)), ([], 1))

    def test_an_unknown_schema_keyword_is_an_error(self):
        with self.assertRaises(ValueError): contract.schema_errors(1, {"multipleOf": 2}, {})


class ProductionTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(); self.addCleanup(folder.cleanup)
        self.batch = Batch(folder.name)
        self.first = self.batch.manifest["assets"][0]

    def assertRejected(self, text):
        errors = self.batch.check()
        self.assertTrue(any(text in e for e in errors), errors)

    def test_an_approved_batch_passes(self):
        self.assertEqual(self.batch.check(), [])

    def test_an_example_never_passes(self):
        errors = contract.validate_manifest(EXAMPLE, CATALOGUE, self.batch.files, True, list(RECORDS.values()))[0]
        self.assertTrue(any("must never ship" in e for e in errors))
        self.assertTrue(any("no approved production record" in e for e in errors))
        self.batch.record["purpose"] = "example"; self.assertRejected("no approved production record")

    def test_files_and_records_are_required(self):
        errors = contract.validate_manifest(self.batch.manifest, CATALOGUE, None, True, None)[0]
        self.assertEqual(len(errors), 2)

    def test_an_unapproved_revision(self):
        self.batch.record["assets"][0]["revisions"][0]["history"].pop(); self.assertRejected("no approved production record")

    def test_a_replacement_waits_while_the_approved_revision_ships(self):
        self.assertEqual(self.batch.record["assets"][0]["revisions"][1]["history"][-1]["state"], "pending_approval")
        self.assertEqual(self.batch.check(), [])

    def test_text_that_was_not_approved(self):
        self.first["alternativeText"] += " Changed."; self.assertRejected("differs from what was approved")

    def test_a_missing_file(self):
        (self.batch.files / self.first["thumbnail"]["path"]).unlink(); self.assertRejected("file not found")

    def test_an_unlisted_file(self):
        (self.batch.files / "display/stray.webp").write_bytes(b"x"); self.assertRejected("unlisted file: display/stray.webp")

    def test_damaged_and_mismatched_files(self):
        path = self.batch.files / self.first["display"]["path"]
        good = path.read_bytes()
        for data, text in ((good[:-1], "not a complete WebP"), (b"\x89PNG\r\n\x1a\n" + good, "not a complete WebP"), (b"", "not a complete WebP"),
                           (webp(1000, 768), "file is 1000x768"), (webp(1024, 768, alpha=False), "no transparency"), (good[:-1] + b"!", "SHA-256 doesn't match")):
            path.write_bytes(data)
            with self.subTest(text): self.assertRejected(text)

    def test_record_files_are_checked_for_the_chosen_state(self):
        check = lambda state: contract.validate_record(self.batch.record, CATALOGUE, self.batch.files, state)[0]
        self.assertEqual(check("approved"), [])
        self.assertTrue(any("file not found" in e for e in check("pending_approval")))


class LocationTests(unittest.TestCase):
    def test_no_example_or_fixture_is_in_the_app(self):
        found = [p for p in (contract.REPO / "DiveID").rglob("*.json") if re.search(r'"purpose"\s*:\s*"example"', p.read_text())]
        self.assertEqual(found, [])

    def test_the_app_test_shapes_are_valid_but_can_never_ship(self):
        folder = contract.REPO / "DiveIDTests/Fixtures/Illustrations"
        manifest = json.loads((folder / "IllustrationManifest.json").read_text())
        self.assertEqual(contract.validate_manifest(manifest, CATALOGUE, folder), ([], []))
        self.assertTrue(contract.validate_manifest(manifest, CATALOGUE, folder, production=True)[0])
        shipped = {p.name for p in (contract.REPO / "DiveID").rglob("*.webp")}
        self.assertFalse(shipped & {p.name for p in folder.rglob("*.webp")})

    def test_no_illustration_is_used_as_a_photo(self):
        for record in json.loads((contract.PACKS / "Global/Creatures.json").read_text()):
            if record["bundledImage"]: self.assertNotIn("-illus-", record["bundledImage"]["fileName"])

    def test_the_command_line_reports_failure(self):
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(contract.main(["manifest", str(HERE / "examples/manifest.example.json")]), 0)
            self.assertEqual(contract.main(["records", str(HERE / "examples/records")]), 0)
            self.assertEqual(contract.main(["manifest", str(HERE / "examples/manifest.example.json"), "--production"]), 1)


if __name__ == "__main__":
    unittest.main()
