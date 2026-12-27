#!/usr/bin/env python3
"""Validate species illustration records and manifests against the asset contract.

The contract is Docs/assets/ASSET_CONTRACT.md. Shapes are in schemas/ (JSON Schema); the
rules a schema can't express are here. Standard library only, and it never writes a file.

  contract.py records  [DIR]  [--files DIR --state STATE]   Codex, before handing over a batch
  contract.py manifest FILE   [--files DIR] [--production --records DIR]
  contract.py integration FILE

`--production` is what an app build must pass: every entry approved, on these exact bytes.
Exit status 0 means no errors. Warnings don't fail.
"""
import argparse
from datetime import date
import hashlib
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
SCHEMAS = HERE / "schemas"
PACKS = REPO / "DiveID/Resources/IdentificationPacks"
DECISIONS = REPO / "Data/CatalogReview/IllustrationBatches"
RECORDS = REPO / "Data/SpeciesIllustrations/Records"

DISPLAY_EDGE, THUMBNAIL_EDGE, MINIMUM_SHORT_EDGE = 1024, 256, 256
# Width divided by height, inclusive. Dorsal and complex animals may have any shape.
GROUP_ASPECT = {"landscape": (1.1, 3.0), "upright": (0.25, 0.9), "square": (0.8, 1.25), "elongated": (2.5, 4.0)}
TRANSITIONS = {
    "requested": {"researching"}, "researching": {"generating"}, "generating": {"candidate"},
    "candidate": {"pending_approval", "revision_required"}, "pending_approval": {"approved", "revision_required"},
    "revision_required": {"researching", "generating"}, "approved": set(),
}
# Who may record each state; any other state is Codex's alone.
SET_BY = {"approved": {"owner"}, "revision_required": {"codex", "owner"},
          "requested": {"codex", "owner", "claude-code"}, "blocked": {"codex", "owner", "claude-code"}}
FIRST_STATES = {"requested", "researching", "generating"}
REVIEWABLE = {"pending_approval", "approved"}
AGENT_NAMES = {"claude", "claude code", "claude-code", "codex", "openai codex"}


# MARK: JSON Schema (the subset schemas/ uses; an unknown keyword is an error, never ignored)

ANNOTATIONS = {"$schema", "$defs", "title", "description"}
TYPES = {"object": dict, "array": list, "string": str, "boolean": bool, "null": type(None)}


def load_schema(name):
    return json.loads((SCHEMAS / name).read_text())


def _is_type(value, name):
    if name == "integer":
        return isinstance(value, int) and not isinstance(value, bool)
    return isinstance(value, TYPES[name])


def _same(a, b):
    return type(a) is type(b) and a == b  # so true is not 1


def schema_errors(value, schema, root, path="$"):
    """Every way value breaks schema. root is the document "#/..." references resolve in."""
    if "$ref" in schema:
        name, _, pointer = schema["$ref"].partition("#/")
        root = load_schema(name) if name else root
        target = root
        for part in pointer.split("/"):
            target = target[part]
        return schema_errors(value, target, root, path)
    errors = []
    for keyword, rule in schema.items():
        if keyword in ANNOTATIONS or keyword in ("properties", "additionalProperties"):
            continue
        if keyword == "type":
            names = rule if isinstance(rule, list) else [rule]
            if not any(_is_type(value, n) for n in names):
                return [f"{path}: expected {' or '.join(names)}, got {json.dumps(value)[:60]}"]
        elif keyword == "const":
            if not _same(value, rule): errors.append(f"{path}: expected {json.dumps(rule)}, got {json.dumps(value)[:60]}")
        elif keyword == "enum":
            if not any(_same(value, v) for v in rule): errors.append(f"{path}: {json.dumps(value)[:60]} is not one of {json.dumps(rule)}")
        elif keyword == "anyOf":
            branches = [schema_errors(value, s, root, path) for s in rule]
            if all(branches): errors += branches[0]
        elif keyword == "pattern":
            if isinstance(value, str) and not re.search(rule, value): errors.append(f"{path}: {value!r} doesn't match {rule}")
        elif keyword in ("minLength", "maxLength"):
            if isinstance(value, str) and (len(value) < rule if keyword == "minLength" else len(value) > rule):
                errors.append(f"{path}: length {len(value)} breaks {keyword} {rule}")
        elif keyword in ("minimum", "maximum"):
            if _is_type(value, "integer") and (value < rule if keyword == "minimum" else value > rule):
                errors.append(f"{path}: {value} breaks {keyword} {rule}")
        elif keyword == "minItems":
            if isinstance(value, list) and len(value) < rule: errors.append(f"{path}: needs at least {rule} item(s)")
        elif keyword == "uniqueItems":
            if isinstance(value, list) and len({json.dumps(v, sort_keys=True) for v in value}) != len(value): errors.append(f"{path}: items must be unique")
        elif keyword == "items":
            if isinstance(value, list):
                for i, item in enumerate(value): errors += schema_errors(item, rule, root, f"{path}[{i}]")
        elif keyword == "required":
            if isinstance(value, dict): errors += [f"{path}: missing required field {k!r}" for k in rule if k not in value]
        else:
            raise ValueError(f"schema keyword {keyword!r} is not supported by contract.py")
    if isinstance(value, dict) and "properties" in schema:
        for key, item in value.items():
            if key in schema["properties"]: errors += schema_errors(item, schema["properties"][key], root, f"{path}.{key}")
            elif schema.get("additionalProperties") is False: errors.append(f"{path}: unknown field {key!r}")
    return errors


def shape_errors(document, schema_name):
    version = document.get("schemaVersion") if isinstance(document, dict) else None
    if isinstance(document, dict) and "schemaVersion" in document and not _same(version, 1):
        return [f"$.schemaVersion: unsupported version {json.dumps(version)}; this tool reads 1"]
    schema = load_schema(schema_name)
    return schema_errors(document, schema, schema)


# MARK: Names and fingerprints

def variant_key(variant):
    """Deterministic key, for example adult, adult_male_terminal or juvenile_morph-yellow."""
    parts = [variant["lifeStage"], variant["sex"], variant["phase"], "breeding" if variant["breeding"] else None,
             variant["morph"] and f"morph-{variant['morph']}", variant["regionalForm"] and f"form-{variant['regionalForm']}"]
    return "_".join(p for p in parts if p)


def asset_id(species_id, variant, view):
    return f"illus:{species_id}:{variant_key(variant)}:{view}"


def file_paths(species_id, variant, view, revision):
    stem = f"{species_id}-illus-{variant_key(variant)}-{view}-r{revision}"
    return {"display": f"display/{stem}.webp", "thumbnail": f"thumbnails/{stem}-thumb.webp"}


def approval_fingerprint(asset, revision, *, runtime_only=False):
    """What the owner approved. Any change to these needs a new approval. Works on a record's
    asset and revision, and on a manifest entry passed as both."""
    covered = {"assetID": asset["assetID"], "variant": asset["variant"], "view": asset["view"], "revision": revision["revision"],
               "alternativeText": revision["alternativeText"], "displaySHA256": revision["display"]["sha256"],
               "thumbnailSHA256": revision["thumbnail"]["sha256"]}
    if not runtime_only and "nativeException" in revision:
        covered["nativeException"] = revision["nativeException"]
    return hashlib.sha256(json.dumps(covered, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


# MARK: Files

def webp_info(data):
    """(width, height, has alpha) from a WebP header, or None. The header only: whether the
    picture decodes and looks right is for Codex's checks and the app's tests."""
    if len(data) < 30 or data[:4] != b"RIFF" or data[8:12] != b"WEBP" or int.from_bytes(data[4:8], "little") + 8 != len(data):
        return None
    kind = data[12:16]
    if kind == b"VP8X":
        return int.from_bytes(data[24:27], "little") + 1, int.from_bytes(data[27:30], "little") + 1, bool(data[20] & 0x10)
    if kind == b"VP8L" and data[20] == 0x2F:
        bits = int.from_bytes(data[21:25], "little")
        return (bits & 0x3FFF) + 1, (bits >> 14 & 0x3FFF) + 1, bool(bits >> 28 & 1)
    if kind == b"VP8 " and data[23:26] == b"\x9d\x01\x2a":
        return int.from_bytes(data[26:28], "little") & 0x3FFF, int.from_bytes(data[28:30], "little") & 0x3FFF, False
    return None


def file_errors(image, root, where):
    path = Path(root) / image["path"]
    if not path.is_file(): return [f"{where}: file not found: {image['path']}"]
    data = path.read_bytes()
    info = webp_info(data)
    if info is None: return [f"{where}: {image['path']} is not a complete WebP file"]
    errors = []
    if info[:2] != (image["width"], image["height"]): errors.append(f"{where}: file is {info[0]}x{info[1]}, not {image['width']}x{image['height']}")
    if not info[2]: errors.append(f"{where}: file has no transparency")
    if len(data) != image["bytes"]: errors.append(f"{where}: file is {len(data)} bytes, not {image['bytes']}")
    if hashlib.sha256(data).hexdigest() != image["sha256"]: errors.append(f"{where}: SHA-256 doesn't match the file")
    return errors


# MARK: Rules

class Catalogue:
    """Species, their variants and the region pack IDs, read from the app's packs."""
    def __init__(self, packs=PACKS):
        manifest = json.loads((Path(packs) / "Global/PackManifest.json").read_text())
        records = json.loads((Path(packs) / "Global/Creatures.json").read_text())
        self.pack_version = manifest["packVersion"]
        self.names = {r["id"]: r["scientificName"] for r in records}
        self.variants = {r["id"]: {v["id"]: v["lifeStage"] for v in r["appearanceVariants"]} for r in records}
        self.regions = {json.loads(p.read_text())["id"] for p in Path(packs).glob("*/PackManifest.json")} - {"global"}


def _matches_catalogue(variant, stage):
    """Whether the attributes agree with a catalogue life stage, which mixes age, sex and phase."""
    return {"juvenile": variant["lifeStage"] == "juvenile", "intermediate": variant["lifeStage"] == "subadult",
            "adult": variant["lifeStage"] == "adult", "male": variant["sex"] == "male", "female": variant["sex"] == "female",
            "initialPhase": variant["phase"] == "initial", "terminalPhase": variant["phase"] == "terminal"}.get(stage, False)


def variant_errors(species_id, variant, catalogue, where):
    errors = []
    if variant["phase"] and variant["lifeStage"] != "adult": errors.append(f"{where}: only an adult has an initial or terminal phase")
    if variant["breeding"] and variant["lifeStage"] != "adult": errors.append(f"{where}: only an adult has breeding coloration")
    if variant["phase"] == "terminal" and variant["sex"] == "female": errors.append(f"{where}: a terminal-phase animal is male")
    if (variant["breeding"] or variant["morph"] or variant["regionalForm"]) and not variant["description"]:
        errors.append(f"{where}: a breeding, morph or regional form needs a description")
    unknown = sorted(set(variant["regions"]) - catalogue.regions)
    if unknown: errors.append(f"{where}: unknown region {', '.join(unknown)}")
    linked = variant["catalogueVariantID"]
    if linked is not None and species_id in catalogue.names:
        stage = catalogue.variants[species_id].get(linked)
        if stage is None: errors.append(f"{where}: the species record has no variant {linked!r}")
        elif not _matches_catalogue(variant, stage): errors.append(f"{where}: attributes disagree with catalogue variant {linked!r} ({stage})")
    return errors


def identity_errors(species_id, scientific_name, catalogue, where):
    """(errors, warnings). A changed name is a warning: names change and IDs don't."""
    if species_id not in catalogue.names: return [f"{where}: species {species_id} is not in the catalogue"], []
    current = catalogue.names[species_id]
    return [], ([] if current == scientific_name else [f"{where}: scientific name {scientific_name!r} is now {current!r}"])


def image_errors(asset, revision, species_id, where):
    """Names, dimensions, shape and alternative text of one revision with images."""
    errors = []
    paths = file_paths(species_id, asset["variant"], asset["view"], revision["revision"])
    for kind, edge in (("display", DISPLAY_EDGE), ("thumbnail", THUMBNAIL_EDGE)):
        image = revision[kind]
        if image["path"] != paths[kind]: errors.append(f"{where}.{kind}: path should be {paths[kind]}")
        if max(image["width"], image["height"]) != edge: errors.append(f"{where}.{kind}: the longest edge must be {edge} px, not {max(image['width'], image['height'])}")
    width, height = revision["display"]["width"], revision["display"]["height"]
    if min(width, height) < MINIMUM_SHORT_EDGE: errors.append(f"{where}.display: the shortest edge must be at least {MINIMUM_SHORT_EDGE} px")
    thumbnail, scale = revision["thumbnail"], THUMBNAIL_EDGE / DISPLAY_EDGE
    if abs(thumbnail["width"] - width * scale) > 1 or abs(thumbnail["height"] - height * scale) > 1:
        errors.append(f"{where}.thumbnail: must have the display image's shape")
    low, high = GROUP_ASPECT.get(asset["presentationGroup"], (0, float("inf")))
    if not low <= width / height <= high:
        errors.append(f"{where}: {width}x{height} doesn't fit presentation group {asset['presentationGroup']!r} ({low} to {high} wide per high)")
    text = revision["alternativeText"]
    if not text.startswith("Illustration of "): errors.append(f"{where}: alternative text must start with 'Illustration of '")
    stage = asset["variant"]["lifeStage"]
    if stage != "adult" and stage not in text.lower(): errors.append(f"{where}: alternative text must say {stage!r}")
    return errors


def primary_errors(assets, species_id):
    """At most one lead image, always an adult seen everywhere; required once an adult can lead."""
    errors, primaries = [], [a for a in assets if a["primary"]]
    if len(primaries) > 1: errors.append(f"species {species_id}: more than one primary illustration")
    for a in primaries:
        if a["variant"]["lifeStage"] != "adult": errors.append(f"{a['assetID']}: the primary illustration must show an adult")
        if a["variant"]["regions"] or a["variant"]["regionalForm"]: errors.append(f"{a['assetID']}: the primary illustration can't be limited to a region")
        if a["view"] == "detail": errors.append(f"{a['assetID']}: a detail view can't be primary")
    can_lead = [a for a in assets if a["variant"]["lifeStage"] == "adult" and a["view"] != "detail"
                and not a["variant"]["regions"] and not a["variant"]["regionalForm"]]
    if can_lead and not primaries: errors.append(f"species {species_id}: has an adult illustration but no primary")
    return errors


def _duplicates(values):
    return sorted({v for v in values if values.count(v) > 1})


def validate_manifest(document, catalogue, files=None, production=False, records=None):
    """(errors, warnings) for a runtime manifest."""
    errors, warnings = shape_errors(document, "illustration-manifest.schema.json"), []
    if errors: return errors, warnings
    assets = document["assets"]
    errors += [f"duplicate asset {i}" for i in _duplicates([a["assetID"] for a in assets])]
    lowest, highest = document["catalogue"]["minimumPackVersion"], document["catalogue"]["maximumPackVersion"]
    if catalogue.pack_version < lowest or (highest is not None and catalogue.pack_version > highest):
        errors.append(f"$.catalogue: not compatible with Global pack version {catalogue.pack_version}")
    style = document["styleVersion"].rpartition(".")[0]
    by_species = {}
    for i, asset in enumerate(assets):
        where, species = f"$.assets[{i}]", asset["speciesID"]
        by_species.setdefault(species, []).append(asset)
        e, w = identity_errors(species, asset["scientificName"], catalogue, where)
        errors += e; warnings += w
        if asset["assetID"] != asset_id(species, asset["variant"], asset["view"]):
            errors.append(f"{where}: assetID should be {asset_id(species, asset['variant'], asset['view'])}")
        errors += variant_errors(species, asset["variant"], catalogue, where) + image_errors(asset, asset, species, where)
        if asset["styleVersion"].rpartition(".")[0] != style: errors.append(f"{where}: style {asset['styleVersion']} doesn't match the manifest's {document['styleVersion']}")
        if files is not None:
            for kind in ("display", "thumbnail"): errors += file_errors(asset[kind], files, f"{where}.{kind}")
    for species, group in by_species.items(): errors += primary_errors(group, species)
    if files is not None:
        listed = {a[k]["path"] for a in assets for k in ("display", "thumbnail")}
        for folder in ("display", "thumbnails"):
            for path in sorted((Path(files) / folder).glob("*")):
                if f"{folder}/{path.name}" not in listed: errors.append(f"unlisted file: {folder}/{path.name}")
    if production:
        errors += _production_errors(document, files, records, catalogue)
    return errors, warnings


def _production_errors(document, files, records, catalogue):
    errors = []
    if document["purpose"] != "production": errors.append(f"$.purpose: {document['purpose']!r} must never ship")
    if files is None: errors.append("a production check needs the image files (--files)")
    if records is None: return errors + ["a production check needs the production records (--records)"]
    approved = {}
    for record in records:
        problems, _ = validate_record(record, catalogue)
        if problems:
            errors.extend(problems)
            continue
        if record["purpose"] != "production": continue
        for asset in record["assets"]:
            for revision in asset["revisions"]:
                if revision["history"][-1]["state"] == "approved":
                    key = (asset["assetID"], revision["revision"])
                    if key in approved:
                        errors.append(f"duplicate approved revision {key}")
                    approved[key] = (asset, revision)
    for i, entry in enumerate(document["assets"]):
        where, source = f"$.assets[{i}]", approved.get((entry["assetID"], entry["revision"]))
        if not entry["productionEligible"]: errors.append(f"{where}: not production eligible")
        if source is None: errors.append(f"{where}: revision {entry['revision']} has no approved production record")
        elif approval_fingerprint(entry, entry) != approval_fingerprint(*source, runtime_only=True): errors.append(f"{where}: differs from what was approved")
        elif entry["primary"] != source[0]["primary"]: errors.append(f"{where}: primary differs from the production record")
    return errors


def history_errors(history, where):
    errors, resume = [], None
    if history[0]["state"] not in FIRST_STATES: errors.append(f"{where}: a revision can't start as {history[0]['state']!r}")
    for before, after in zip(history, history[1:]):
        a, b = before["state"], after["state"]
        if after["date"] < before["date"]: errors.append(f"{where}: dates go backwards at {b!r}")
        if b == "blocked":
            if a == "blocked": errors.append(f"{where}: already blocked")
            resume = a
        elif a == "blocked":
            if b != resume: errors.append(f"{where}: blocked work resumes at {resume!r}, not {b!r}")
        elif b not in TRANSITIONS[a]: errors.append(f"{where}: {a!r} can't become {b!r}")
    for entry in history:
        if entry["state"] in ("blocked", "revision_required") and not entry["reason"]: errors.append(f"{where}: {entry['state']!r} needs a reason")
        if entry["by"] not in SET_BY.get(entry["state"], {"codex"}):
            errors.append(f"{where}: {entry['state']!r} can't be set by {entry['by']!r}")
    return errors


def native_errors(asset, revision, where):
    """The exception waives only the preferred long edge, never other checks."""
    master = revision["master"]
    provenance = revision["provenance"]
    review = revision.get("nativeException")
    if not master or not provenance:
        return [f"{where}: native exception needs master and provenance"] if review else []

    errors = []
    source = provenance.get("nativeSource")
    expected = {k: master[k] for k in ("width", "height", "sha256")}
    expected["upscaled"] = False
    if source and source != expected:
        errors.append(f"{where}: master differs from native source")
    if any(re.search(r"\b(?:up[ -]?scal\w*|up[ -]?sampl\w*|super[ -]?resolution)\b", edit, re.I)
           for edit in provenance["edits"]):
        errors.append(f"{where}: upscaling cannot establish native resolution")

    small = max(master["width"], master["height"]) < 2048
    if not review:
        if small and revision["history"][-1]["state"] in REVIEWABLE:
            errors.append(f"{where}: need at least 2048 px or a reviewed native exception")
        return errors
    if not small:
        errors.append(f"{where}: unexpected native exception at preferred size")
    if source != review["native"] or review["native"] != expected:
        errors.append(f"{where}: exception must match the original native source and master")
    if review["assetID"] != asset["assetID"] or review["revision"] != revision["revision"]:
        errors.append(f"{where}: exception for a different asset or revision")
    for kind in ("display", "thumbnail"):
        if not revision[kind] or review[kind + "SHA256"] != revision[kind]["sha256"]:
            errors.append(f"{where}: stale {kind} review")

    # Compare the retained decision, not just a record claiming one exists.
    decision = DECISIONS / review["decisionFile"]
    try:
        if decision.is_symlink() or not decision.is_file():
            raise ValueError("missing decision")
        retained = json.loads(decision.read_text(encoding="utf-8"))
        # JSON equality must distinguish false from 0 and true from 1.
        if json.dumps(retained, sort_keys=True) != json.dumps(review, sort_keys=True):
            errors.append(f"{where}: native exception differs from retained decision")
    except (OSError, ValueError):
        errors.append(f"{where}: missing or invalid native decision file")

    device = review["deviceReview"]
    if re.search(r"\b(?:simulator|simulated|emulator|mock)\b", device["device"], re.I):
        errors.append(f"{where}: physical device evidence required")
    for value in (review["reviewedBy"], review["ownerReply"], review["detailReview"]["findings"],
                  device["device"], device["os"], device["findings"]):
        if value.strip().casefold() in {"", "pending", "unknown", "none", "n/a", "tbd", "todo"}:
            errors.append(f"{where}: missing human exception evidence")
    name = review["reviewedBy"].strip().casefold()
    if name in AGENT_NAMES or re.search(r"\b(?:ai|codex|claude|chatgpt|bot|automated)\b", name):
        errors.append(f"{where}: only a named human owner may grant a native exception")
    try:
        reviewed = date.fromisoformat(review["reviewedDate"])
        earliest = max([date.fromisoformat(provenance["generatedDate"])] +
                       [date.fromisoformat(h["date"]) for h in revision["history"] if h["state"] == "candidate"])
        latest = date.today()
        if revision["history"][-1]["state"] in REVIEWABLE:
            pending = [h["date"] for h in revision["history"] if h["state"] == "pending_approval"]
            if pending:
                latest = min(latest, date.fromisoformat(pending[-1]))
        if revision["approval"]:
            latest = min(latest, date.fromisoformat(revision["approval"]["approvedDate"]))
        if not earliest <= reviewed <= latest:
            errors.append(f"{where}: stale or future native exception")
    except ValueError:
        errors.append(f"{where}: invalid native review chronology")
    return errors


def _reviewable_errors(asset, revision, species_id, where):
    """What a revision needs before the owner may be asked, and to stay approved."""
    needed = ("styleVersion", "alternativeText", "display", "thumbnail", "master", "provenance", "checks")
    errors = [f"{where}: {k!r} is required before review" for k in needed if revision[k] is None]
    if not revision["evidence"]: errors.append(f"{where}: at least one sourced trait is required before review")
    if errors: return errors
    errors += image_errors(asset, revision, species_id, where)
    errors += [f"{where}: check {k!r} is {v!r}, not passed" for k, v in revision["checks"].items() if v != "passed"]
    if any(i["kind"] == "photograph" for i in revision["provenance"]["inputImages"]):
        errors.append(f"{where}: a photograph was given to the generator; not allowed unless the owner decides so (D-CC-09)")
    return errors


def validate_record(document, catalogue, files=None, state="approved", file_name=None):
    """(errors, warnings) for one production record. files checks revisions now in `state`."""
    errors = shape_errors(document, "illustration-record.schema.json")
    if errors: return errors, []
    species = document["speciesID"]
    errors, warnings = identity_errors(species, document["scientificName"], catalogue, "$")
    if file_name is not None and file_name != f"{species}.json": errors.append(f"file should be named {species}.json")
    errors += [f"duplicate asset {i}" for i in _duplicates([a["assetID"] for a in document["assets"]])]
    for asset in document["assets"]:
        where = asset["assetID"]
        if where != asset_id(species, asset["variant"], asset["view"]): errors.append(f"{where}: assetID should be {asset_id(species, asset['variant'], asset['view'])}")
        errors += variant_errors(species, asset["variant"], catalogue, where)
        numbers = [r["revision"] for r in asset["revisions"]]
        if numbers != list(range(1, len(numbers) + 1)): errors.append(f"{where}: revisions must be numbered 1, 2, 3 in order")
        for revision in asset["revisions"]:
            at, current = f"{where} r{revision['revision']}", revision["history"][-1]["state"]
            errors += history_errors(revision["history"], at)
            errors += native_errors(asset, revision, at)
            if revision is not asset["revisions"][-1] and current not in ("approved", "blocked"):
                errors.append(f"{at}: finish or block this revision before starting another")
            approval = revision["approval"]
            if current in REVIEWABLE:
                problems = _reviewable_errors(asset, revision, species, at)
                errors += problems
                if current == "approved" and approval is None: errors.append(f"{at}: approved without an approval")
                if approval is not None and not problems and approval["fingerprint"] != approval_fingerprint(asset, revision):
                    errors.append(f"{at}: changed since it was approved")
            if approval is not None:
                if "approved" not in [h["state"] for h in revision["history"]]: errors.append(f"{at}: has an approval but was never approved")
                if approval["approvedBy"].strip().lower() in AGENT_NAMES: errors.append(f"{at}: an agent can't approve an illustration")
            if files is not None and current == state:
                for kind in ("display", "thumbnail"):
                    if revision[kind] is not None: errors += file_errors(revision[kind], files, f"{at} {kind}")
    return errors + primary_errors(document["assets"], species), warnings


def read_json(path):
    try: return json.loads(Path(path).read_text())
    except (OSError, ValueError) as error: raise SystemExit(f"error: can't read {path}: {error}")


def read_records(directory):
    directory = Path(directory)
    if not directory.is_dir(): raise SystemExit(f"no records folder: {directory}")
    return {p.name: read_json(p) for p in sorted(directory.glob("*.json"))}


def validate_records(records, catalogue, files=None, state="approved"):
    errors, warnings = [], []
    for name, document in records.items():
        e, w = validate_record(document, catalogue, files, state, name)
        errors += [f"{name}: {m}" for m in e]; warnings += [f"{name}: {m}" for m in w]
    return errors, warnings


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    records = commands.add_parser("records", help="production records, and optionally their images")
    records.add_argument("directory", nargs="?", default=RECORDS)
    records.add_argument("--files", help="folder holding display/ and thumbnails/")
    records.add_argument("--state", choices=sorted(REVIEWABLE), default="approved", help="whose files to check (default: approved)")
    manifest = commands.add_parser("manifest", help="a runtime manifest")
    manifest.add_argument("file")
    manifest.add_argument("--files", help="folder holding display/ and thumbnails/")
    manifest.add_argument("--production", action="store_true", help="require approval of every entry; needs --files and --records")
    manifest.add_argument("--records", help="production records folder")
    commands.add_parser("integration", help="an integration record").add_argument("file")
    args = parser.parse_args(argv)
    if args.command == "integration":
        errors, warnings, count = shape_errors(read_json(args.file), "integration-record.schema.json"), [], 1
    elif args.command == "records":
        documents = read_records(args.directory)
        (errors, warnings), count = validate_records(documents, Catalogue(), args.files, args.state), len(documents)
    else:
        catalogue, sources, errors, count = Catalogue(), None, [], 1
        if args.records:
            sources = read_records(args.records)
            errors = validate_records(sources, catalogue)[0]
        if errors: warnings = []  # approvals can't be trusted from broken records
        else: errors, warnings = validate_manifest(read_json(args.file), catalogue, args.files, args.production, sources and list(sources.values()))
    for message in warnings: print(f"warning: {message}")
    for message in errors: print(f"error: {message}")
    print(f"{count} document(s) checked: {len(errors)} error(s), {len(warnings)} warning(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
