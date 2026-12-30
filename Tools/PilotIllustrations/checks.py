"""The checks every illustration passes before the app may show it, whichever batch it came from."""
import csv
import functools
import hashlib
import io
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "AssetContract"))
import contract  # noqa: E402

ROOT = contract.REPO
MANIFEST = "IllustrationManifest.json"
VARIANTS = {"adult": {}, "adult_male": {"sex": "male"}}
VIEWS = {"lateral": "from the side", "dorsal": "from above", "oblique": "at an angle"}
# Codex's anatomical groups to the contract's presentation groups; the rest are landscape.
PRESENTATION = {"moray": "elongated", "horse": "upright", "ray": "dorsal", "crab": "dorsal", "octopus": "complex", "shrimp": "complex"}
# The owner can withdraw a candidate in Codex's review file.
WITHDRAWN = {"REVISE", "REGENERATE", "REJECT"}


@functools.lru_cache(maxsize=1)
def catalogue():
    return contract.Catalogue()


@functools.lru_cache(maxsize=1)
def species_records():
    return {r["id"].lower(): r for r in json.loads((contract.PACKS / "Global/Creatures.json").read_text())}


class Blocked(Exception):
    """Why one candidate can't be shown."""


def need(condition, reason):
    if not condition: raise Blocked(reason)


def derivative(source, kind, path, digests):
    """(manifest entry, bytes) for one of Codex's files, exactly as it was reviewed."""
    need(source.is_file(), f"the {kind} file is missing")
    data = source.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    need(set(digests) == {digest}, f"the {kind} file isn't the one that was reviewed")
    try: width, height, alpha = contract.webp_info(data)
    except Exception as error: raise Blocked(f"the {kind} file isn't a readable WebP: {error}") from error
    return {"path": path, "width": width, "height": height, "format": "webp", "bytes": len(data), "hasAlpha": alpha, "sha256": digest}, data


def manifest_entry(species, record, revision, presentation, images, accepted=""):
    """A contract entry that claims no approval, or `Blocked` with the contract's reason.

    `accepted` is a rule the owner let this one picture break. Any other fault still blocks it."""
    variant = variant_of(record["variant"])
    entry = {
        "assetID": contract.asset_id(record["speciesId"], variant, record["view"]), "speciesID": record["speciesId"], "scientificName": species["scientificName"],
        "assetType": "illustration", "variant": variant, "primary": True, "view": record["view"],
        "presentationGroup": presentation, "styleVersion": record["style"], "revision": revision,
        "alternativeText": f"Illustration of {species['commonName']}, {record['variant'].replace('_', ' ')}, seen {VIEWS[record['view']]}.",
        **images, "productionEligible": False}
    errors, _ = contract.validate_manifest(manifest([entry], record["style"], example=True), catalogue())
    errors = [error for error in errors if not (accepted and accepted in error)]
    need(not errors, "; ".join(errors))
    return entry


def variant_of(name):
    need(name in VARIANTS, f"unknown variant {name}")
    return {"lifeStage": "adult", "sex": None, "phase": None, "breeding": False, "morph": None, "regionalForm": None, "description": None,
            "catalogueVariantID": None, "regions": []} | VARIANTS[name]


def catalogued(record, records):
    """The species the record names by ID, whose names must agree. Names are never used to find it."""
    species = records.get(record["speciesId"])
    need(species is not None, "the species ID isn't in the catalogue")
    need(species["scientificName"] == record["scientificName"], f"the catalogue calls this species {species['scientificName']}")
    need(species["commonName"] == record["commonName"], f"the catalogue's common name is {species['commonName']}")
    return species


def manifest(entries, style, example=False, pack="cx-005-pilot"):
    """Contract 1.0's shape, under a purpose its schema doesn't accept, so it can't be mistaken for a production one."""
    return {"schemaVersion": 1, "purpose": "example" if example else "pilot", "assetPackID": pack, "assetPackVersion": 1,
            "catalogue": {"packID": "global", "minimumPackVersion": catalogue().pack_version, "maximumPackVersion": None},
            "styleVersion": style, "assets": sorted(entries, key=lambda entry: entry["assetID"])}


def table(rows, columns):
    text = io.StringIO()
    writer = csv.DictWriter(text, columns, lineterminator="\n")
    writer.writeheader(); writer.writerows(rows)
    return text.getvalue()
