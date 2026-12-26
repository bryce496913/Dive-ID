#!/usr/bin/env python3
"""Prepare the CX-005 pilot illustrations for Debug builds.

    python3 Tools/PilotIllustrations/import_pilot.py           # copy the files, write the manifest and inventory
    python3 Tools/PilotIllustrations/import_pilot.py --check   # change nothing; fail if anything is out of date

Reads the candidates named in selection.json from Codex's review pack, which it never
changes. Copies their display and thumbnail files, byte for byte, to
Data/SpeciesIllustrations/Integration/PilotIllustrations, which only the Debug build
packages. A candidate that fails any check is left out and reported, and the exit status is 1.

Nothing here approves anything. The manifest says `pilot`, every entry says it is not
production eligible, and the asset contract's production check refuses it.
"""
import argparse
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
INTEGRATION = ROOT / "Data/SpeciesIllustrations/Integration"
OUT, INVENTORY = INTEGRATION / "PilotIllustrations", INTEGRATION / "pilot-inventory.csv"
MANIFEST = "IllustrationManifest.json"
VARIANTS = {"adult": {}, "adult_male": {"sex": "male"}}
VIEWS = {"lateral": "from the side", "dorsal": "from above", "oblique": "at an angle"}
# Codex's anatomical groups to the contract's presentation groups; the rest are landscape.
PRESENTATION = {"moray": "elongated", "horse": "upright", "ray": "dorsal", "crab": "dorsal", "octopus": "complex", "shrimp": "complex"}
# The owner can withdraw a candidate in Codex's review file.
WITHDRAWN = {"REVISE", "REGENERATE", "REJECT"}
COLUMNS = ["pilot", "speciesID", "commonName", "scientificName", "group", "variant", "view", "revision", "display", "displayWidth", "displayHeight",
           "displayBytes", "displaySHA256", "thumbnail", "thumbnailWidth", "thumbnailHeight", "thumbnailBytes", "thumbnailSHA256",
           "scientificQA", "technicalQA", "visualQA", "severity", "humanDecision", "integration", "problem"]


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


def candidate(choice, pack, rows, records):
    """(inventory row, manifest entry, {relative path: bytes}) for one selected candidate."""
    record = json.loads((pack / choice["id"] / "review.json").read_text())
    row = rows.get(choice["id"])
    need(row is not None, "not in human-review.csv")
    need(record["speciesId"] == row["speciesId"] == choice["speciesID"], "the review records name another species")
    need(record["revision"] == int(row["revision"]) == choice["revision"],
         f"r{choice['revision']} is selected but the review is at r{record['revision']}: look at it, then update selection.json")
    need(row["humanDecision"].strip().upper() not in WITHDRAWN, f"the owner's decision is {row['humanDecision']}")
    species = records.get(choice["speciesID"])
    need(species is not None, "the species ID isn't in the catalogue")
    need(species["scientificName"] == record["scientificName"], f"the catalogue calls this species {species['scientificName']}")
    need(species["commonName"] == record["commonName"], f"the catalogue's common name is {species['commonName']}")
    need(record["variant"] in VARIANTS, f"unknown variant {record['variant']}")
    variant = {"lifeStage": "adult", "sex": None, "phase": None, "breeding": False, "morph": None, "regionalForm": None, "description": None,
               "catalogueVariantID": None, "regions": []} | VARIANTS[record["variant"]]
    paths, images, files = contract.file_paths(choice["speciesID"], variant, record["view"], choice["revision"]), {}, {}
    for kind in ("display", "thumbnail"):
        need(record[kind] == row[kind] == paths[kind], f"the {kind} file isn't named for this species, variant, view and revision")
        source = pack / record[kind]
        need(source.is_file(), f"the {kind} file is missing")
        data = source.read_bytes()
        digest = hashlib.sha256(data).hexdigest()
        need(digest == record[f"{kind}SHA256"] == row[f"{kind}SHA256"], f"the {kind} file isn't the one that was reviewed")
        try: width, height, alpha = contract.webp_info(data)
        except Exception as error: raise Blocked(f"the {kind} file isn't a readable WebP: {error}") from error
        images[kind] = {"path": paths[kind], "width": width, "height": height, "format": "webp", "bytes": len(data), "hasAlpha": alpha, "sha256": digest}
        files[paths[kind]] = data
    entry = {
        "assetID": contract.asset_id(choice["speciesID"], variant, record["view"]), "speciesID": choice["speciesID"], "scientificName": species["scientificName"],
        "assetType": "illustration", "variant": variant, "primary": True, "view": record["view"],
        "presentationGroup": PRESENTATION.get(record["group"], "landscape"), "styleVersion": record["style"], "revision": choice["revision"],
        "alternativeText": f"Illustration of {species['commonName']}, {record['variant'].replace('_', ' ')}, seen {VIEWS[record['view']]}.",
        **images, "productionEligible": False}
    errors, _ = contract.validate_manifest(manifest([entry], record["style"], example=True), catalogue())
    need(not errors, "; ".join(errors))
    entry["pilot"] = {"number": choice["id"], "source": f"{pack.name}/{choice['id']}/review.json"} | {
        key: record[key] for key in ("scientificQA", "technicalQA", "visualQA", "severity", "issue", "action", "technicalIssues")}
    return entry, files


def manifest(entries, style, example=False):
    """Contract 1.0's shape, under a purpose its schema doesn't accept, so it can't be mistaken for a production one."""
    return {"schemaVersion": 1, "purpose": "example" if example else "pilot", "assetPackID": "cx-005-pilot", "assetPackVersion": 1,
            "catalogue": {"packID": "global", "minimumPackVersion": catalogue().pack_version, "maximumPackVersion": None},
            "styleVersion": style, "assets": sorted(entries, key=lambda entry: entry["assetID"])}


def build(selection, root=ROOT):
    """({relative path: bytes} for the folder, inventory CSV text, [problem])."""
    pack = root / selection["collection"]
    with (pack / "human-review.csv").open(newline="") as handle: rows = {row["id"]: row for row in csv.DictReader(handle)}
    records = species_records()
    ids, species = [c["id"] for c in selection["pilots"]], [c["speciesID"] for c in selection["pilots"]]
    if len(set(ids)) != len(ids) or len(set(species)) != len(species): raise SystemExit("selection.json lists a pilot or a species twice")
    entries, files, inventory, problems = [], {}, [], []
    for choice in sorted(selection["pilots"], key=lambda c: c["id"]):
        row, problem = rows.get(choice["id"], {}), ""
        line = {"pilot": choice["id"], "speciesID": choice["speciesID"], "revision": choice["revision"]} | {
            k: row.get(k, "") for k in ("commonName", "scientificName", "group", "variant", "view", "display", "thumbnail", "scientificQA", "technicalQA", "visualQA", "severity", "humanDecision")}
        try:
            entry, new = candidate(choice, pack, rows, records)
            entries.append(entry); files |= new
            for kind in ("display", "thumbnail"):
                line |= {f"{kind}Width": entry[kind]["width"], f"{kind}Height": entry[kind]["height"], f"{kind}Bytes": entry[kind]["bytes"], f"{kind}SHA256": entry[kind]["sha256"]}
        except (Blocked, OSError, KeyError, ValueError) as error:
            problem = str(error) if isinstance(error, Blocked) else f"unreadable record: {error!r}"
            problems.append(f"{choice['id']}: {problem}")
        inventory.append(line | {"integration": "BLOCKED" if problem else "DEBUG_ONLY", "problem": problem})
    text = io.StringIO()
    writer = csv.DictWriter(text, COLUMNS, lineterminator="\n")
    writer.writeheader(); writer.writerows(inventory)
    style = entries[0]["styleVersion"] if entries else "none-1.0"
    files[MANIFEST] = (json.dumps(manifest(entries, style), indent=1, ensure_ascii=False) + "\n").encode()
    return files, text.getvalue(), problems


def differences(files, inventory, out=OUT, inventory_path=INVENTORY):
    present = {str(p.relative_to(out)): p.read_bytes() for p in out.rglob("*") if p.is_file() and p.name != ".DS_Store"} if out.exists() else {}
    found = [f"changed or missing: {name}" for name, data in sorted(files.items()) if present.get(name) != data]
    found += [f"not selected: {name}" for name in sorted(present.keys() - files.keys())]
    if not inventory_path.is_file() or inventory_path.read_text() != inventory: found.append(f"changed or missing: {inventory_path.name}")
    return found


def write(files, inventory, out=OUT, inventory_path=INVENTORY):
    """Writes only what differs, and removes pictures that are no longer selected."""
    for name, data in files.items():
        path = out / name
        if path.is_file() and path.read_bytes() == data: continue
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    for folder in ("display", "thumbnails"):
        for path in (out / folder).glob("*.webp"):
            if f"{folder}/{path.name}" not in files: path.unlink()
    inventory_path.write_text(inventory)


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="change nothing; fail if the folder is out of date")
    options = parser.parse_args(arguments)
    files, inventory, problems = build(json.loads((HERE / "selection.json").read_text()))
    if options.check: problems += differences(files, inventory)
    else: write(files, inventory)
    for problem in problems: print(problem)
    print(f"{(len(files) - 1) // 2} pilot illustrations {'checked' if options.check else 'ready for Debug builds'}, {len(problems)} problem(s).")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
