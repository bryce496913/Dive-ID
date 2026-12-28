#!/usr/bin/env python3
"""How the well-known look-alikes in each group divers confuse can be told apart, from the records.

    python3 Tools/Identification/look_alikes.py [--check]

Reads Data/Identification/Enrichment/Distinctions.jsonl, which compares every pair of similar species
on what both are known to have, and writes Reports/Identification/LookAlikes.md. The search gives no
pair a bonus: it compares each animal with what was described, and these same traits decide.
"""
from __future__ import annotations

import argparse
import json
from collections import Counter

import enrich

OUT = enrich.REPO / "Reports/Identification/LookAlikes.md"
GROUPS = {
    "Surgeonfish and tangs": lambda r, f: f == "Acanthuridae", "Butterflyfish": lambda r, f: f == "Chaetodontidae" and "bannerfish" not in r["commonName"].lower(), "Bannerfish": lambda r, f: f == "Chaetodontidae" and "bannerfish" in r["commonName"].lower(),
    "Angelfish": lambda r, f: f == "Pomacanthidae", "Clownfish": lambda r, f: r["scientificName"].startswith("Amphiprion "), "Wrasses": lambda r, f: f == "Labridae" and not parrot(r), "Parrotfish": lambda r, f: f == "Scaridae" or parrot(r),
    "Triggerfish": lambda r, f: f == "Balistidae", "Reef sharks": lambda r, f: f in ("Carcharhinidae", "Triakidae", "Ginglymostomatidae"), "Stingrays": lambda r, f: f in ("Dasyatidae", "Urotrygonidae", "Myliobatidae", "Aetobatidae"),
    "Moray eels": lambda r, f: f == "Muraenidae", "Crustaceans": lambda r, f: "crustacean" in r["categories"],
}
PARTS = {"tailBase": "tail base", "dorsalFin": "dorsal fin", "pectoralFin": "pectoral fins", "pelvicFin": "pelvic fins", "analFin": "anal fin", "listed": "any part"}
SHOWN = 8


def parrot(record):
    return "parrotfish" in record["commonName"].lower()


def difference(row):
    values = [" and ".join(v) if isinstance(v, list) else str(v) for v in row["values"]] if row.get("values") else []
    part = PARTS.get(row.get("part"), row.get("part"))
    name = " ".join(x for x in (part if part != "body" or row["trait"] == "colour" else None, row["trait"] if row["trait"] != "colour" or not part else None) if x)
    return f"{name}: {' / '.join(values)}" if values else name


def markdown():
    records = {r["id"]: r for r in enrich.catalogue()}
    every = [json.loads(line) for line in enrich.DISTINCTIONS.read_text(encoding="utf-8").splitlines()]
    pairs, confused = [p for p in every if p["differs"]], [p for p in every if p.get("oftenConfused")]
    known = {i: len(l) for i, l in json.loads(enrich.KNOWN_IN.read_text(encoding="utf-8"))["species"].items()} if enrich.KNOWN_IN.exists() else {}
    family = lambda r: (r.get("taxonomy") or {}).get("family")
    out = ["# Telling look-alikes apart", "", "Made by `Tools/Identification/look_alikes.py`; don't edit it by hand. Every pair is in `Data/Identification/Enrichment/Distinctions.jsonl`.", "",
           f"{len(pairs):,} pairs of similar species have a recorded difference. A trait missing from either is never called one: the other may have it too.",
           "The search gives no pair a bonus. The same traits are compared with what a diver describes. Nobody has reviewed these.", "",
           "| Group | Species | Pairs told apart | Most often by |", "|---|---:|---:|---|"]
    detail = []
    for group, belongs in GROUPS.items():
        members = {i for i, r in records.items() if belongs(r, family(r))}
        differ = [p for p in pairs if set(p["ids"]) <= members]
        by = Counter(f"{PARTS.get(d.get('part'), d.get('part')) or ''} {d['trait']}".strip() for p in differ for d in p["differs"])
        out.append(f"| {group} | {len(members)} | {len(differ)} | {', '.join(f'{t} ({n})' for t, n in by.most_common(4)) or '–'} |")
        best = sorted(differ, key=lambda p: (-min(known.get(i, 0) for i in p["ids"]), -sum(known.get(i, 0) for i in p["ids"]), p["names"]))[:SHOWN]
        if best:
            detail += ["", f"## {group}", "", "| Pair | What differs (first / second) |", "|---|---|"]
            detail += [f"| {' / '.join(records[i]['commonName'] + ' (*' + records[i]['scientificName'] + '*)' for i in p['ids'])} | {'; '.join(difference(d) for d in p['differs'][:4])} |" for p in best]
    name = lambda i: f"{records[i]['commonName']} (*{records[i]['scientificName']}*)"
    out += ["", "## Often confused by divers", "", f"The {len(confused)} pairs in `Data/Identification/ConfusedPairs.txt`, across genera too. An agent chose them; nobody has reviewed the list. Where nothing recorded differs, that is the gap to research.", "",
            "| Pair | What differs (first / second) | Alike |", "|---|---|---|"]
    out += [f"| {' / '.join(map(name, p['ids']))} | {'; '.join(difference(d) for d in p['differs'][:5]) or '**nothing recorded for both**'} | {'; '.join(x.replace(', body', '') if x.endswith(', body') and x != 'colour, body' else x for x in p['alike'][:3]) or '–'} |" for p in confused]
    return "\n".join(out + detail) + "\n"


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--check", action="store_true")
    text = markdown()
    if parser.parse_args(arguments).check:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            raise SystemExit("LookAlikes.md is out of date. Run python3 Tools/Identification/look_alikes.py")
        return
    OUT.write_text(text, encoding="utf-8")
    print(f"{OUT.name} written")


if __name__ == "__main__":
    main()
