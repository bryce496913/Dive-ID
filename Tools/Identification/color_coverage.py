#!/usr/bin/env python3
"""What the catalogue knows about each species' colours, part by part.

    python3 Tools/Identification/color_coverage.py [--before EARLIER_Enrichment.json]
    python3 Tools/Identification/color_coverage.py --check

Reads the species records and the evidence the app reads beside them, and writes
Reports/Identification/ColorCoverage.json and .md, and Data/Identification/ColorResearchQueue.json.

Each species has one state for each of the traits below:

- inapplicable: the animal has no such part, or has no such marking on record
- supported: a source gives it, for the usual form
- uncertain: only a photograph, a name, or a colour word that fits several ("dark") gives it
- unplaced: the colour is on record and the part isn't: "blue, yellow" for the whole animal
- conflicting: sources disagree about that part
- variant: known only for a juvenile, a sex or a phase
- unknown: it applies and nothing says. Unknown is never "no"

Nothing here is reviewed by a person: `awaitingReview` counts what rests on evidence nobody has reviewed.
"""
from __future__ import annotations

import argparse
import json
from collections import Counter, defaultdict
from pathlib import Path

import enrich

REPO = enrich.REPO
OUT = REPO / "Reports/Identification/ColorCoverage.json"
OUT_MD = OUT.with_suffix(".md")
QUEUE = REPO / "Data/Identification/ColorResearchQueue.json"
STATES = ("supported", "uncertain", "conflicting", "unplaced", "variant", "unknown", "inapplicable")
FINS = {"fins", "dorsalFin", "pectoralFin", "pelvicFin", "analFin"}
FACE = {"head", "face", "forehead", "cheek", "chin"}
# trait: (label, parts that answer it)
PARTS = {
    "head": ("Head colour", FACE), "face": ("Face colour", {"face", "cheek", "forehead"}), "mouth": ("Mouth colour", {"mouth"}), "snout": ("Snout colour", {"snout"}),
    "eye": ("Eye colour or a marking through it", {"eye"}), "back": ("Back colour", {"back"}), "belly": ("Belly colour", {"belly"}),
    "tail": ("Tail colour", {"tail"}), "tailBase": ("Tail base colour", {"tailBase"}), "dorsalFin": ("Dorsal fin colour", {"dorsalFin", "fins"}),
    "pectoralFin": ("Pectoral fin colour", {"pectoralFin", "fins"}), "pelvicFin": ("Pelvic fin colour", {"pelvicFin", "fins"}), "analFin": ("Anal fin colour", {"analFin", "fins"}),
    "fins": ("Colour of any fin", FINS), "limbs": ("Leg or claw colour", {"legs", "claws"}),
}
LABELS = {"general": "Any colour", "primary": "Body colour", "secondary": "A second body colour", "predominant": "One colour predominates", "uniform": "Whether it is one colour all over",
          **{k: v[0] for k, v in PARTS.items()}, "margin": "Fin edges or tips", "pattern": "Markings", "stripes": "Stripe colour", "bands": "Vertical bar colour", "spots": "Spot colour", "variation": "Other forms and their colours"}
# Animals with none of a fish's fins; a colour of "its tail" means nothing for them.
FINLESS_GROUPS = {"crustacean", "mollusk", "octopus", "squid", "sea cucumber", "sea urchin", "starfish", "brittle star", "sea anemone", "worm", "jellyfish", "coral", "sponge", "sea squirt", "horseshoe crab", "turtle"}


def read(entry):
    """[{part, edge, colours}] and [{kind, colours, part, orientation}] of one form."""
    colours, patterns = [], []
    for text in entry.get("c", []):
        part, names = text.split(":")
        colours.append({"part": part.rstrip("!"), "edge": part.endswith("!"), "colours": set(names.split(","))})
    for text in entry.get("p", []):
        kind, names, part, orientation, *_ = (text.split(":") + ["", "", "", ""])[:5]
        patterns.append({"kind": kind, "colours": set(filter(None, names.split(","))), "part": part, "orientation": orientation})
    return colours, patterns


def survey(record, forms, notes):
    """{trait: state} for one species."""
    usual = [f for f in forms if f["form"] in ("main", "adult")]
    others = [f for f in forms if f["form"] not in ("main", "adult")]
    colours, patterns = [], []
    for form in usual:
        c, p = read(form)
        colours += c; patterns += p
    later = [read(f) for f in others]
    isFish = not FINLESS_GROUPS & set(record["categories"])
    photo, disputed = notes["photo"], notes["disputed"]
    marked = set(record["markings"]) | {p["kind"] for p in patterns}

    def state(found, parts, applies=True, unplaced=False):
        if not applies:
            return "inapplicable"
        if disputed & parts:
            return "conflicting"
        if found:
            given = {c["part"] for c in found if "part" in c}
            onlyPhoto = given <= photo
            return "uncertain" if onlyPhoto or all(c["colours"] <= {"dark", "pale"} for c in found) else "supported"
        if any(c["part"] in parts for form in later for c in form[0]):
            return "variant"
        return "unplaced" if unplaced else "unknown"

    body = [c for c in colours if c["part"] in ("body", "side", "back") and not c["edge"]]
    whole = [c for c in colours if c["part"] == "body" and not c["edge"]] or body
    hasColour = bool(record["colors"] or colours or any(p["colours"] for p in patterns))
    out = {"general": "supported" if hasColour else "variant" if any(f[0] for f in later) else "unknown",
           "primary": state(body, {"body", "side"}, unplaced=bool(record["colors"]))}
    named = set().union(*(c["colours"] for c in whole)) if whole else set()
    out["secondary"] = "unknown" if not whole and not record["colors"] else "unplaced" if not whole else "supported" if len(named) > 1 else "inapplicable"
    out["predominant"] = ("supported" if len(named) == 1 else "uncertain") if whole else "unplaced" if len(record["colors"]) > 1 else "supported" if record["colors"] else "unknown"
    for trait, (_, parts) in PARTS.items():
        applies = isFish if trait in ("tail", "tailBase", "fins", "dorsalFin", "pectoralFin", "pelvicFin", "analFin") else not isFish and "crustacean" in record["categories"] if trait == "limbs" else True
        found = [c for c in colours if c["part"] in parts and not c["edge"]] + ([p for p in patterns if p["part"] == "eye" and p["colours"]] if trait == "eye" else [])
        out[trait] = state(found, parts, applies)
    tail, fins = [c for c in colours if c["part"] == "tail" and not c["edge"]], [c for c in colours if c["part"] in FINS and not c["edge"]]
    other = [p for p in patterns if p["colours"] - named]
    if not isFish:
        out["uniform"] = "inapplicable"
    elif whole and (other or any(c["colours"] - named for c in tail + fins)):
        out["uniform"] = "supported"  # known not to be
    else:
        out["uniform"] = "supported" if whole and tail and fins else "unknown"
    out["margin"] = state([c for c in colours if c["edge"] and c["part"] in FINS | {"tail"}], {"margin"}, isFish)
    out["pattern"] = "supported" if marked else "variant" if any(f[1] for f in later) else "unknown"
    for trait, kinds, upright in (("stripes", {"stripes"}, False), ("bands", {"stripes"}, True), ("spots", {"spots", "eyespot"}, False)):
        own = [p for p in patterns if p["kind"] in kinds and (not upright or p["orientation"] == "vertical")]
        applies = bool(own) or not upright and bool(kinds & marked)
        out[trait] = "inapplicable" if not applies else "supported" if any(p["colours"] for p in own) else "unplaced" if record["colors"] else "unknown"
    forms_known = len(others) or len(record["appearanceVariants"])
    out["variation"] = "supported" if any(f[0] or f[1] for f in later) or any(v["colors"] for v in record["appearanceVariants"]) else "unplaced" if forms_known else "unknown"
    return out


def roles(forms):
    """What each recorded colour is to the animal. The region, the edge mark, the pattern and the form say it, so no record stores it twice."""
    found = Counter()
    for form in forms:
        colours, patterns = read(form)
        body = [c for c in colours if c["part"] == "body" and not c["edge"]]
        for c in colours:
            part = c["part"]
            role = "margin" if c["edge"] else "unspecified" if part == "listed" else "tail" if part in ("tail", "tailBase") else "fin" if part in FINS else "dominant" if part == "body" and len(c["colours"]) == 1 and len(body) == 1 else "secondary" if part == "body" else "transition" if part in ("front", "rear", "back", "belly", "side") else "localized"
            found[role] += 1
            if form["form"] not in ("main", "adult"):
                found["variant-dependent"] += 1
        found["pattern"] += sum(bool(p["colours"]) for p in patterns)
        found["accent"] += sum(bool(p["colours"]) and p["kind"] in ("spots", "eyespot", "patches") and p["part"] not in ("", "body", "side") for p in patterns)
    return found


def notes(records):
    register = {r["id"]: r for r in map(json.loads, enrich.REGISTER.read_text(encoding="utf-8").splitlines())}
    out = {}
    for record in records:
        row = register.get(record["id"], {})
        added = {a.split(":")[0] for a in row.get("photo", {}).get("added", []) if ": " in a}
        out[record["id"]] = {"photo": added, "disputed": {d["region"] for d in row.get("disputed", []) if d.get("region")}, "languages": 0, "gained": bool(row.get("photo", {}).get("added"))}
    if enrich.KNOWN_IN.exists():
        for species, languages in json.loads(enrich.KNOWN_IN.read_text(encoding="utf-8"))["species"].items():
            out[species]["languages"] = len(languages)
    return out


def tables(records, evidence, known):
    states = {r["id"]: survey(r, evidence.get(r["id"], []), known[r["id"]]) for r in records}
    return states


def count(states, ids):
    return {t: {s: n for s, n in sorted(Counter(states[i][t] for i in ids).items(), key=lambda x: STATES.index(x[0]))} for t in LABELS}


def share(row):
    """Of the species it applies to, how many have it for the usual form."""
    total = sum(n for s, n in row.items() if s != "inapplicable")
    have = row.get("supported", 0) + row.get("uncertain", 0) + row.get("conflicting", 0)
    return have, total


def queue(records, states, known, evidence):
    """Which species to research next: the well known ones that look like others and lack what tells them apart."""
    pairs = Counter(i for row in map(json.loads, enrich.DISTINCTIONS.read_text(encoding="utf-8").splitlines()) for i in row["ids"] if not row["differs"])
    out = []
    for record in records:
        state = states[record["id"]]
        lacking = [t for t in ("primary", "tail", "fins", "head", "pattern", "stripes", "spots", "limbs") if state[t] in ("unknown", "unplaced", "variant")]
        disputed = [t for t in ("primary", "tail", "fins", "head") if state[t] == "conflicting"]
        weight = sum({"primary": 3, "tail": 2, "fins": 1.5, "pattern": 1.5, "limbs": 2}.get(t, 1) for t in lacking) + 2 * len(disputed)
        if not weight:
            continue
        shallow = (record["minimumDepthMeters"] or 0) <= 40
        score = weight * (1 + known[record["id"]]["languages"]) * (1.3 if pairs[record["id"]] else 1) * (1 if shallow else 0.3)
        out.append((score, {"id": record["id"], "name": record["scientificName"], "commonName": record["commonName"], "family": (record.get("taxonomy") or {}).get("family"), "lacking": lacking,
                            **({"conflicting": disputed} if disputed else {}), "languages": known[record["id"]]["languages"], "lookAlikesNotToldApart": pairs[record["id"]], "priority": round(score, 1)}))
    return [row for _, row in sorted(out, key=lambda x: (-x[0], x[1]["name"]))]


def report(before):
    records = enrich.catalogue()
    evidence = json.loads(enrich.RUNTIME.read_text(encoding="utf-8"))["species"]
    known = notes(records)
    states, ids = tables(records, evidence, known), [r["id"] for r in records]
    groups, families = defaultdict(list), defaultdict(list)
    for r in records:
        for category in r["categories"]:
            groups[category].append(r["id"])
        families[(r.get("taxonomy") or {}).get("family") or "not recorded"].append(r["id"])
    earlier = None
    if before:
        bare = {i: {**n, "photo": set()} for i, n in known.items()}
        earlier = count(tables(records, json.loads(Path(before).read_text(encoding="utf-8"))["species"], bare), ids)
    elif OUT.exists():
        earlier = json.loads(OUT.read_text(encoding="utf-8")).get("before")
    role = Counter()
    for forms in evidence.values():
        role += roles(forms)
    return {"schemaVersion": 1, "note": "Made by Tools/Identification/color_coverage.py. Don't edit. Unknown means not recorded, never \"no\". No figure here was reviewed by a person.",
            "species": len(ids), "withEvidenceBesideTheRecord": len(evidence), "traits": count(states, ids), **({"before": earlier} if earlier else {}), "roles": dict(role.most_common()),
            "groups": {g: {"species": len(i), "traits": count(states, i)} for g, i in sorted(groups.items(), key=lambda x: -len(x[1]))},
            "families": {f: {"species": len(i), **{t: "/".join(map(str, share(count(states, i)[t]))) for t in ("primary", "tail", "fins", "head", "pattern")}} for f, i in sorted(families.items(), key=lambda x: (-len(x[1]), x[0]))},
            }, queue(records, states, known, evidence)


def markdown(data):
    has = "before" in data
    line = lambda *cells: "| " + " | ".join(str(c) for c in cells) + " |"
    out = ["# What the catalogue knows about colour", "", f"All {data['species']:,} species, trait by trait. Made by `Tools/Identification/color_coverage.py`; don't edit it by hand. Figures for programs: [ColorCoverage.json](ColorCoverage.json).", "",
           "**Unknown means not recorded, never \"no\".** Uncertain means only a photograph or a word like \"dark\" gives it. Unplaced means a colour is on record without the part it belongs to. Nothing here was reviewed by a person.", "", "## Every trait", "",
           line("Trait", *(["Before"] if has else []), "Now", "Applies to", "Share", "Supported", "Uncertain", "Sources disagree", "Unplaced", "Only another form", "Unknown", "Doesn't apply"),
           "|---|" + "---:|" * (11 if has else 10)]
    for trait, label in LABELS.items():
        row = data["traits"][trait]
        have, total = share(row)
        out.append(line(label, *([f"{share(data['before'][trait])[0]:,}"] if has else []), f"{have:,}", f"{total:,}", f"{have / max(1, total):.0%}", *(f"{row.get(s, 0):,}" for s in ("supported", "uncertain", "conflicting", "unplaced", "variant", "unknown", "inapplicable"))))
    out += ["", "## What each colour is to the animal", "", "The part, the edge mark, the pattern and the form a colour is recorded with already say this, so nothing stores it a second time.", "", line("Role", "Statements"), "|---|---:|"]
    out += [line(r.capitalize(), f"{n:,}") for r, n in data["roles"].items()]
    out += ["", "## By kind of animal", "", line("Kind", "Species", "Body", "Tail", "Any fin", "Head", "Markings"), "|---|" + "---:|" * 6]
    for group, row in data["groups"].items():
        def cell(trait):
            have, total = share(row["traits"][trait])
            return f"{have / total:.0%}" if total else "–"
        out.append(line(group, f"{row['species']:,}", *(cell(t) for t in ("primary", "tail", "fins", "head", "pattern"))))
    out += ["", "## Families of 25 species or more", "", "Species with the trait, of those it applies to.", "", line("Family", "Species", "Body", "Tail", "Any fin", "Head", "Markings"), "|---|" + "---:|" * 6]
    out += [line(f, r["species"], r["primary"], r["tail"], r["fins"], r["head"], r["pattern"]) for f, r in data["families"].items() if r["species"] >= 25 and f != "not recorded"]
    return "\n".join(out) + "\n"


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--before", type=Path, help="an earlier Enrichment.json, for the Before column; kept until another is given")
    parser.add_argument("--check", action="store_true")
    options = parser.parse_args(arguments)
    data, wanted = report(options.before)
    texts = [(OUT, json.dumps(data, indent=1, ensure_ascii=False) + "\n"), (OUT_MD, markdown(data)),
             (QUEUE, json.dumps({"note": "Made by Tools/Identification/color_coverage.py: species whose colours to research next, best known and least told apart first. A list of work, not evidence.", "lacking": len(wanted), "species": wanted[:500]}, indent=1, ensure_ascii=False) + "\n")]
    if options.check:
        stale = [p.name for p, text in texts if not p.exists() or p.read_text(encoding="utf-8") != text]
        if stale:
            raise SystemExit("Out of date: " + ", ".join(stale) + ". Run python3 Tools/Identification/color_coverage.py")
        print("The colour coverage report and the research queue are up to date.")
        return
    for path, text in texts:
        path.write_text(text, encoding="utf-8")
    print(f"{data['species']} species; {len(wanted)} lack something that would tell them apart")


if __name__ == "__main__":
    main()
