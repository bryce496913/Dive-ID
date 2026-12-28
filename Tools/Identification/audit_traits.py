#!/usr/bin/env python3
"""Measure what the catalogue records for identification, and rank what to add first.

    python3 Tools/Identification/audit_traits.py            # write the three reports
    python3 Tools/Identification/audit_traits.py --check    # compare them with the catalogue; write nothing

It reads the catalogue, the evidence file the search reads beside it (made by enrich.py) and the
reviewed list of search failures, and never changes them. It writes:

    Reports/Identification/TraitCoverage.json   every measure, with species IDs
    Reports/Identification/TraitCoverage.md     the same for people
    Data/Identification/EnrichmentQueue.json    species to research, most useful first

A gap means "not recorded", never "the species lacks it". Nothing here fills a gap in: see
Docs/SPECIES_ENRICHMENT.md.
"""
import argparse
import json
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CATALOGUE = REPO / "DiveID/Resources/IdentificationPacks/Global/Creatures.json"
ENRICHMENT = REPO / "DiveID/Resources/IdentificationPacks/Global/Enrichment.json"
MANIFEST = REPO / "DiveID/Resources/IdentificationPacks/Global/PackManifest.json"
FAILURES = REPO / "Data/Identification/SearchFailures.json"
OUT_JSON = REPO / "Reports/Identification/TraitCoverage.json"
OUT_MD = REPO / "Reports/Identification/TraitCoverage.md"
QUEUE = REPO / "Data/Identification/EnrichmentQueue.json"
QUEUE_LENGTH = 400

COLOURS = {"black", "white", "gray", "grey", "silver", "brown", "red", "orange", "yellow", "green", "blue", "olive",
           "pink", "purple", "violet", "gold", "golden", "tan", "cream", "maroon", "turquoise"}
# The catalogue has 11 colour terms; these are how it stores the others.
STORED_AS = {"grey": "gray", "pink": "red", "purple": "blue", "violet": "blue", "gold": "yellow", "golden": "yellow",
             "tan": "brown", "cream": "white", "maroon": "red", "turquoise": "blue"}
MARKING = re.compile(r"\b(spots?|stripes?|bars?|bands?|blotch\w*|saddles?|lines?|rings?|patch\w*|marbled|mottled|reticulat\w*|ocell\w*)\b", re.I)
PLACE = re.compile(r"\b(tail|caudal|dorsal|anal|pectoral|pelvic|fins?|head|snout|face|eyes?|cheeks?|gill\w*|operc\w*|back|belly|sides?|flanks?|body|midline|shoulder|nape|base|peduncle|shell|legs?|claws?|arms?|tentacles?)\b", re.I)
FIN = re.compile(r"\b(tail|dorsal|anal|pectoral|pelvic|fins?|lobes?|filaments?|streamers?|spines?)\b", re.I)
ANATOMY = re.compile(r"\b(spines?|snout|beak|barbels?|cirri|tentacles?|horns?|hump|crest|groove|filaments?|lobes?|streamers?|chin|teeth|lure|flaps?|bill|rostrum|claws?|keels?|scutes?|sail|whiskers?)\b", re.I)
RAY_COUNT = re.compile(r"\b\d+(\s*[\u2013-]\s*\d+)?\s+(soft rays|spines?|rays)\b", re.I)
TRUNCATED = re.compile(r"(\b(a|an|the|of|with|and|or|to|in|on|by|from)|\bmimics( a)? dead)\.?$", re.I)
DAMAGED = re.compile(r"\ufffd|Ã.|â€|&[a-z]+;|<[^>]+>|\s{2,}|\?\?")
# FishBase gives an outline and a cross-section; the importer keeps both in `bodyShapes`
# (BODY_SHAPE_I and BODY_SHAPE_II in Tools/FishBaseIntake/build.py), so these beside an
# outline are cross-sections and contradict nothing.
OUTLINES, CROSS_SECTIONS = {"torpedo", "elongated", "serpentine", "compressed", "flat"}, {"round", "oval"}
GENERIC_HABITATS = {"reef", "shallow", "deep"}
FIELDS = {
    "body_shape": "Body shape", "any_colour": "Any colour", "primary_colour": "Main colour told from the others",
    "pattern": "Any pattern", "pattern_located": "A pattern with its colour or place", "tail_colour": "Tail colour",
    "fin_characteristics": "Fin characteristics beyond ray counts", "diagnostic_anatomy": "Diagnostic anatomy", "size": "Maximum size",
    "depth": "Depth range", "behaviour": "Behaviour", "habitat": "Habitat beyond reef, shallow or deep", "distribution": "Distribution",
    "distinguishing": "A distinguishing feature in words", "similar_species": "Similar species", "alternative_names": "Alternative names",
    "life_stages": "Juvenile, male or female form", "taxonomic_family": "Family",
}
# What a diver sees first, and how much a gap in it costs.
HIGH_VALUE = {"any_colour": 4, "pattern": 2, "body_shape": 2, "pattern_located": 3, "tail_colour": 1, "distinguishing": 2}
REQUESTS = {
    "any_colour": ("primary_colour", "The main body colour, then any other colours, in that order."),
    "pattern": ("pattern", "Spots, stripes (along), bars (down) or none, with colour, number and place."),
    "pattern_located": ("pattern_location", "Where the recorded pattern is, its colour, direction and number."),
    "body_shape": ("body_shape", "Overall shape from the side."),
    "tail_colour": ("tail_colour", "Tail fin colour, and whether only its edge is coloured."),
    "distinguishing": ("distinguishing_feature", "One visible feature that separates it from its closest look-alike."),
}


def free_features(record):
    """Features written out in words; "Colours: …" lines only repeat other fields."""
    return [f for f in record["distinguishingFeatures"] if ":" not in f]


def words(record):
    return free_features(record) + [t for t in listed(record, "finAndSpineClues") + listed(record, "mouthAndHeadShape") if not RAY_COUNT.search(t)]


def listed(record, field):
    value = record.get(field)
    return [value] if isinstance(value, str) else list(value or [])


def named_colours(text):
    return {STORED_AS.get(w, w) for w in re.findall(r"[a-z]+", text.lower()) if w in COLOURS}


def coverage(record):
    text = words(record)
    depth = record.get("minimumDepthMeters") is not None or record.get("maximumDepthMeters") is not None
    return {
        "body_shape": bool(record["bodyShapes"]), "any_colour": bool(record["colors"]),
        "primary_colour": len(record["colors"]) == 1,  # the catalogue lists colours alphabetically
        "pattern": bool(record["markings"]),
        "pattern_located": any(MARKING.search(t) and (named_colours(t) or PLACE.search(t)) for t in text),
        "tail_colour": any(re.search(r"\b(tail|caudal)\b", t, re.I) and named_colours(t) for t in text),
        "fin_characteristics": bool(record.get("tailShape")) or any(FIN.search(t) for t in text),
        "diagnostic_anatomy": any(ANATOMY.search(t) for t in text), "size": record.get("maximumSizeCentimeters") is not None, "depth": depth,
        "behaviour": bool(record["behaviors"]), "habitat": bool(set(record["habitats"]) - GENERIC_HABITATS),
        "distribution": bool(record["regions"] or record["subregions"]), "distinguishing": bool(free_features(record)),
        "similar_species": bool(record["similarSpecies"]), "alternative_names": bool(record["aliases"]), "life_stages": bool(record["appearanceVariants"]),
        "taxonomic_family": bool((record.get("taxonomy") or {}).get("family")),
    }


TAILS = {"forkedTail", "crescentTail", "roundedTail", "pointedTail", "squareTail"}


def with_evidence(has, forms):
    """The same measures with what the search reads beside the record."""
    has = dict(has)
    for form in forms:
        colours, patterns = [c.split(":") for c in form.get("c", [])], [p.split(":") for p in form.get("p", [])]
        if form["form"] != "main":
            has["life_stages"] = True
        if form["form"] == "juvenile":
            continue
        has["any_colour"] |= bool(colours) or any(len(p) > 1 and p[1] for p in patterns)
        has["primary_colour"] |= any(place in ("body", "back", "side") for place, _ in colours)
        has["pattern"] |= bool(patterns)
        has["pattern_located"] |= any(any(p[1:3]) for p in patterns)
        has["tail_colour"] |= any(place in ("tail", "tail!") for place, _ in colours)
        has["fin_characteristics"] |= any(place.rstrip("!").endswith(("Fin", "fins", "tail")) for place, _ in colours)
        # Most fishes share one of five tail outlines: that alone tells nothing apart, as in the records.
        has["fin_characteristics"] |= bool(TAILS & set(form.get("f", [])))
        has["diagnostic_anatomy"] |= bool(set(form.get("f", [])) - TAILS)
        has["distinguishing"] |= bool(set(form.get("f", [])) - TAILS)
        has["body_shape"] |= bool(form.get("s"))
    has["behaviour"] |= any(form.get("b") for form in forms)
    has["habitat"] |= any(form.get("h") for form in forms)
    return has


def completeness(has):
    """complete: enough to tell it from most others. generic: nothing seen on the animal itself."""
    if not (has["any_colour"] or has["pattern"] or has["distinguishing"] or has["diagnostic_anatomy"]):
        return "generic_only"
    if has["any_colour"] and has["pattern"] and has["body_shape"] and has["size"] and (has["pattern_located"] or has["distinguishing"]):
        return "complete"
    return "partially_useful"


def contradictions(record):
    found = []
    low, high = record.get("minimumDepthMeters"), record.get("maximumDepthMeters")
    if low is not None and high is not None and low > high:
        found.append(f"Shallowest depth {low} m is deeper than the deepest, {high} m.")
    largest = record.get("maximumSizeCentimeters")
    for variant in record["appearanceVariants"]:
        size = variant.get("maximumSizeCentimeters")
        if largest and size and size > largest:
            found.append(f"The {variant['id']} form is recorded larger ({size} cm) than the species ({largest} cm).")
    recorded = set(record["colors"])
    if recorded:
        missing = sorted(set().union(*[named_colours(t) for t in free_features(record)] or [set()]) - recorded)
        if missing:
            found.append(f"Its features mention {' and '.join(missing)}, which its colours don't list.")
    return found


def damaged_text(record):
    texts = [("summary", record["summary"]), ("typicalHabitat", record["typicalHabitat"]), ("geographicRange", record["geographicRange"])]
    texts += [("distinguishingFeatures", t) for t in record["distinguishingFeatures"]] + [("finAndSpineClues", t) for t in listed(record, "finAndSpineClues")]
    texts += [("appearanceVariants", v["description"]) for v in record["appearanceVariants"]]
    return [{"field": field, "text": text} for field, text in texts if text and (DAMAGED.search(text) or TRUNCATED.search(text.strip()))]


def appearance_key(record):
    """Everything seen on the animal. Two species with the same key can't be told apart by looks."""
    return (tuple(sorted(record["colors"])), tuple(sorted(record["markings"])), tuple(sorted(record["bodyShapes"])),
            tuple(listed(record, "tailShape")), tuple(sorted(words(record))))


def group_name(record):
    taxonomy = record.get("taxonomy") or {}
    return taxonomy.get("family") or "no family recorded"


def familiarity(record):
    """How likely a diver is to meet it, from what is recorded: depth, reef, range and names. 0 to 1."""
    countries = re.search(r"Recorded from (\d+) countries", record["geographicRange"] or "")
    shallow = record.get("minimumDepthMeters") is None or record["minimumDepthMeters"] <= 30
    value = 0.35 * min(1, int(countries.group(1)) / 50 if countries else 0) + 0.25 * min(1, len(record["aliases"]) / 6)
    value += 0.2 * ("reef" in record["habitats"]) + 0.1 * shallow + 0.1 * (record["regionalOccurrence"] in ("common", "regular"))
    return round(value, 3)


def audit(catalogue, failures, pack, evidence=None):
    """Counts of the records alone, and of what the search knows: the records and the evidence."""
    evidence = evidence or {}
    alone = {r["id"]: coverage(r) for r in catalogue}
    has = {i: with_evidence(h, evidence.get(i, [])) for i, h in alone.items()}
    levels_alone = Counter(completeness(h) for h in alone.values())
    names = {r["id"]: r for r in catalogue}
    levels = {i: completeness(h) for i, h in has.items()}
    by_look = defaultdict(list)
    for record in catalogue:
        if levels[record["id"]] != "generic_only":
            by_look[(group_name(record), appearance_key(record), json.dumps(evidence.get(record["id"], []), sort_keys=True))].append(record["id"])
    same_look = sorted((ids for ids in by_look.values() if len(ids) > 1), key=lambda ids: (-len(ids), ids))
    by_summary = defaultdict(list)
    for record in catalogue:
        by_summary[record["summary"].strip().lower()].append(record["id"])
    same_summary = sorted((ids for ids in by_summary.values() if len(ids) > 1), key=lambda ids: (-len(ids), ids))
    conflicts = {r["id"]: c for r in catalogue if (c := contradictions(r))}
    damaged = {r["id"]: d for r in catalogue if (d := damaged_text(r))}
    families = defaultdict(list)
    for record in catalogue:
        families[group_name(record)].append(record["id"])
    weak = []
    for family, ids in families.items():
        useful = sum(levels[i] == "complete" for i in ids)
        if len(ids) >= 5 and useful / len(ids) < 0.25:
            weak.append({"family": family, "species": len(ids), "complete": useful, "generic_only": sum(levels[i] == "generic_only" for i in ids)})
    weak.sort(key=lambda f: (-f["generic_only"], f["family"]))
    categories = defaultdict(Counter)
    for record in catalogue:
        for category in record["categories"]:
            categories[category][levels[record["id"]]] += 1

    named_in_failures = defaultdict(list)
    for failure in failures["failures"] + failures.get("guided", []):
        for species in failure["speciesIDs"]:
            named_in_failures[species.lower()].append(failure)
    unknown = sorted(set(named_in_failures) - set(names))
    if unknown:
        raise SystemExit(f"SearchFailures.json names species the catalogue doesn't have: {unknown}")

    twins = {i: [j for j in ids if j != i] for ids in same_look for i in ids}
    queue = []
    for record in catalogue:
        species = record["id"]
        missing = [f for f in HIGH_VALUE if not has[species][f]]
        reasons, wanted = [], [{"trait": REQUESTS[f][0], "wanted": REQUESTS[f][1]} for f in missing]
        blocking = [f for f in named_in_failures.get(species, []) if f["cause"] in ("missing_data", "incorrect_data")]
        for failure in blocking:
            kind = "Guided session" if failure in failures.get("guided", []) else "Development search"
            reasons.append(f"{kind} {failure['case']} failed on its data: {failure['note']}")
            wanted += [w for w in failure.get("wanted", []) if w["trait"] not in {x["trait"] for x in wanted}]
        if species in conflicts:
            reasons += conflicts[species]
            wanted.append({"trait": "correction", "wanted": "Which of the conflicting values is right."})
        if species in damaged:
            reasons.append(f"Damaged text: {damaged[species][0]['text']}")
            wanted.append({"trait": "correction", "wanted": "The complete text from its source."})
        if species in twins:
            reasons.append(f"Its recorded appearance is identical to {len(twins[species])} other{'s' if len(twins[species]) > 1 else ''} in its family.")
        if missing:
            reasons.append("Not recorded: " + ", ".join(FIELDS[f].lower() for f in missing) + ".")
        if not reasons:
            continue
        known = familiarity(record)
        gap = sum(HIGH_VALUE[f] for f in missing) / sum(HIGH_VALUE.values())
        score = 60 * bool(blocking) + 40 * known * gap + 8 * known * (species in twins) + 6 * known * (species in conflicts) + 10 * (species in damaged)
        queue.append({"speciesID": species, "commonName": record["commonName"], "scientificName": record["scientificName"], "family": (record.get("taxonomy") or {}).get("family"),
                      "priority": round(score, 2), "familiarity": known, "completeness": levels[species], "reasons": reasons, "wantedTraits": wanted,
                      "sameRecordedAppearanceAs": twins.get(species, [])[:10]})
    queue.sort(key=lambda q: (-q["priority"], q["scientificName"]))
    waiting = len(queue)
    queue = [dict(rank=n, **q) for n, q in enumerate(queue[:QUEUE_LENGTH], 1)]

    report = {
        "schemaVersion": 1, "pack": pack, "species": len(catalogue),
        "note": "A gap means the catalogue doesn't record it, never that the species lacks it.",
        "coverage": {f: {"label": label, "species": (n := sum(h[f] for h in has.values())), "share": round(n / len(catalogue), 4), "recordsAlone": sum(h[f] for h in alone.values())} for f, label in FIELDS.items()},
        "speciesWithEvidence": len(evidence),
        "completeness": {level: sum(v == level for v in levels.values()) for level in ("complete", "partially_useful", "generic_only")},
        "completenessRecordsAlone": {level: levels_alone[level] for level in ("complete", "partially_useful", "generic_only")},
        "missingHighValue": {f: sum(not h[f] for h in has.values()) for f in HIGH_VALUE},
        "byCategory": {c: {"species": sum(v.values()), **{k: v[k] for k in ("complete", "partially_useful", "generic_only")}} for c, v in sorted(categories.items(), key=lambda x: -sum(x[1].values()))},
        "underrepresentedFamilies": weak,
        "crossSectionAmongShapes": sum(bool(OUTLINES & set(r["bodyShapes"]) and CROSS_SECTIONS & set(r["bodyShapes"])) for r in catalogue),
        "contradictory": [{"speciesID": i, "scientificName": names[i]["scientificName"], "findings": c} for i, c in sorted(conflicts.items())],
        "sameRecordedAppearance": same_look, "sameSummary": same_summary,
        "damagedText": [{"speciesID": i, "scientificName": names[i]["scientificName"], "texts": d} for i, d in sorted(damaged.items())],
        "genericOnly": sorted(i for i, level in levels.items() if level == "generic_only"),
        "searchFailures": {"cases": len(failures["failures"]), "byCause": dict(Counter(f["cause"] for f in failures["failures"]).most_common())},
        "enrichment": {"speciesWithAReason": waiting, "listed": len(queue)},
    }
    queue_file = {
        "schemaVersion": 1, "pack": pack,
        "note": "Species the search knows too little about, most useful first. Input for research, not progress. Research comes back in the format of "
                "Tools/Identification/trait-evidence.schema.json, and only a named human accepts it.",
        "priority": "60 when a development search or guided session failed on this record's data; up to 40 for missing visible traits times familiarity; up to 8 when it looks identical "
                    "to a relative on record; up to 6 for a contradiction; 10 for damaged text.",
        "speciesWithAReason": waiting, "species": queue,
    }
    return report, queue_file


def markdown(report, queue, failures):
    total = report["species"]
    out = ["# Trait coverage", "", f"What the Global catalogue ({report['pack']}, {total:,} species) records for identification, and what the search knows",
           f"with the evidence kept beside it for {report['speciesWithEvidence']:,} of them ([how](../../Docs/SPECIES_ENRICHMENT.md)). Generated by",
           "`python3 Tools/Identification/audit_traits.py`; don't edit it by hand.", "", "**A gap means \"not recorded\", never \"the species lacks it\".** The search never counts a gap against a species.",
           "", "## Coverage", "", "| Trait | Records alone | With evidence | Share |", "|---|---:|---:|---:|"]
    out += [f"| {c['label']} | {c['recordsAlone']:,} | {c['species']:,} | {c['share']:.0%} |" for c in report["coverage"].values()]
    out += ["", "\"Main colour told from the others\" counts records with one colour, and evidence that gives the body's own colour: the catalogue lists colours",
            "alphabetically and never says which is main.",
            "", "## How much the search knows", "", "| | Records alone | With evidence | |", "|---|---:|---:|---|"]
    meaning = {"complete": "Colour, pattern, shape and size, and a feature or placed pattern", "partially_useful": "Something seen on the animal, but not all of that",
               "generic_only": "Nothing seen on the animal: at most its shape, tail, size, depth, habitat and range"}
    out += [f"| {k.replace('_', ' ').capitalize()} | {report['completenessRecordsAlone'][k]:,} | {v:,} | {meaning[k]} |" for k, v in report["completeness"].items()]
    out += ["", "| Group | Species | Complete | Partly useful | Generic only |", "|---|---:|---:|---:|---:|"]
    out += [f"| {c} | {v['species']:,} | {v['complete']:,} | {v['partially_useful']:,} | {v['generic_only']:,} |" for c, v in report["byCategory"].items()]
    families = report["underrepresentedFamilies"]
    out += ["", "## Families the search knows least about", "", f"{len(families)} families of five or more species have under a quarter of their species complete. The largest gaps:", "",
            "| Family | Species | Complete | Generic only |", "|---|---:|---:|---:|"]
    out += [f"| {f['family']} | {f['species']} | {f['complete']} | {f['generic_only']} |" for f in families[:15]]
    same = report["sameRecordedAppearance"]
    out += ["", "## Problems found", "", "| Problem | Found |", "|---|---:|",
            f"| Contradictory records | {len(report['contradictory'])} |", f"| Groups of relatives whose recorded appearance is identical | {len(same)} ({sum(map(len, same)):,} species) |",
            f"| Groups with the same summary, word for word | {len(report['sameSummary'])} ({sum(map(len, report['sameSummary'])):,} species) |", f"| Records with damaged or cut-off text | {len(report['damagedText'])} |",
            "", "Contradictions are found by rule: depths in the wrong order, a form larger than its species, and a colour named in a feature but not in",
            "the colour list. Each needs a look at the source; the rule doesn't say which value is right.",
            "", f"{report['crossSectionAmongShapes']} records list a cross-section (round or oval) beside an outline (torpedo, elongated, serpentine, …) as if both were body shapes.",
            "They look contradictory and aren't; the search uses the outline.",
            "", "## Search failures by cause", "", f"The {report['searchFailures']['cases']} development descriptions the engine doesn't answer first, each read and given one main cause by Claude Code",
            "([list](../../Data/Identification/SearchFailures.json)).", "", "| Cause | Cases |", "|---|---:|"]
    out += [f"| {failures['causes'][k]} | {v} |" for k, v in report["searchFailures"]["byCause"].items()]
    out += ["", "## What to add first", "", f"{report['enrichment']['speciesWithAReason']:,} species have at least one reason to be enriched. The first {report['enrichment']['listed']} are in the",
            "[enrichment queue](../../Data/Identification/EnrichmentQueue.json); the first 20:", "", "| | Species | Wanted |", "|---:|---|---|"]
    out += [f"| {q['rank']} | {q['commonName']} (*{q['scientificName']}*) | {', '.join(w['trait'].replace('_', ' ') for w in q['wantedTraits'])} |" for q in queue["species"][:20]]
    return "\n".join(out) + "\n"


def dump(value):
    return json.dumps(value, indent=1, ensure_ascii=False) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--check", action="store_true", help="compare the files with the catalogue; write nothing")
    options = parser.parse_args()
    catalogue, failures = json.loads(CATALOGUE.read_text()), json.loads(FAILURES.read_text())
    report, queue = audit(catalogue, failures, f"global:{json.loads(MANIFEST.read_text())['packVersion']}",
                          json.loads(ENRICHMENT.read_text())["species"] if ENRICHMENT.exists() else None)
    files = {OUT_JSON: dump(report), OUT_MD: markdown(report, queue, failures), QUEUE: dump(queue)}
    if options.check:
        stale = [p.relative_to(REPO).as_posix() for p, text in files.items() if not p.exists() or p.read_text() != text]
        if stale:
            sys.exit("Out of date: " + ", ".join(stale) + ". Run python3 Tools/Identification/audit_traits.py")
        print("Up to date.")
        return
    for path, text in files.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
    print(f"{report['species']} species: {report['completeness']}; {len(report['contradictory'])} contradictory, {len(report['damagedText'])} damaged; queue {len(queue['species'])} of {queue['speciesWithAReason']}")


if __name__ == "__main__":
    main()
