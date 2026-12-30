"""The full account of what Codex has made: every revision's disposition, every species' coverage, and what it all weighs.

    python3 Tools/PilotIllustrations/import_pilot.py --report FOLDER

A picture of one day, counted from species IDs and files on disk, never from batch sizes.
It reads Codex's folders and writes only to FOLDER. No build and no other tool reads the result.
"""
import collections
import datetime
import json
import statistics

import candidates
from checks import MANIFEST, ROOT, Blocked, species_records, table

DEBUG = ROOT / "Data/SpeciesIllustrations/Integration/PilotIllustrations"
PRODUCTION = ROOT / "DiveID/Resources/IdentificationPacks/Global/Illustrations"
DISPOSITIONS = ["speciesID", "commonName", "scientificName", "group", "collection", "batch", "number", "revision", "disposition", "reason", "production",
                "displayBytes", "thumbnailBytes", "displaySHA256", "thumbnailSHA256", "source"]
COVERAGE = ["speciesID", "commonName", "scientificName", "family", "group", "status", "reason", "collection", "batch", "number", "revision",
            "displayBytes", "thumbnailBytes", "displaySHA256", "thumbnailSHA256"]


def assets():
    """[(pilot or candidate entry)] the app shows, pilots first."""
    return [a for name in (MANIFEST, f"{candidates.FOLDER}/{MANIFEST}") for a in json.loads((DEBUG / name).read_text())["assets"]]


def dispositions():
    """One row for every revision with files or an original, whether or not any build shows it."""
    found, unreadable = candidates.discover()
    if unreadable: raise SystemExit("\n".join(unreadable))
    pins, records, rows = candidates.authorised(), species_records(), []
    latest = {}
    for species, revision in found: latest[species] = max(revision, latest.get(species, 0))
    for (species, revision), c in sorted(found.items(), key=lambda item: (item[1].batch, item[0])):
        shown = next((r for s, r in pins if s == species), None)
        invalid = ""
        try: candidates.check(c, records, accepted=pins.get((species, revision), ({}, ""))[0].get("accepts", ""))
        except (Blocked, KeyError, ValueError, OSError) as error: invalid = str(error)
        if revision == shown: disposition, reason = ("EXCLUDED", invalid) if invalid else ("INTEGRATED", f"in the app without approval, {pins[species, revision][1]}")
        elif revision < max(latest[species], shown or 0): disposition, reason = "SUPERSEDED", f"by r{latest[species]}"
        elif invalid: disposition, reason = "AWAITING_CORRECTION", invalid
        else: disposition, reason = "AWAITING_AUTHORISATION", "no owner decision names it"
        about = c.about
        rows.append({"speciesID": species, "commonName": about["commonName"], "scientificName": about["scientificName"], "group": about["group"], "collection": c.collection,
                     "batch": c.batch, "number": c.number, "revision": revision, "disposition": disposition, "reason": reason, "production": "AWAITING_APPROVAL",
                     **{f"{kind}Bytes": c.outputs[kind]["bytes"] for kind in ("display", "thumbnail")}, **{f"{kind}SHA256": c.digest(kind) for kind in ("display", "thumbnail")}, "source": c.source})
    for batch in candidates.batches():
        for path in sorted(batch.glob("*/rejected.json")):
            species = records[path.parent.name]
            rows.append({"speciesID": path.parent.name, "commonName": species["commonName"], "scientificName": species["scientificName"], "collection": batch.parent.name, "batch": batch.name,
                         "revision": 1, "disposition": "SUPERSEDED" if path.parent.name in latest else "AWAITING_CORRECTION", "production": "NOT_ELIGIBLE",
                         "reason": f"Codex rejected the original, which has no files for the app: {json.loads(path.read_text())['reason']}", "source": "/".join(path.relative_to(ROOT / candidates.REVIEWS).parts)})
    for a in assets():
        if a["pilot"].get("batch"): continue
        species = records[a["speciesID"]]
        rows.insert(0, {"speciesID": a["speciesID"], "commonName": species["commonName"], "scientificName": species["scientificName"], "group": a["pilot"]["group"], "collection": "CX-005", "batch": "pilot",
                        "number": a["pilot"]["number"], "revision": a["revision"], "disposition": "ALREADY_INTEGRATED", "reason": "pilot, in the app without approval", "production": "AWAITING_APPROVAL",
                        **{f"{kind}{n}": a[kind][k] for kind in ("display", "thumbnail") for n, k in (("Bytes", "bytes"), ("SHA256", "sha256"))}, "source": a["pilot"]["source"]})
    rows.sort(key=lambda r: (r["batch"] != "pilot", r["batch"], str(r.get("number", "~")), r["revision"]))
    return rows


def coverage(rows):
    """One row for every species in the catalogue: what the app shows, or why it shows nothing."""
    register, current = candidates.register(), {}
    for row in rows:
        if row["disposition"] not in ("SUPERSEDED",): current[row["speciesID"]] = row
    result = []
    for species, record in sorted(species_records().items(), key=lambda item: item[1]["scientificName"]):
        line = {"speciesID": species, "commonName": record["commonName"], "scientificName": record["scientificName"], "family": register.get(species, {}).get("family", ""),
                "group": register.get(species, {}).get("group", "")}
        row = current.get(species)
        if row:
            line |= {k: row.get(k, "") for k in COVERAGE if k in row and k not in line} | {"status": {"ALREADY_INTEGRATED": "PILOT", "INTEGRATED": "CANDIDATE"}.get(row["disposition"], row["disposition"]), "reason": row["reason"]}
        elif species in register:
            entry = register[species]
            line |= {"status": "ON_HOLD" if entry["status"] == "blocked" else "AWAITING_ARTWORK", "reason": entry["issues"] or entry["status"]}
        else: line |= {"status": "AWAITING_ARTWORK", "reason": "not in Codex's register"}
        result.append(line)
    return result


def size(folder): return sum(p.stat().st_size for p in folder.rglob("*") if p.is_file() and p.name != ".DS_Store") if folder.exists() else 0


def mb(count): return f"{count / 1_000_000:,.1f} MB"


def grid(header, rows): return "\n".join(["| " + " | ".join(header) + " |", "|" + "---|" * len(header), *("| " + " | ".join(str(c) for c in row) + " |" for row in rows)]) + "\n"


def report(folder):
    folder.mkdir(parents=True, exist_ok=True)
    rows = dispositions()
    species = coverage(rows)
    count = collections.Counter(r["disposition"] for r in rows)
    status = collections.Counter(r["status"] for r in species)
    current = [r for r in rows if r["disposition"] in ("ALREADY_INTEGRATED", "INTEGRATED")]
    revisions = collections.defaultdict(set)
    for r in rows: revisions[r["speciesID"]].add(r["revision"])
    drawn = {r["speciesID"] for r in rows if r.get("displaySHA256")}
    reasons = collections.Counter(r["reason"].split(":")[0] if r["reason"].startswith("the") or r["reason"].startswith("Codex") else r["reason"] for r in rows if r["disposition"] in ("EXCLUDED", "AWAITING_CORRECTION"))
    today = datetime.date.today().isoformat()
    intro = f"Generated {today} by `python3 Tools/PilotIllustrations/import_pilot.py --report {folder}`. Counted from species IDs and the files on disk.\n"
    (folder / "IllustrationDispositions.csv").write_text(table(rows, DISPOSITIONS))
    (folder / "IllustrationCoverage.csv").write_text(table(species, COVERAGE))
    batches = collections.defaultdict(collections.Counter)
    for r in rows: batches[r["batch"]][r["disposition"]] += 1
    names = ["ALREADY_INTEGRATED", "INTEGRATED", "SUPERSEDED", "EXCLUDED", "AWAITING_CORRECTION", "AWAITING_AUTHORISATION"]
    (folder / "IllustrationInventory.md").write_text(f"""# Illustration inventory

{intro}
[Every revision and its disposition](IllustrationDispositions.csv) · [every species](IllustrationCoverage.csv)

## Counts

""" + grid(["", "Count"], [
        ["Species in the catalogue", f"{len(species):,}"],
        ["Illustration revisions with an app-ready pair of files", sum(bool(r.get("displaySHA256")) for r in rows)],
        ["Originals Codex rejected before making files", sum(not r.get("displaySHA256") for r in rows)],
        ["Species with an illustration", len(drawn)],
        ["… pilots, in the app", status["PILOT"]],
        ["… CX-008 candidates, in the app", status["CANDIDATE"]],
        ["… waiting for the owner's authorisation", status["AWAITING_AUTHORISATION"]],
        ["Species the app shows", f"{len(current)} ({len(current) / len(species):.2%})"],
        ["Species with more than one revision on disk", sum(len(v) > 1 for v in revisions.values())],
        ["Superseded revisions, including rejected originals", count["SUPERSEDED"]],
        ["Missing display or thumbnail files", reasons["the display file is missing"] + reasons["the thumbnail file is missing"]],
        ["Files whose checksum differs from Codex's record", sum(v for k, v in reasons.items() if "isn't the one" in k)],
        ["Invalid source references", sum(v for k, v in reasons.items() if "master" in k or "names another" in k)],
        ["Species IDs not in the catalogue", sum(r["speciesID"] not in species_records() for r in rows)],
        ["Species claimed by two current illustrations", len(current) - len({r["speciesID"] for r in current})],
        ["Technically invalid (any check failed)", count["EXCLUDED"] + count["AWAITING_CORRECTION"]],
        ["Visually accepted by the owner (pilots, D-CX-05)", status["PILOT"]],
        ["Reviewed by a person, scientifically", 0],
        ["Approved for production", size(PRODUCTION) and "see the production manifest" or 0],
        ["Species on research hold or blocked for evidence", f"{status['ON_HOLD']:,}"],
        ["Species awaiting artwork", f"{status['AWAITING_ARTWORK']:,}"]]) + """
"With an illustration" counts species. A species with three revisions counts once.

## By batch

""" + grid(["Batch", "Already integrated", "Integrated", "Superseded", "Excluded", "Awaiting correction", "Awaiting authorisation"],
           [[b, *(c[n] or "" for n in names)] for b, c in sorted(batches.items(), key=lambda i: (i[0] != "pilot", i[0]))]))
    storage(folder, rows, species, intro)
    print(f"{len(rows)} revisions and {len(species)} species reported in {folder}")


def storage(folder, rows, species, intro):
    shown = [r for r in rows if r["disposition"] in ("ALREADY_INTEGRATED", "INTEGRATED")]
    parts = {"pilot": [r for r in shown if r["batch"] == "pilot"], "new": [r for r in shown if r["batch"] != "pilot"]}
    def total(part, kind): return sum(r[f"{kind}Bytes"] for r in part)
    manifests = {"pilot": (DEBUG / MANIFEST).stat().st_size, "new": (DEBUG / candidates.FOLDER / MANIFEST).stat().st_size}
    pairs = [r["displayBytes"] + r["thumbnailBytes"] for r in shown]
    each, entry = statistics.mean(pairs), manifests["new"] / len(parts["new"])
    # Pictures by group, because Codex began with the reef fish and the rest of the catalogue isn't like them.
    groups = collections.defaultdict(list)
    for r in shown: groups[r["group"]].append(r)
    left_out = [r for r in rows if r.get("displaySHA256") and r not in shown]
    quarter = statistics.quantiles(pairs, n=10)
    (folder / "IllustrationStorage.md").write_text(f"""# Illustration storage

{intro}
Sizes are bytes in the files, in millions (MB). A phone rounds each file up to its block size, and the App Store compresses nothing here, because WebP is already compressed.

## Measured

""" + grid(["", "Files", "Size"], [
        ["Pilots, display", len(parts["pilot"]), mb(total(parts["pilot"], "display"))],
        ["Pilots, thumbnails", len(parts["pilot"]), mb(total(parts["pilot"], "thumbnail"))],
        ["New candidates, display", len(parts["new"]), mb(total(parts["new"], "display"))],
        ["New candidates, thumbnails", len(parts["new"]), mb(total(parts["new"], "thumbnail"))],
        ["Two manifests", 2, f"{sum(manifests.values()) / 1000:,.0f} KB"],
        ["**The whole folder**", 2 * len(shown) + 2, f"**{mb(size(DEBUG))}**"],
        ["Release and Internal, unapproved", 0, "0"],
        ["Release and Internal, approved", 0, mb(size(PRODUCTION)) if size(PRODUCTION) else "0"],
        ["Merged but in no build (superseded or not authorised)", 2 * len(left_out), mb(sum(r["displayBytes"] + r["thumbnailBytes"] for r in left_out))]]) + "\n" +
    grid(["Per picture", "Mean", "Median", "Largest"], [[kind.capitalize(), *(f"{v / 1000:,.0f} KB" for v in (statistics.mean(b), statistics.median(b), max(b)))]
                                                        for kind in ("display", "thumbnail") for b in [[r[f"{kind}Bytes"] for r in shown]]]) + """
### Largest pairs

""" + grid(["Number", "Species", "Display", "Thumbnail"], [[r["number"], r["commonName"], f"{r['displayBytes'] / 1000:,.0f} KB", f"{r['thumbnailBytes'] / 1000:,.0f} KB"]
                                                           for r in sorted(shown, key=lambda r: -(r["displayBytes"] + r["thumbnailBytes"]))[:10]]) + """
### By Codex's anatomical group

""" + grid(["Group", "Species", "Total", "Mean pair"], [[g, len(v), mb(sum(r["displayBytes"] + r["thumbnailBytes"] for r in v)), f"{statistics.mean(r['displayBytes'] + r['thumbnailBytes'] for r in v) / 1000:,.0f} KB"]
                                                        for g, v in sorted(groups.items(), key=lambda i: -len(i[1]))]) + f"""
## Estimates, not measurements

One pair for each species at today's quality 90 and sizes, plus {entry:,.0f} bytes of manifest each. "If all like today's" uses the mean pair of {each / 1000:,.0f} KB. The range uses a mean as low as today's lightest tenth ({quarter[0] / 1000:,.0f} KB) or as high as the heaviest ({quarter[-1] / 1000:,.0f} KB), because the {len(shown)} drawn so far are mostly reef fish, and invertebrates, sharks and the rest may be simpler or busier.

""" + grid(["Species", "If all like today's", "Range", "Thumbnails alone"], [[f"{n:,}", mb(n * (each + entry)), f"{mb(n * (quarter[0] + entry))} to {mb(n * (quarter[-1] + entry))}",
           mb(n * statistics.mean(r["thumbnailBytes"] for r in shown))] for n in (4_798, 5_000, 10_000)]) + "\nWhat to do about it: [options and a recommendation](IllustrationStorageOptions.md).\n")
