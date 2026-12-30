#!/usr/bin/env python3
"""What changed in the species export since a commit, for Codex: only corrected species, one row each.

    python3 Tools/SpeciesExport/change_register.py --since 12485591^ --out Reports/Identification/CC-007I.1/CodexHandover.csv

It reads the corrections, both exports and the pictures' manifests, and changes none of them.
Only a correction whose own entry says the look is affected asks for a comparison: a new range
never puts a drawing in doubt.
"""
import argparse
import csv
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EXPORT = "exports/species/species_master_export.json"
LOOKS = ("description", "identificationFeatures", "distinguishingFeatures", "colours", "patterns", "bodyShape", "tailShape", "mouthAndHeadShape", "finCharacteristics", "distribution", "regions")
MANIFESTS = "Data/SpeciesIllustrations/Integration/PilotIllustrations"
HEADER = ["speciesId", "scientificName", "commonName", "requests", "changedFields", "previousExportText", "currentExportText", "previousAppearanceSHA256", "currentAppearanceSHA256", "previousContentSHA256", "currentContentSHA256",
          "illustration", "illustrationRevision", "visualComparisonRequired", "what"]


def species(text):
    return {s["speciesId"]: s for s in json.loads(text)["species"]}


def pictures(root=ROOT):
    """{species ID: (batch or pilot, revision)} of every picture a Debug build shows."""
    found = {}
    for name in ("Candidates/IllustrationManifest.json", "IllustrationManifest.json"):
        for asset in json.loads((root / MANIFESTS / name).read_text())["assets"]:
            batch = asset["pilot"].get("batch")
            found[asset["speciesID"]] = (f"CX-008 batch {batch}" if batch else "pilot", asset["revision"])
    return found


def rows(before, now, corrections, shown):
    changed = {}
    for item in corrections:
        changed.setdefault(item["speciesID"], []).append(item)
    for i, items in changed.items():
        old, new = before[i], now[i]
        fields = [f for f in LOOKS if old[f] != new[f]]
        where, revision = shown.get(i, ("none", ""))
        look = [c["illustrationImpact"] for c in items if not c["illustrationImpact"].startswith("None")]
        text = lambda record: json.dumps({f: record[f] for f in fields}, ensure_ascii=False)
        yield (i, new["scientificName"], new["commonName"], "; ".join(sorted({c["request"] for c in items})), "; ".join(fields), text(old), text(new), old["appearanceSHA256"], new["appearanceSHA256"], old["contentSHA256"], new["contentSHA256"],
               where, revision, "not applicable" if where == "none" else "yes" if look else "no",
               " ".join(look) or "Range only: refresh the stored text and checksum, keep the picture.")


def main(argv=None):
    options = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    options.add_argument("--since", required=True, help="the commit with the export the pictures were made from")
    options.add_argument("--out", required=True)
    options = options.parse_args(argv)
    old = subprocess.run(["git", "show", f"{options.since}:{EXPORT}"], cwd=ROOT, capture_output=True, check=True).stdout
    corrections = [c for group in json.loads((ROOT / "Data/GlobalMarine/Corrections.json").read_text())["sets"] for c in group["corrections"]]
    found = sorted(rows(species(old), species((ROOT / EXPORT).read_text()), corrections, pictures()), key=lambda r: ({"yes": 0, "no": 1}.get(r[13], 2), r[1]))
    with open(options.out, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow(HEADER)
        writer.writerows(found)
    print(f"{len(found)} corrected species, {sum(r[11] != 'none' for r in found)} with a picture, {sum(r[13] == 'yes' for r in found)} to compare")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
