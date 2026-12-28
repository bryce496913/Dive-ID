"""What the records of each kind of animal say, and which similar species they tell apart (CC-007E).

    python3 Tools/Identification/group_audit.py now.json --before before.json [--records-before COMMIT]

`now.json` is what the app itself can read of each species, from
`DIVEID_TOPIC_READINGS=now.json swift test --filter testWhatEachQuestionKnows`; `before.json` is the same
from an earlier version. It writes Reports/Identification/CC-007E/GroupAudit.{json,md} and
RayDifferences.md.

- Every species is in exactly one group, by its category and family. Groups the brief asks about that
  have no species are listed with 0, never left out.
- "Visible" means a colour, a marking or a feature of the body on record. A pale belly is not one: it is
  true of most sharks and rays, and a diver rarely sees it.
- Two species are "similar" when they share a genus, or a family of 30 species or fewer. They are told
  apart when at least one question has a different answer on record for each: a missing record is never a
  difference. Size, place, activity, company and depth don't count, as they change from day to day.
"""
from __future__ import annotations

import argparse
import itertools
import json
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
PACK = "DiveID/Resources/IdentificationPacks/Global/"
OUT = REPO / "Reports/Identification/CC-007E"
FLEETING = {"animal", "bodyPlan", "size", "width", "place", "activity", "company", "depth", "spines"}

SKATES = {"Rajidae", "Arhynchobatidae"}
CRABS = {"Portunidae", "Grapsidae", "Macrophthalmidae", "Majidae", "Ocypodidae", "Calappidae", "Cancridae", "Carcinidae", "Gecarcinidae", "Carpiliidae", "Geryonidae", "Oregoniidae"}
SHRIMPS = {"Penaeidae", "Palaemonidae", "Aristeidae", "Sergestidae", "Campylonotidae"}
LOBSTERS = {"Palinuridae", "Scyllaridae", "Nephropidae"}
BIVALVES = {"Pectinidae", "Veneridae", "Ostreidae", "Arcidae", "Cardiidae", "Mytilidae", "Cyrenidae", "Donacidae", "Lucinidae", "Pholadidae", "Arcticidae"}
SNAILS = {"Strombidae", "Volutidae", "Ranellidae", "Melongenidae", "Muricidae", "Buccinidae", "Busyconidae", "Cypraeidae", "Nassariidae", "Neritidae", "Trochidae", "Haliotidae"}
GROUPS = ["Sharks", "Rays and stingrays", "Skates", "Chimaeras", "Crabs", "Hermit crabs", "Shrimps and prawns", "Mantis shrimps", "Lobsters", "Other crustaceans",
          "Octopuses", "Squids", "Cuttlefishes", "Nudibranchs", "Other sea slugs", "Marine snails", "Bivalves", "Other molluscs", "Sea stars", "Brittle stars", "Sea urchins",
          "Sea cucumbers", "Feather stars", "Jellyfishes", "Anemones", "Worms", "Other animals", "Turtles"]
SINGLE = {"shark": "Sharks", "octopus": "Octopuses", "squid": "Squids", "sea urchin": "Sea urchins", "sea cucumber": "Sea cucumbers", "jellyfish": "Jellyfishes", "worm": "Worms", "turtle": "Turtles", "sea squirt": "Other animals", "horseshoe crab": "Other animals"}


def family(record, known):
    genus = record["scientificName"].split()[0]
    return (record.get("taxonomy") or {}).get("family") or known.get(genus)


def group(record, fam):
    """The one group a species is counted in; None for bony fishes."""
    category = record["categories"][0]
    if category in SINGLE:
        return SINGLE[category]
    if category == "ray":
        return "Skates" if fam in SKATES else "Rays and stingrays"
    if category == "crustacean":
        return "Crabs" if fam in CRABS else "Shrimps and prawns" if fam in SHRIMPS else "Lobsters" if fam in LOBSTERS else "Other crustaceans"
    if category == "mollusk":
        return "Cuttlefishes" if fam in {"Sepiidae", "Sepiolidae"} else "Bivalves" if fam in BIVALVES else "Marine snails" if fam in SNAILS else "Other molluscs"
    return None


def colors(text):
    return {c for c in text.split(",") if c}


def traits(record, forms):
    """Which kinds of evidence a species has, from its record and what was read beside it."""
    main = next((f for f in forms if f["form"] == "main"), {})
    found = set()
    body, other = set(), set()
    for fact in main.get("c", []):
        place, _, shades = fact.partition(":")
        region = place.rstrip("!")
        if region in {"belly", "listed"}:
            continue
        (body if region in {"body", "back", "side"} and "!" not in place else other).update(colors(shades))
    listed = set(record.get("colors") or [])
    if body or listed:
        found.add("primaryColour")
    if other or len(body) > 1:
        found.add("secondaryColour")
    if main.get("p") or record.get("markings"):
        found.add("pattern")
    if main.get("f") or record.get("tailShape"):
        found.add("anatomy")
    if main.get("s") or record.get("bodyShapes"):
        found.add("bodyShape")
    if found & {"primaryColour", "secondaryColour", "pattern", "anatomy"}:
        found.add("visible")
    size = record.get("maximumSizeCentimeters") or (record.get("measurements") or {}).get("maximumRecordedCentimeters")
    if size:
        found.add("size")
    if record.get("habitats") or any(f.get("h") for f in forms):
        found.add("habitat")
    if record.get("behaviors") or any(f.get("b") for f in forms):
        found.add("behaviour")
    if record.get("regions"):
        found.add("distribution")
    return found


TRAITS = ["visible", "primaryColour", "secondaryColour", "pattern", "anatomy", "bodyShape", "size", "habitat", "behaviour", "distribution", "questions", "distinguished"]
TITLES = ["visible", "main colour", "second colour", "pattern", "anatomy", "shape", "size", "habitat", "behaviour", "range", "3+ questions", "told from one like it"]


def readings(path):
    data = json.loads(Path(path).read_text())
    return {s: {t: v[i] for t, v in data["topics"].items()} for i, s in enumerate(data["species"])}, data["questions"]


def differences(a, b):
    """Questions with a recorded answer for both and none in common."""
    return sorted(t for t in a if t not in FLEETING and a[t] > 0 and b.get(t, 0) > 0 and not a[t] & b[t])


def load(commit):
    def read(name):
        text = subprocess.run(["git", "-C", str(REPO), "show", f"{commit}:{PACK}{name}"], capture_output=True, text=True, check=True).stdout if commit else (REPO / PACK / name).read_text()
        return json.loads(text)
    records = read("Creatures.json")
    return records, read("Enrichment.json")["species"]


def audit(path, commit):
    records, enrichment = load(commit)
    read, questions = readings(path)
    known = {r["scientificName"].split()[0]: r["taxonomy"]["family"] for r in records if (r.get("taxonomy") or {}).get("family")}
    species = {}
    for record in records:
        fam = family(record, known)
        name = group(record, fam)
        if name:
            species[record["id"]] = {"name": record["scientificName"], "common": record["commonName"], "family": fam, "group": name, "traits": traits(record, enrichment.get(record["id"], []))}
    sizes = Counter(s["family"] for s in species.values())
    pairs = []
    by = defaultdict(list)
    for key, s in species.items():
        by[s["family"] if s["family"] and sizes[s["family"]] <= 30 else s["name"].split()[0]].append(key)
    for members in by.values():
        for a, b in itertools.combinations(sorted(members, key=lambda k: species[k]["name"]), 2):
            pairs.append((a, b, differences(read[a], read[b])))
    for a, b, found in pairs:
        if found:
            species[a]["traits"].add("distinguished")
            species[b]["traits"].add("distinguished")
    for key, s in species.items():
        if sum(v > 0 for t, v in read[key].items() if t not in {"animal", "bodyPlan"}) >= 3:
            s["traits"].add("questions")
    return species, pairs, questions, read


def tally(species, pairs):
    out = {}
    for name in GROUPS:
        own = [s for s in species.values() if s["group"] == name]
        mine = [p for p in pairs if species[p[0]]["group"] == name]
        out[name] = {"species": len(own), **{t: sum(t in s["traits"] for s in own) for t in TRAITS}, "similarPairs": len(mine), "pairsToldApart": sum(bool(p[2]) for p in mine)}
    return out


def markdown(now, before):
    rows = ["# What the records of each animal group say", "",
            "Written by `Tools/Identification/group_audit.py`. Every count is of species in the catalogue, out of all species of that group; an arrow goes from CC-007D to CC-007E, and one number means no change.", "",
            "| Group | species | " + " | ".join(TITLES) + " | similar pairs | told apart |", "|---" * (len(TITLES) + 4) + "|"]
    def cell(a, b):
        return str(b) if a == b else f"{a} → **{b}**"
    absent = []
    for name in GROUPS:
        n, b = now[name], before[name]
        if not n["species"]:
            absent.append(name)
            continue
        rows.append(f"| {name} | {n['species']} | " + " | ".join(cell(b[t], n[t]) for t in TRAITS) + f" | {n['similarPairs']} | {cell(b['pairsToldApart'], n['pairsToldApart'])} |")
    total = lambda d, t: sum(v[t] for v in d.values())
    rows.append(f"| **All of these** | {total(now, 'species')} | " + " | ".join(cell(total(before, t), total(now, t)) for t in TRAITS) + f" | {total(now, 'similarPairs')} | {cell(total(before, 'pairsToldApart'), total(now, 'pairsToldApart'))} |")
    rows += ["", "**Not in the catalogue at all:** " + ", ".join(a.lower() for a in absent) + ". The app says so when one is described. Adding a species needs its own record and the owner's approval.", "",
             "\"Visible\" is a colour, marking or body feature on record, and a pale belly isn't counted. \"3+ questions\": the record answers at least three follow-up questions. \"Similar\" species share a genus or a small family; they are told apart when a question has a different recorded answer for each, leaving out size, place, activity, company and depth.", ""]
    return "\n".join(rows)


def rays(now, before):
    species, pairs, _, read = now
    earlier = {(a, b): d for a, b, d in before[1]}
    mine = [p for p in pairs if species[p[0]]["group"] in {"Rays and stingrays", "Skates"}]
    rows = ["# Which rays and skates can be told apart, and by what", "", "Written by `Tools/Identification/group_audit.py`: every pair within a family. A question is listed when both records answer it and no answer is the same.", "",
            f"{len(mine)} pairs; {sum(bool(earlier.get((a, b))) for a, b, _ in mine)} were told apart after CC-007D and {sum(bool(d) for _, _, d in mine)} now.", ""]
    families = defaultdict(list)
    for a, b, d in mine:
        families[species[a]["family"] or "Family not recorded"].append((a, b, d))
    for name, items in sorted(families.items(), key=lambda x: -len(x[1])):
        rows += [f"## {name}: {sum(bool(d) for *_, d in items)} of {len(items)} pairs", ""]
        told = sorted((i for i in items if i[2]), key=lambda i: (-len(i[2]), species[i[0]]["name"]))
        if told:
            rows += ["| Pair | Before | Now | Questions that separate them |", "|---|---:|---:|---|"]
            rows += [f"| *{species[a]['name']}* and *{species[b]['name']}* | {len(earlier.get((a, b), []))} | {len(d)} | {', '.join(d)} |" for a, b, d in told]
            rows.append("")
        silent = Counter()
        for a, b, d in items:
            if not d:
                for key in (a, b):
                    if len([t for t, v in read[key].items() if v > 0 and t not in FLEETING]) < 4:
                        silent[species[key]["name"]] += 1
        rest = [i for i in items if not i[2]]
        if rest:
            rows += [f"Still alike: {len(rest)} pairs." + (" Mostly because these records say too little: " + ", ".join(f"*{n}*" for n, _ in silent.most_common(8)) + "." if silent else " Their records give the same answers."), ""]
    return "\n".join(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("readings")
    parser.add_argument("--before", required=True)
    parser.add_argument("--records-before", default="a97d2bb")
    options = parser.parse_args()
    now, before = audit(options.readings, None), audit(options.before, options.records_before)
    counts, earlier = tally(*now[:2]), tally(*before[:2])
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "GroupAudit.json").write_text(json.dumps({"schemaVersion": 1, "before": earlier, "now": counts}, indent=1) + "\n")
    (OUT / "GroupAudit.md").write_text(markdown(counts, earlier))
    (OUT / "RayDifferences.md").write_text(rays(now, before))
    print("\n".join(f"{n:22}{c['species']:4} visible {earlier[n]['visible']:3} → {c['visible']:3}  pairs {c['similarPairs']:4}: {earlier[n]['pairsToldApart']:4} → {c['pairsToldApart']:4}" for n, c in counts.items()))


if __name__ == "__main__":
    main()
