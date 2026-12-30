"""Corrections to published records, laid over the drafts when the pack is written.

Data/GlobalMarine/Corrections.json holds sets of corrections. Each one names a species, the
exact value it replaces, the new value, its sources, how it was checked and what it changes for
search and artwork. `publish_global.py` applies them last, so:

- the pinned source tables, the drafts and the approval records are never edited. Delete a
  correction and publish again, and the old value is back;
- a correction whose old value is no longer there stops the publish. It never guesses;
- the owner's batch approval is matched against the record as approved. The record keeps it,
  and its review note says that the value changed since, on whose authority, and that only an
  agent checked it. A correction is never presented as a second human review.

Changes: {"field", "from", "to"}. In a list field, `from` null adds and `to` null removes one
item, in place. A form's own text is reached with "id" (the form) and "key" (its field).
`python3 Tools/FishBaseIntake/corrections.py --register CC-007I` prints that set's register as Markdown.
"""
import argparse
import json
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CORRECTIONS = REPO / "Data/GlobalMarine/Corrections.json"
GROUPS = "ABCDEFGH"
APPLIED = REPO / "Data/CatalogReview/GlobalBatches/AppliedCorrections.json"
REQUIRED = ("speciesID", "scientificName", "commonName", "request", "group", "changes", "reason", "sources",
            "verification", "searchImpact", "illustrationImpact")
# What a correction may never touch: the ID, the review itself and the images.
FIXED = {"id", "review", "imageAssetName", "bundledImage", "dataSources", "scientificName", "categories"}


class CorrectionError(ValueError):
    pass


def load(path=CORRECTIONS):
    path = Path(path)
    return json.loads(path.read_text())["sets"] if path.exists() else []


def _replace(holder, field, old, new, label):
    value = holder.get(field)
    if isinstance(value, list):
        if old is None:
            if new in value:
                raise CorrectionError(f"{label}: {field} already has {new!r}")
            holder[field] = sorted(value + [new]) if field in ("colors", "markings", "regions") else value + [new]
        elif old not in value:
            raise CorrectionError(f"{label}: {field} has no {old!r}")
        elif new is None:
            holder[field] = [v for v in value if v != old]
        else:
            holder[field] = [new if v == old else v for v in value]
    elif value != old:
        raise CorrectionError(f"{label}: {field} is {value!r}, not {old!r}")
    else:
        holder[field] = new


def apply(records, sets):
    """Correct `records` in place. Returns the corrected species IDs."""
    by_id, corrected = {r["id"]: r for r in records}, []
    for group in sets:
        for item in group["corrections"]:
            missing = [k for k in REQUIRED if not item.get(k)]
            if missing:
                raise CorrectionError(f"{item.get('speciesID')}: no {', '.join(missing)}")
            record = by_id.get(item["speciesID"])
            if record is None or record["scientificName"] != item["scientificName"]:
                raise CorrectionError(f"{item['speciesID']} isn't {item['scientificName']}")
            for change in item["changes"]:
                if change["field"] in FIXED or change["field"] not in record:
                    raise CorrectionError(f"{item['scientificName']}: {change['field']} can't be corrected here")
                holder, field = record, change["field"]
                if "id" in change:
                    holder = next((v for v in record[field] if v["id"] == change["id"]), None)
                    field = change["key"]
                    if holder is None:
                        raise CorrectionError(f"{item['scientificName']}: no form {change['id']!r}")
                _replace(holder, field, change["from"], change["to"], item["scientificName"])
            note = (f"Corrected after that approval in {group['id']} on {group['date']} ({item['request']}), on "
                    f"{group['authorisedBy']}'s authority. Checked against its source by an agent, not by a person.")
            record["review"] = dict(record["review"], reviewerNotes=" ".join(
                filter(None, [record["review"].get("reviewerNotes"), note])))
            corrected.append(record["id"])
    return corrected


def fingerprints(records):
    sys.path.insert(0, str(REPO / "Tools/CatalogReview"))
    from catalog_review import content_fingerprint
    return {r["id"]: content_fingerprint(r) for r in records}


def applied_text(sets, before, after):
    """Which approved content each corrected record comes from. The release check
    (publication_expectations.py) follows it from the pack back to the owner's approval."""
    return json.dumps({i["speciesID"]: {"set": g["id"], "approved": before[i["speciesID"]], "corrected": after[i["speciesID"]]}
                       for g in sets for i in g["corrections"]}, indent=1, sort_keys=True) + "\n"


def show(change, value):
    return "(nothing)" if value is None else str(value)


def register(sets):
    """The correction register: every question with its outcome."""
    lines = []
    for group in sets:
        rows = group["corrections"]
        lines += [f"# Correction register, {group['id']}", "",
                  f"{len(rows) + len(group['open'])} questions: {len(rows)} corrected, "
                  f"{sum(o['disposition'] == 'held' for o in group['open'])} held, "
                  f"{sum(o['disposition'] == 'closed' for o in group['open'])} confirmed as solved.", "",
                  f"Written by `python3 Tools/FishBaseIntake/corrections.py --register {group['id']}` from "
                  f"[Corrections.json](../../../Data/GlobalMarine/Corrections.json). Don't edit it by hand.", "",
                  f"**Authority:** {group['authorisation']}", "",
                  "**Review status of every correction:** checked by an agent, not by a person. The record keeps the owner's "
                  "approval of its other content, and its note says what changed.", "", "## Corrected", ""]
        for letter in GROUPS:
            chosen = [r for r in rows if r["group"] == letter]
            if not chosen:
                continue
            lines += [f"### Group {letter} ({len(chosen)})", ""]
            for r in chosen:
                lines += [f"**{r['commonName']}**, *{r['scientificName']}*, `{r['speciesID']}` ({r['request']})", "",
                          "| Field | Was | Now |", "|---|---|---|"]
                lines += [f"| {c['field']}{' (' + c['id'] + ')' if 'id' in c else ''} | {show(c, c['from'])} | {show(c, c['to'])} |" for c in r["changes"]]
                sources = "; ".join(f"[{s['citation']}]({s['url']}), read {s['accessedDate']}" for s in r["sources"])
                lines += ["", f"- **Why:** {r['reason']}", f"- **Sources:** {sources}", f"- **How checked:** {r['verification']}",
                          f"- **Search:** {r['searchImpact']}", f"- **Artwork:** {r['illustrationImpact']}", ""]
        lines += ["## Held or already solved", "", "| Group | Request | Species | ID | Outcome | Why |", "|---|---|---|---|---|---|"]
        lines += [f"| {o['group']} | {o['request']} | {o['commonName']}, *{o['scientificName']}* | `{o['speciesID']}` | {o['disposition'].capitalize()} | {o['reason']} |"
                  for o in sorted(group["open"], key=lambda o: o["group"])]
        lines += [""]
    return "\n".join(lines)


def review(group, pack):
    """One row a question: what was asked, what the record says now, and what came of it."""
    records = {r["id"]: r for r in pack}
    cell = lambda v: "; ".join(map(str, v)) if isinstance(v, list) else "nothing" if v is None else str(v)
    table = lambda head, rows: ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)] + ["| " + " | ".join(str(v).replace("|", "/") for v in r) + " |" for r in rows]
    fixed, still = group["corrections"], group["open"]
    asked = [o for o in still if o["group"] != "H"]
    lines = [f"# Scientific questions of {group['id']}", "",
             f"Written by `python3 Tools/FishBaseIntake/corrections.py --review {group['id']}`. {len(fixed) + len(still)} questions from Codex, CX-008-R29 to R36: **{len(fixed)} corrected, {sum(o['disposition'] == 'closed' for o in still)} confirmed as already right, {sum(o['disposition'] == 'held' for o in asked)} held for the owner, {len(still) - len(asked)} about a photo only.**", "",
             "An agent read every source named; no person has checked one. Nothing was carried over from a similar species. Sources, exact fields and how each was checked: [CorrectionRegister.md](CorrectionRegister.md).", "", "## Corrected", ""]
    lines += table(["Request", "Species", "Concern", "Was", "Now", "Evidence", "Search", "Artwork"],
                   [(r["request"], f"*{r['scientificName']}* `{r['speciesID'][:8]}`", r["concern"], "<br>".join(dict.fromkeys(cell(c["from"]).rstrip(".") for c in r["changes"])), "<br>".join(dict.fromkeys(cell(c["to"]).rstrip(".") for c in r["changes"])), r["evidence"], r["searchImpact"], r["illustrationImpact"]) for r in fixed])
    lines += ["", "## Held, or already right", "", "No value changed. **Recommendation for every held one: leave it, and look in the source named.**", ""]
    lines += table(["Request", "Species", "Concern", "The record says", "Evidence", "Outcome", "Why, and where to look next"],
                   [(r["request"], f"*{r['scientificName']}* `{r['speciesID'][:8]}`", r["concern"], held(records[r["speciesID"]], r), r["evidence"], r["disposition"].capitalize(), r["reason"]) for r in asked])
    lines += ["", "Until they are settled, none of them changes a search result by itself: the search doesn't compare counts, and it weighs a range only when a diver names a place. An artist should treat each as uncertain.", "", "## About a photo only", "",
              "Codex asked whether an old reference photo shows the species. No record rests on one, and no screen shows one. But the photo search compares pictures with all 15: their fingerprints are in its index. If one shows another animal, a photo search can be misled. Taking them out needs the index built again on a Mac, so it is left for the owner to decide.", ""]
    lines += table(["Request", "Species", "Concern"], [(r["request"], f"*{r['scientificName']}* `{r['speciesID'][:8]}`", r["concern"]) for r in still if r["group"] == "H"])
    return "\n".join(lines) + "\n"


def held(record, item):
    """The fields a held question is about."""
    if item["group"] == "F":
        return record["geographicRange"]
    if item["group"] == "E" and "count" not in item["reason"]:
        return "; ".join([f"tail {record['tailShape'] or 'not recorded'}"] + [f for f in record["distinguishingFeatures"] if "ail" in f or "tail" in f])
    return "; ".join(record["finAndSpineClues"] + [f"tail {record['tailShape'] or 'not recorded'}"])


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--register", metavar="SET", help="print this set's register as Markdown")
    parser.add_argument("--review", metavar="SET", help="print this set's questions, one row each")
    options = parser.parse_args(argv)
    wanted = options.register
    if options.review:
        pack = json.loads((APPLIED.parents[3] / "DiveID/Resources/IdentificationPacks/Global/Creatures.json").read_text())
        print(review(next(g for g in load() if g["id"] == options.review), pack), end="")
    elif wanted:
        print(register([g for g in load() if g["id"] == wanted]), end="")
    else:
        for group in load():
            print(f"{group['id']}: {len(group['corrections'])} corrections, {len(group['open'])} open or closed questions")
    return 0


if __name__ == "__main__":
    sys.exit(main())
