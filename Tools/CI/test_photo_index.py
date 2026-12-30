"""Fails CI when the bundled photo reference index is stale.

The index (DiveID/Resources/IdentificationPacks/<pack>/PhotoIndex.bin) is built on a Mac by
Tools/PhotoIndex from the approved reference photos, which are archived with their species in
archive/legacy-species-images/. When a reference photo changes, rebuild it on a Mac:

    swift run -c release photo-index

When only the species file changed, restamp it anywhere:

    python3 Tools/PhotoIndex/restamp.py

This check recomputes every digest from the repository's files and compares them with the
sidecar (Data/PhotoIndex/<pack>.json) and the index header. It does not recompute feature
prints (that needs Apple Vision), so it runs on Linux.
"""
import hashlib
import json
import struct
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACKS = ROOT / "DiveID/Resources/IdentificationPacks"
SIDECARS = ROOT / "Data/PhotoIndex"
REFERENCES = ROOT / "archive/legacy-species-images/legacy_image_manifest.json"
REBUILD = "Photo index is stale: run `python3 Tools/PhotoIndex/restamp.py`, or on a Mac `swift run -c release photo-index` when a reference photo changed, and commit the result."
sys.path.insert(0, str(ROOT / "Tools/PhotoIndex"))
import restamp  # noqa: E402


def read_header(data):
    """(format, revision, dimension, count, catalogue version, vectors' offset) from PhotoIndex.bin."""
    if data[:4] != b"DIPX":
        raise ValueError("not a photo index")
    form, revision, dimension, count = struct.unpack_from("<IIII", data, 4)
    (length,) = struct.unpack_from("<H", data, 20)
    return form, revision, dimension, count, data[22:22 + length].decode(), 22 + length


def problems(pack_directory, sidecar_path, pack_id, references, root=ROOT):
    """Every way the index disagrees with the repository; empty when it is current."""
    pack_directory, sidecar_path = Path(pack_directory), Path(sidecar_path)
    index_path = pack_directory / "PhotoIndex.bin"
    if not index_path.is_file() or not sidecar_path.is_file():
        return [f"{index_path.name} or {sidecar_path.name} is missing"]
    sidecar = json.loads(sidecar_path.read_text())
    manifest = json.loads((pack_directory / "PackManifest.json").read_text())
    species_path = pack_directory / (manifest["speciesResourceName"] + ".json")
    species_data = species_path.read_bytes()
    found = []
    expected_version = f"{pack_id}-{restamp.fnv1a64_hex(species_data)}"
    if sidecar["catalogueContentVersion"] != expected_version:
        found.append(f"catalogue content version {sidecar['catalogueContentVersion']} != {expected_version} ({species_path.name} changed)")
    if sidecar["speciesFileSHA256"] != hashlib.sha256(species_data).hexdigest():
        found.append(f"{species_path.name} changed since the index was built")
    index_data = index_path.read_bytes()
    if sidecar["indexSHA256"] != hashlib.sha256(index_data).hexdigest():
        found.append("PhotoIndex.bin doesn't match its sidecar")
    _, revision, dimension, count, version, _ = read_header(index_data)
    if (revision, dimension, count, version) != (sidecar["requestRevision"], sidecar["dimension"], sidecar["count"], sidecar["catalogueContentVersion"]):
        found.append("PhotoIndex.bin header doesn't match its sidecar")
    return found + restamp.reference_problems(sidecar, references, [r["id"] for r in json.loads(species_data)], root, restamp.quarantined())


class PhotoIndexIsCurrentTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.references = json.loads(REFERENCES.read_text())

    def test_global_photo_index_is_current(self):
        found = problems(PACKS / "Global", SIDECARS / "Global.json", "global", self.references)
        self.assertEqual(found, [], REBUILD + "\n" + "\n".join(found[:20]))

    def test_quarantined_photos_are_kept_and_named_exactly(self):
        """Held back, not lost: each is still archived with its credit and its species, byte for byte."""
        held = json.loads(restamp.QUARANTINE.read_text())["photos"]
        archived = {e["imageID"]: e for e in self.references["images"]}
        self.assertEqual(len({p["photoID"] for p in held}), len(held))
        for photo in held:
            entry = archived[photo["photoID"]]
            self.assertEqual((photo["speciesID"], photo["scientificName"], photo["fileName"], photo["sha256"], photo["attribution"]),
                             (entry["speciesID"], entry["scientificName"], Path(entry["archivedPath"]).name, entry["sha256"], entry["attribution"]))
            self.assertEqual(hashlib.sha256((ROOT / entry["archivedPath"]).read_bytes()).hexdigest(), photo["sha256"])
            self.assertTrue(photo["request"] and photo["concern"])

    def test_an_index_without_the_quarantined_photos_is_current_too(self):
        sidecar, held = json.loads((SIDECARS / "Global.json").read_text()), restamp.quarantined()
        species = [e["speciesID"] for e in self.references["images"]]
        rebuilt = {"entries": [e for e in sidecar["entries"] if e["fileName"] not in held]}
        self.assertEqual(restamp.reference_problems(rebuilt, self.references, species, held=held), [])
        self.assertEqual(len(restamp.reference_problems(rebuilt, self.references, species)), len(held), "only a listed photo may be missing")

    def test_the_app_keeps_only_the_photo_its_parity_check_reads(self):
        """BundledPhotoIndexProvider.checkParity compares the index's first photo."""
        first = json.loads((SIDECARS / "Global.json").read_text())["entries"][0]
        files = sorted((PACKS / "Global/PhotoRecognition").iterdir())
        self.assertEqual([f.name for f in files], [first["fileName"]])
        self.assertEqual(hashlib.sha256(files[0].read_bytes()).hexdigest(), first["sha256"])
        entry = next(e for e in self.references["images"] if e["formerRecord"]["fileName"] == first["fileName"])
        credit = (ROOT / "DiveID/Core/Models/CatalogueAttribution.swift").read_text()
        for value in (f"© {entry['photographer']}, {entry['licence']}", entry["sourcePageURL"]):
            self.assertIn(value, credit, "the bundled photo is credited in the app")

    def test_the_check_notices_a_changed_species_file_and_photo(self):
        import shutil
        import tempfile
        with tempfile.TemporaryDirectory() as temporary:
            pack = Path(temporary) / "Global"
            pack.mkdir()
            source = PACKS / "Global"
            shutil.copy(source / "PackManifest.json", pack)
            shutil.copy(source / "PhotoIndex.bin", pack)
            entry = self.references["images"][0]
            name = Path(entry["archivedPath"]).name
            photo = Path(temporary) / entry["archivedPath"]
            photo.parent.mkdir(parents=True)
            photo.write_bytes(b"changed")
            (pack / "Creatures.json").write_text(json.dumps([{"id": entry["speciesID"]}]))
            found = problems(pack, SIDECARS / "Global.json", "global", {"images": [entry]}, temporary)
            self.assertTrue(any("Creatures.json changed" in p for p in found), found)
            self.assertTrue(any(f"photo {name} changed" in p for p in found), found)
            self.assertTrue(any("indexed but not a reference photo" in p for p in found), found)

    def test_restamping_changes_only_the_name(self):
        data = (PACKS / "Global/PhotoIndex.bin").read_bytes()
        other = restamp.restamped(data, "global-0123")
        self.assertEqual(read_header(other)[4], "global-0123")
        self.assertEqual(read_header(other)[:4], read_header(data)[:4])
        self.assertEqual(other[read_header(other)[5]:], data[read_header(data)[5]:])


if __name__ == "__main__":
    unittest.main()
