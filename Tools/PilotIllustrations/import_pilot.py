#!/usr/bin/env python3
"""Prepare unapproved illustrations for the owner to review in Debug builds.

    python3 Tools/PilotIllustrations/import_pilot.py --sync     # after a Codex batch: update the folder, say what is new (the default)
    python3 Tools/PilotIllustrations/import_pilot.py --dry-run  # say what --sync would change, and change nothing
    python3 Tools/PilotIllustrations/import_pilot.py --check    # change nothing; fail if anything is out of date
    python3 Tools/PilotIllustrations/import_pilot.py --authorise 074-080 --decision D-CC-99   # once the owner has said so
    python3 Tools/PilotIllustrations/import_pilot.py --report Reports/Identification/CC-007G  # full inventory of what Codex has made

Two packs go into the one folder that only Debug builds package. The 20 CX-005 pilots are
named in selection.json; batches made since are found by candidates.py, and only those
listed in authorised.json, revision by revision, are taken.

For the pilots it reads the candidates named in selection.json from Codex's review packs, which it never
changes. A revision newer than the collection's own needs its revision record and the
owner's decision, both named in selection.json. Copies their display and thumbnail files, byte for byte, to
Data/SpeciesIllustrations/Integration/PilotIllustrations, which only the Debug build
packages. A candidate that fails any check is left out and reported, and the exit status is 1.

Nothing here approves anything. The manifest says `pilot`, every entry says it is not
production eligible, and the asset contract's production check refuses it.
"""
import argparse
import csv
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import candidates  # noqa: E402
import inventory  # noqa: E402
from checks import (  # noqa: E402
    MANIFEST, PRESENTATION, ROOT, WITHDRAWN, Blocked, catalogue, catalogued, contract, derivative, manifest, manifest_entry, need,
    species_records, table, variant_of)

INTEGRATION = ROOT / "Data/SpeciesIllustrations/Integration"
OUT, INVENTORY = INTEGRATION / "PilotIllustrations", INTEGRATION / "pilot-inventory.csv"
COLUMNS = ["pilot", "speciesID", "commonName", "scientificName", "group", "variant", "view", "revision", "display", "displayWidth", "displayHeight",
           "displayBytes", "displaySHA256", "thumbnail", "thumbnailWidth", "thumbnailHeight", "thumbnailBytes", "thumbnailSHA256",
           "scientificQA", "technicalQA", "visualQA", "severity", "humanDecision", "source", "decision", "integration", "problem"]


def revised(choice, record, root):
    """(record, folder) for a revision made after the collection, in the collection's own terms.

    It must follow directly from the revision that was reviewed, file by file, and the owner
    must have chosen it. Nothing it says about itself is upgraded: no field here is an approval."""
    path = root / choice["record"]
    need(path.is_file(), "the revision record is missing")
    new = json.loads(path.read_text())
    need(choice.get("decision") and f"## {choice['decision']}" in (ROOT / "coordination/DECISIONS.md").read_text().splitlines(),
         "a later revision needs an owner decision recorded in DECISIONS.md")
    need(new["pilot"] == choice["id"] and all(new[k] == record[k] for k in ("speciesId", "scientificName", "variant", "view")),
         "the revision record names another species, variant or view")
    need(new["previousRevision"] == record["revision"] and all(new["previous"][k] == record[f"{k}SHA256"] for k in ("native", "display", "thumbnail")),
         "the revision wasn't made from the reviewed one")
    need(new["productionEligible"] is False, "a pilot can't be production eligible")
    native, folder = new["native"], path.parent
    # Codex's own three technical checks, from the numbers in the record.
    issues = [text for text, failed in (("native size", max(native["size"]) < 2048), ("native margins", not native["safe"]), ("profile unconfirmed", not native["icc"])) if failed]
    result = record | {
        "revision": new["revision"], "style": new["styleVersion"], "scientificQA": new["result"], "visualQA": "NOT_RECORDED",
        "technicalQA": "FAIL" if issues else "PENDING", "technicalIssues": ", ".join(issues), "issue": new["review"],
        "action": f"Chosen by the owner to look at ({choice['decision']}). Not approved: every review of this revision is open.",
        "humanDecision": new["humanDecision"] or ""}
    for kind in ("display", "thumbnail"):
        # The record's paths start at the pack; the file is beside the record.
        need(new[kind]["path"].startswith(f"{choice['id']}/r{new['revision']}/"), f"the {kind} path isn't in this revision's folder")
        result[kind], result[f"{kind}SHA256"] = new[kind]["path"].split("/", 2)[2], new[kind]["sha256"]
    return result, folder


def candidate(choice, pack, rows, records, root):
    """(inventory row, manifest entry, {relative path: bytes}) for one selected candidate."""
    record = json.loads((pack / choice["id"] / "review.json").read_text())
    row = rows.get(choice["id"])
    need(row is not None, "not in human-review.csv")
    need(record["speciesId"] == row["speciesId"] == choice["speciesID"], "the review records name another species")
    if "record" in choice:
        need(record["revision"] == int(row["revision"]), "Codex's two review files name different revisions")
        need(all(record[f"{k}SHA256"] == row[f"{k}SHA256"] for k in ("display", "thumbnail")), "Codex's two review files name different pictures")
        record, folder = revised(choice, record, root)
        row = record
    else: folder = pack
    need(record["revision"] == int(row["revision"]) == choice["revision"],
         f"r{choice['revision']} is selected but the review is at r{record['revision']}: look at it, then update selection.json")
    need(row["humanDecision"].strip().upper() not in WITHDRAWN, f"the owner's decision is {row['humanDecision']}")
    species = catalogued(record, records)
    paths, images, files = contract.file_paths(choice["speciesID"], variant_of(record["variant"]), record["view"], choice["revision"]), {}, {}
    for kind in ("display", "thumbnail"):
        need(record[kind] == row[kind] == paths[kind], f"the {kind} file isn't named for this species, variant, view and revision")
        images[kind], files[paths[kind]] = derivative(folder / record[kind], kind, paths[kind], [record[f"{kind}SHA256"], row[f"{kind}SHA256"]])
    entry = manifest_entry(species, record, choice["revision"], PRESENTATION.get(record["group"], "landscape"), images)
    entry["pilot"] = {"number": choice["id"], "group": record["group"], "source": source_of(choice, pack)} | {
        key: record[key] for key in ("scientificQA", "technicalQA", "visualQA", "severity", "issue", "action", "technicalIssues")}
    return entry, files


def source_of(choice, pack):
    return "/".join(Path(choice["record"]).parts[-4:]) if "record" in choice else f"{pack.name}/{choice['id']}/review.json"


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
            k: row.get(k, "") for k in ("commonName", "scientificName", "group", "variant", "view", "display", "thumbnail", "scientificQA", "technicalQA", "visualQA", "severity", "humanDecision")} | {
            "source": source_of(choice, pack), "decision": choice.get("decision", "")}
        try:
            entry, new = candidate(choice, pack, rows, records, root)
            entries.append(entry); files |= new
            line |= {k: entry["pilot"][k] for k in ("scientificQA", "technicalQA", "visualQA", "severity")}
            for kind in ("display", "thumbnail"):
                line |= {kind: entry[kind]["path"], f"{kind}Width": entry[kind]["width"], f"{kind}Height": entry[kind]["height"], f"{kind}Bytes": entry[kind]["bytes"], f"{kind}SHA256": entry[kind]["sha256"]}
        except (Blocked, OSError, KeyError, ValueError) as error:
            problem = str(error) if isinstance(error, Blocked) else f"unreadable record: {error!r}"
            problems.append(f"{choice['id']}: {problem}")
        inventory.append(line | {"integration": "BLOCKED" if problem else "DEBUG_ONLY", "problem": problem})
    style = entries[0]["styleVersion"] if entries else "none-1.0"
    files[MANIFEST] = (json.dumps(manifest(entries, style), indent=1, ensure_ascii=False) + "\n").encode()
    return files, table(inventory, COLUMNS), problems


def differences(files, inventories, out=OUT, folder=INTEGRATION):
    present = {str(p.relative_to(out)): p.read_bytes() for p in out.rglob("*") if p.is_file() and p.name != ".DS_Store"} if out.exists() else {}
    found = [f"changed or missing: {name}" for name, data in sorted(files.items()) if present.get(name) != data]
    found += [f"not selected: {name}" for name in sorted(present.keys() - files.keys())]
    found += [f"changed or missing: {name}" for name, text in sorted(inventories.items()) if not (folder / name).is_file() or (folder / name).read_text() != text]
    return found


def write(files, inventories, out=OUT, folder=INTEGRATION):
    """Writes only what differs, and removes pictures that are no longer selected."""
    for name, data in files.items():
        path = out / name
        if path.is_file() and path.read_bytes() == data: continue
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    for path in out.rglob("*.webp"):
        if str(path.relative_to(out)) not in files: path.unlink()
    for name, text in inventories.items(): (folder / name).write_text(text)


def everything(root=ROOT):
    """What the Debug folder and its inventories should hold: ({path: bytes}, {name: CSV}, [problem], how many of each)."""
    files, pilot_rows, problems = build(json.loads((HERE / "selection.json").read_text()), root)
    pilots = {asset["speciesID"] for asset in json.loads(files[MANIFEST])["assets"]}
    more, rows, blocked = candidates.build(candidates.authorised(), pilots, root)
    counts = (len(pilots), sum(name.startswith("Candidates/display/") for name in more))
    return files | more, {INVENTORY.name: pilot_rows, candidates.INVENTORY: rows}, problems + blocked, counts


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--sync", action="store_true", help="update the Debug folder and list what is new (the default)")
    mode.add_argument("--check", action="store_true", help="change nothing; fail if the folder is out of date")
    mode.add_argument("--dry-run", action="store_true", help="change nothing; list what --sync would change")
    mode.add_argument("--authorise", metavar="BATCHES", help="allow the candidates now in these batches, such as 074 or 074-080, then sync")
    mode.add_argument("--report", metavar="FOLDER", type=Path, help="write the inventory, coverage and storage reports there")
    parser.add_argument("--decision", help="with --authorise: the owner's decision in coordination/DECISIONS.md")
    parser.add_argument("--revisions", action="store_true", help="with --authorise: also move species already allowed to their latest revision")
    parser.add_argument("--decode", action="store_true", help="also decode every picture in full and look for veils left around an animal (needs Pillow)")
    options = parser.parse_args(arguments)
    if options.authorise:
        for line in candidates.authorise(options.authorise, options.decision, options.revisions): print(line)
    if options.report:
        inventory.report(options.report)
        return 0
    files, inventories, problems, counts = everything()
    if options.decode:
        problems += candidates.undecodable(files)
        for name, share in candidates.hazy(files): print(f"look at {name}: a faint veil covers {share:.0%} of the picture outside the animal")
    changes = differences(files, inventories)
    if options.check: problems += changes
    elif options.dry_run:
        for change in changes: print(f"would update: {change}" if not change.startswith("not selected") else f"would remove: {change.split(': ', 1)[1]}")
    else: write(files, inventories)
    for problem in problems: print(problem)
    if not options.check:
        for line in candidates.news(): print(line)
    done = "checked" if options.check else f"in the folder after {len(changes)} change(s)" if not options.dry_run else f"selected, {len(changes)} change(s) to make"
    print(f"{counts[0]} pilots and {counts[1]} candidates {done}, {len(problems)} problem(s).")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
