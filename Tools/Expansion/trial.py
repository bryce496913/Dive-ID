"""Import the staged species into a separate copy of the repository, compare, and take them out again.

Every step is the real tool, run in the copy: `activate`, then publish, regions, the photo
index's stamp, the search evidence, the species export and the illustration check. Nothing in
this repository changes. The result is Data/GlobalMarine/Expansion1/Trial.json.
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
PACKS = "DiveID/Resources/IdentificationPacks"
RESULT = REPO / "Data/GlobalMarine/Expansion1/Trial.json"
LINKED = ("Reports/IllustrationReview", "archive", "Data/SpeciesIllustrations")  # large, and only read
STEPS = (("publish", ["Tools/FishBaseIntake/publish_global.py"]), ("regions", ["Tools/FishBaseIntake/derive_regions.py"]), ("photo index", ["Tools/PhotoIndex/restamp.py"]),
         ("search evidence", ["Tools/Identification/enrich.py", "build"]), ("evidence rules", ["Tools/Identification/enrich.py", "validate"]), ("species export", ["Tools/SpeciesExport/export_species.py"]),
         ("illustration sync", ["Tools/PilotIllustrations/import_pilot.py", "--sync"]))
CHECKS = (("illustrations", ["Tools/PilotIllustrations/import_pilot.py", "--check"]),)
WATCHED = (PACKS, "exports/species", "Data/PhotoIndex", "Data/Identification/Enrichment", "Data/CatalogReview/GlobalBatches")


def copy_to(folder):
    listed = subprocess.run(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=REPO, capture_output=True, check=True).stdout.decode().split("\0")
    for name in sorted(set(filter(None, listed))):
        if any(name.startswith(root + "/") for root in LINKED) or not (REPO / name).is_file():
            continue
        (folder / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(REPO / name, folder / name)
    for root in LINKED:
        (folder / root).parent.mkdir(parents=True, exist_ok=True)
        (folder / root).symlink_to(REPO / root)


def hashes(folder):
    return {str(p.relative_to(folder)): hashlib.sha256(p.read_bytes()).hexdigest() for root in WATCHED for p in sorted((folder / root).rglob("*")) if p.is_file()}


def tool(folder, words):
    env = {**os.environ, "PYTHONDONTWRITEBYTECODE": "1", "GIT_DIR": str(REPO / ".git"), "GIT_OPTIONAL_LOCKS": "0"}
    done = subprocess.run([sys.executable, *words], cwd=folder, env=env, capture_output=True, text=True)
    if done.returncode:
        raise SystemExit(f"{' '.join(words)} failed in the copy:\n{(done.stdout + done.stderr)[-3000:]}")
    return done.stdout.strip().splitlines()


def everything(folder):
    return {name: tool(folder, words)[-12:] for name, words in STEPS + CHECKS}


def catalogue(folder):
    return {r["id"]: r for r in json.loads((folder / PACKS / "Global/Creatures.json").read_text())}


def looks(folder):
    return json.loads((folder / PACKS / "Global/Enrichment.json").read_text())["species"]


def unstamped(path):
    """An export without the date and commit it was written at."""
    return {k: v for k, v in json.loads(path.read_text()).items() if k != "provenance"}


def run(where=None):
    folder = Path(tempfile.mkdtemp(prefix="dive-id-trial-", dir=where)) / "Dive-ID"
    folder.mkdir()
    try:
        return compare(folder)
    finally:
        if where is None:
            shutil.rmtree(folder.parent)


def compare(folder):
    copy_to(folder)
    start, old, old_looks = hashes(folder), catalogue(folder), looks(folder)
    everything(folder)
    idle = {n for n, h in hashes(folder).items() if start.get(n) != h}
    tool(folder, ["Tools/Expansion/expansion.py", "activate", "--authorized-by", "trial import", "--decision", "A trial in a separate copy. Not an authorisation.", "--date", "2026-12-29"])
    said = everything(folder)
    new, new_looks = catalogue(folder), looks(folder)
    added = [r for i, r in new.items() if i not in old]
    members = {p.parent.name: json.loads(p.read_text())["speciesIDs"] for p in sorted((folder / PACKS).glob("*/Members.json"))}
    mine = {r["id"] for r in added}
    manifest = json.loads((folder / PACKS / "Global/PackManifest.json").read_text())
    result = {
        "note": "Written by Tools/Expansion/expansion.py trial. A trial import into a separate copy; nothing here is authorised or in the app.",
        "speciesBefore": len(old), "added": len(added), "speciesAfter": len(new), "addedByGroup": dict(sorted(Counter(r["categories"][0] for r in added).items())),
        "existingIDsKept": set(old) <= set(new), "existingRecordsUnchanged": all(new[i] == r for i, r in old.items()), "existingSearchEvidenceUnchanged": all(new_looks.get(i) == f for i, f in old_looks.items()),
        "addedWithSearchEvidence": sum(i in new_looks for i in mine), "addedAreAllDrafts": all(r["review"]["status"] == "draft" for r in added), "addedWithAnImage": sum(bool(r["bundledImage"]) for r in added),
        "releaseWouldShow": manifest["publicationEligibleRecordCount"], "packVersion": manifest["packVersion"], "addedPerRegion": {name: len(mine & set(ids)) for name, ids in members.items()},
        "speciesExport": said["species export"], "illustrationCheck": said["illustrations"][-2:], "changedWithoutActivation": sorted(idle)}
    tool(folder, ["Tools/Expansion/expansion.py", "deactivate"])
    everything(folder)
    back = hashes(folder)
    result["afterRollback"] = {"differentFiles": sorted(n for n in set(start) | set(back) if start.get(n) != back.get(n)), "sameCatalogue": catalogue(folder) == old, "sameSearchEvidence": looks(folder) == old_looks,
                               "exportDiffersOnlyInItsStamp": all(unstamped(folder / n) == unstamped(REPO / n) for n in ("exports/species/species_master_export.json", "exports/species/image_generation_queue.json"))}
    result["staged"] = hashlib.sha256((REPO / "Data/GlobalMarine/Expansion1/Records.json").read_bytes()).hexdigest()
    RESULT.write_text(json.dumps(result, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps(result, indent=1, ensure_ascii=False))
    ok = all(result[k] for k in ("existingIDsKept", "existingRecordsUnchanged", "existingSearchEvidenceUnchanged", "addedAreAllDrafts")) and not idle and result["afterRollback"]["sameCatalogue"] and result["afterRollback"]["sameSearchEvidence"] and result["afterRollback"]["exportDiffersOnlyInItsStamp"]
    return 0 if ok else 1
