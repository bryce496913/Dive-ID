#!/usr/bin/env python3
"""Stage new species beside the catalogue, prove that they fit, and take them in only when the owner says so.

    python3 Tools/Expansion/expansion.py facts        read the pinned SeaLifeBase and FishBase tables (needs pyarrow and fetch.py's tables)
    python3 Tools/Expansion/expansion.py build        make the staged records and evidence from what was written
    python3 Tools/Expansion/expansion.py build --check   fail when they are out of date
    python3 Tools/Expansion/expansion.py check        every rule a staged record must pass, against the catalogue
    python3 Tools/Expansion/expansion.py reports      the roster, source, coverage and handover tables of the pass
    python3 Tools/Expansion/expansion.py trial [DIR]  import into a separate copy, compare, take it out again
    python3 Tools/Expansion/expansion.py activate --authorized-by NAME --decision "WORDS" [--exclude ID ...]
    python3 Tools/Expansion/expansion.py deactivate

These work on set 1. `--set 2` before the command chooses another; a new batch needs a line in SETS and its own folder.

Data/GlobalMarine/Expansion<n>/
    Species.txt         what was read about each species, in our own words. The only file written by hand
    Sources.json        the page behind each source letter in Species.txt, with its revision
    SourceFacts.json    name, family, size, depth and places from the pinned tables. No prose is copied
    NameRegister.json   the name, number and family WoRMS accepts, and where each species is recorded (register.py)
    Records.json        the staged records, all drafts
    Observations.jsonl  the evidence for the search: colours by part, markings, anatomy
    Looks.json          that evidence in the app's own form, for the tests
    Activation.json     only after `activate`: whose decision, when, and of which exact records

Nothing here is in the app. `staged.activated()` is what the catalogue tools read, and it is
empty until Activation.json exists and names the hash of the records as they are now. An
activated record is still a draft: Release shows it only after the owner's batch review.
"""
import argparse
import csv
import hashlib
import json
import re
import shutil
import subprocess
import sys
import uuid
from collections import Counter
from datetime import date
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
sys.path[:0] = [str(HERE.parent / d) for d in ("FishBaseIntake", "CatalogReview", "Identification", "GlobalMarineImport")] + [str(HERE)]
import build as intake  # noqa: E402
import catalogue_validation  # noqa: E402
import distribution  # noqa: E402
import enrich  # noqa: E402
import fetch  # noqa: E402
import staged  # noqa: E402

PACK = REPO / "DiveID/Resources/IdentificationPacks/Global"
# One line for each staged set. A new batch gets a new number, and its own folder, review batch and IDs;
# what an earlier set wrote never changes.
SETS = {1: {"reports": "CC-007I.1", "batch": 22, "pass": "CC-007I", "read": "2026-12-29", "groups": ("sea anemone", "sea star", "hermit crab", "shark", "ray")},
        2: {"reports": "CC-007J", "batch": 23, "pass": "CC-007J", "read": "2026-12-30", "groups": ("nudibranch", "mantis shrimp")}}


def use(number):
    """Work on this staged set from here on."""
    global NUMBER, SET, FOLDER, SPECIES, SOURCES, FACTS, REGISTER, RECORDS, OBSERVATIONS, LOOKS, REPORTS, BATCH
    NUMBER, SET = number, SETS[number]
    FOLDER = REPO / f"Data/GlobalMarine/Expansion{number}"
    SPECIES, SOURCES, FACTS, REGISTER, RECORDS, OBSERVATIONS, LOOKS = (
        FOLDER / n for n in ("Species.txt", "Sources.json", "SourceFacts.json", "NameRegister.json", "Records.json", "Observations.jsonl", "Looks.json"))
    REPORTS = REPO / "Reports/Identification" / SET["reports"]
    BATCH = SET["batch"]  # the owner's review batch these records go to


use(1)
NAMESPACE = uuid.uuid5(uuid.NAMESPACE_URL, "https://github.com/bryce496913/Dive-ID/global-marine")  # the one intake.py uses
FIELDS = "zdcpfohbtxkvungs"
GROUPS = {"sea anemone": ("sea anemone", "sea anemone"), "sea star": ("sea star", "sea star"), "hermit crab": ("crustacean", "hermit crab"),
          "shark": ("shark", "shark"), "ray": ("ray", "ray"), "nudibranch": ("mollusk", "nudibranch"), "mantis shrimp": ("crustacean", "mantis shrimp")}
# What a species of each group must be classed as. SeaLifeBase has at least one hermit crab in a family of parasites.
CLASSED = {"sea anemone": ("Order", {"Actiniaria"}), "sea star": ("Class", {"Asteroidea"}), "hermit crab": ("Family", {"Diogenidae", "Paguridae"}),
           "shark": ("Class", {"Elasmobranchii"}), "ray": ("Class", {"Elasmobranchii"}),
           # WoRMS keeps the dorids in an order of their own. Divers and field guides call them nudibranchs all the same.
           "nudibranch": ("Order", {"Nudibranchia", "Doridida"}), "mantis shrimp": ("Order", {"Stomatopoda"})}
RECORD_COLOURS = catalogue_validation.VOCABULARY["colors"]
NEAREST = {"purple": "blue", "pink": "red", "dark": "black"}  # as in every other record; the real colour goes to the evidence
RECORD_HABITATS = catalogue_validation.VOCABULARY["habitats"]
RECORD_BEHAVIOURS = catalogue_validation.VOCABULARY["behaviors"]
MARKINGS = {"spots": "spots", "eyespot": "spots", "stripes": "stripes", "rings": "stripes", "diagonal": "stripes", "patches": "patches", "saddles": "saddles"}
SOURCE_NAMES = {"b": "SeaLifeBase or FishBase"}


class ExpansionError(ValueError):
    pass


# ---------------------------------------------------------------- what was written

def read_species(text):
    """[{name, common, aliases, group, line, z, d, ...}] of Species.txt. Strict: a mistake stops the build."""
    out, group, entry = [], None, None
    for number, raw in enumerate(text.splitlines(), 1):
        line = raw.rstrip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("== "):
            group = line[3:]
            if group not in SET["groups"]:
                raise ExpansionError(f"line {number}: no group {group!r}")
        elif line.startswith("@ "):
            parts = [p.strip() for p in line[2:].split("|")]
            if len(parts) != 3 or not group:
                raise ExpansionError(f"line {number}: a species needs a name, a common name and other names")
            entry = {"name": parts[0], "common": parts[1], "aliases": [a.strip() for a in parts[2].split(";") if a.strip()], "group": group, "line": number}
            out.append(entry)
        else:
            key, value = line[:1], line[2:].strip()
            if key not in FIELDS or line[1:2] != " " or entry is None or not value:
                raise ExpansionError(f"line {number}: {line[:40]!r} can't be read")
            if key in entry:
                raise ExpansionError(f"line {number}: {entry['name']} has two lines of {key!r}")
            entry[key] = value
    return out


def part_and_edge(where):
    return (where.rstrip("!"), where.endswith("!"))


def colours_of(entry):
    """[(part, is edge, [colours])]"""
    out = []
    for piece in filter(None, (p.strip() for p in entry.get("c", "").split(";"))):
        where, _, colours = piece.partition(":")
        out.append((*part_and_edge(where), colours.split(",")))
    return out


def patterns_of(entry):
    """[{pattern, colours, region, direction, count}]"""
    out = []
    for piece in filter(None, (p.strip() for p in entry.get("p", "").split("|"))):
        words = piece.split(":")
        kind, row = words[0], {}
        if kind == "rings":
            row = {"pattern": "stripes", "direction": "ring"}
        elif kind == "diagonal":
            row = {"pattern": "stripes", "direction": "diagonal"}
        else:
            row = {"pattern": kind}
        for word in words[1:]:
            if all(c in enrich.COLOURS for c in word.split(",")):
                row["colours"] = word.split(",")
            elif word in enrich.REGIONS:
                row["region"] = word
            elif word in enrich.DIRECTIONS:
                row["direction"] = word
            elif word.isdigit():
                row["count"] = [int(word), int(word)]
            elif word != "many":
                raise ExpansionError(f"{entry['name']}: pattern word {word!r}")
        out.append(row)
    return out


def words_of(entry, key):
    return [w.replace("_", " ") for w in entry.get(key, "").split()]


def sentences(entry, key):
    return [s.strip() for s in entry.get(key, "").split(" | ") if s.strip()]


def look_alikes(entry):
    """[(scientific name, how it differs)]"""
    out = []
    for piece in filter(None, (p.strip() for p in entry.get("k", "").split(";"))):
        name, sign, text = piece.partition(" = ")
        if not sign:
            raise ExpansionError(f"{entry['name']}: look-alike {piece!r}")
        out.append((name.strip(), text.strip()))
    return out


# ---------------------------------------------------------------- facts from the pinned tables

def species_id(entry, source):
    """The same ID every time. It rests on the source's own number, so a renamed species keeps it."""
    key = f"{source['server']}:{source['code']}" if source else f"name:{entry['name']}"
    return str(uuid.uuid5(NAMESPACE, f"expansion-{NUMBER}:{key}"))


def source_of(name, sources):
    page = sources["species"][name]
    return page.get("b") or page.get("taxonomy")


def read_facts(entries, sources, cache):
    manifest = fetch.load_manifest()
    wanted = {(s["server"], int(s["code"])) for e in entries if (s := source_of(e["name"], sources))}
    places = distribution.stage(manifest, cache, True, wanted)
    tables = intake.load_sources(manifest, cache, True, wanted, places)
    out = {}
    for (server, code), src in sorted(tables.items()):
        row = src["species"]
        out[f"{server}:{code}"] = {
            "release": src["release"], "reference": src["main_ref"],
            "species": {k: row.get(k) for k in ("Author", "Length", "LTypeMaxM", "DepthRangeShallow", "DepthRangeDeep", "DemersPelag", "Dangerous")},
            "family": {k: (src["family"] or {}).get(k) for k in ("Family", "Order", "Class", "CommonName")},
            "englishNames": src["english_names"], "distribution": src["distribution"]}
    return {"note": "Read by Tools/Expansion/expansion.py facts from the pinned tables. Names, numbers and codes only.", "source": distribution.source_of(manifest),
            "faoAreaNames": places["faoAreaNames"], "countries": places["countries"], "species": out}


# ---------------------------------------------------------------- records

def nearest(colours):
    return [c if c in RECORD_COLOURS else NEAREST[c] for c in colours]


def size_of(entry):
    if "z" not in entry:
        return None, None, None
    words = entry["z"].split()
    return float(words[0]), words[1], float(words[2]) if len(words) > 2 else None


def usual_first(rows, limit=4):
    return list(dict.fromkeys(rows))[:limit]


def data_sources(entry, source, facts, sources):
    page, used = sources["species"][entry["name"]], []
    read = sources["retrieved"] + "T00:00:00Z"
    seen = ["colors", "markings", "habitats", "behaviors", "distinguishingFeatures"]
    if source:
        name, url = intake.SOURCES[source["server"]]
        fields = ["taxonomy", "regions", "subregions", "geographicRange", "measurements", "maximumSizeCentimeters", "minimumDepthMeters", "maximumDepthMeters"]
        used.append({"stableSourceID": f"{name}:SpecCode:{source['code']}", "sourceName": f"{name} ({facts['release']})", "sourceURL": url.format(source["code"]),
                     "citationReference": facts["reference"], "reviewedFields": fields, "accessedDate": intake.ACCESSED, "sourceLicense": intake.LICENSE, "sourceFields": []})
    for key in entry["s"].split():
        if key == "b":
            continue
        p = page[key]
        title = p.get("title")
        used.append({"stableSourceID": f"{p['name']}:{title or entry['name']}" + (f"@{p['revision']}" if p.get("revision") else ""), "sourceName": p["name"], "sourceURL": p["url"],
                     "citationReference": title, "reviewedFields": seen, "accessedDate": read, "sourceLicense": p["license"] if p["license"].startswith("CC") else None, "sourceFields": []})
    return used


PLACES = (("lagoon", "lagoons"), ("seagrass", "seagrass beds"), ("mangrove", "mangroves"), ("sand", "sand"), ("mud", "mud"), ("rubble", "rubble"), ("wall", "drop-offs and caves"), ("wreck", "wrecks"))


def places_text(habitats, shallow, deep):
    """The catalogue has no word for rock in its habitats, and "reef" alone would read as coral."""
    first = "reefs and rock" if {"rock", "reef"} <= set(habitats) else "rock" if "rock" in habitats else "reefs" if "reef" in habitats else None
    parts = ([first] if first else []) + [text for key, text in PLACES if key in habitats]
    text = "; ".join(([intake.and_list(parts)] if parts else []) + ([f"{intake.number(shallow)}–{intake.number(deep)} m"] if shallow is not None and deep is not None else []))
    return text[:1].upper() + text[1:] + "." if text else "Not recorded in the sources read."


POLAR = {18, 48, 58, 88}  # the register's counts are not split into these


def places_from_register(areas, listed):
    """(areas, added, dropped): the source's FAO areas, put right by where the species is recorded.

    The tables list places by the papers they read, so they miss much: the blue-band hermit crab had
    no California. An area with a clear share of the records is added. An ocean without a single one
    of many records is dropped. A few cells prove nothing: a wrong name, an aquarium, a slip."""
    cells = {int(a): n for a, n in listed["faoCells"].items() if int(a) in intake.MARINE_FAO_AREAS}
    total = listed["cells"]
    added = [a for a, n in cells.items() if a not in areas and n >= 8 and n / total >= 0.05]
    seen = {distribution.OCEAN_BASINS[a] for a in cells}
    dropped = [a for a in areas if a not in POLAR and total >= 50 and distribution.OCEAN_BASINS[a] not in seen]
    return sorted({*areas, *added} - set(dropped)), sorted(added), sorted(dropped)


def make_record(entry, facts_file, sources, ids, register):
    """One draft record in the catalogue's own shape. What no source gave stays empty."""
    category, noun = GROUPS[entry["group"]]
    source = source_of(entry["name"], sources)
    facts = facts_file["species"][f"{source['server']}:{source['code']}"] if source else None
    if facts:
        family = facts["family"]
        areas = [a["code"] for a in facts["distribution"]["faoAreas"] if a["counts"] and a["code"] in intake.MARINE_FAO_AREAS]
        countries = [facts_file["countries"].get(c["code"], {}).get("name", "") for c in facts["distribution"]["countries"] if c["counts"]]
        basins, authority = facts["distribution"]["oceanBasins"], facts["species"]["Author"]
        listed = facts["species"]
        depth = (listed["DepthRangeShallow"], listed["DepthRangeDeep"])
        if None in depth or not 0 <= depth[0] <= depth[1]:
            depth = (None, None)
    else:
        codes, *rest = [p.strip() for p in entry["g"].split("|")]
        family = dict(zip(("Family", "Order", "Class"), rest[:3]))
        areas, countries, authority, depth = [int(c) for c in codes.split(",")], [], rest[3], (None, None)
        basins = sorted({distribution.OCEAN_BASINS[a] for a in areas})
    if facts and "g" in entry:  # the table names no place for it, a page does
        codes, *rest = [p.strip() for p in entry["g"].split("|")]
        areas = [int(c) for c in codes.split(",")]
        if rest:  # and puts it in a family it can't belong to
            family, authority = dict(zip(("Family", "Order", "Class"), rest[:3])), rest[3]
        basins = sorted({distribution.OCEAN_BASINS[a] for a in areas})
    listed = register["species"][entry["name"]]
    areas, added, dropped = places_from_register(areas, listed)
    basins = sorted({distribution.OCEAN_BASINS[a] for a in areas})
    family_note = None
    if category not in ("shark", "ray") and family["Family"] != listed["family"]:  # fish follow FishBase, as in the whole catalogue
        family_note, family = f"WoRMS puts it in {listed['family']}, the source table in {family['Family']}.", {**family, "Family": listed["family"], "CommonName": None}
    if "order" in listed:  # sets after the first take the order from the register too
        family = {**family, "Order": listed["order"]}
    if "d" in entry:
        depth = tuple(float(v) for v in entry["d"].split())
    shallow, deep = (round(float(v), 2) if v is not None else None for v in depth)
    size, kind, usual = size_of(entry)
    colours, patterns = colours_of(entry), patterns_of(entry)
    main = [c for part, edge, cs in colours if part == "body" and not edge for c in cs]
    habitats = {h for h in words_of(entry, "h") if h in RECORD_HABITATS}
    if shallow is not None and shallow >= 30:
        habitats.add("deep")
    elif shallow is not None and shallow <= 10:
        habitats.add("shallow")
    behaviours = sorted({b for b in words_of(entry, "b") if b in RECORD_BEHAVIOURS})
    markings = {MARKINGS[p] for p in (r["pattern"] for r in patterns) if p in MARKINGS}
    features = words_of(entry, "f")
    if "longSpines" in features:
        markings.add("spines")
    if "barbels" in features:
        markings.add("barbels")
    names = {i: facts_file["faoAreaNames"].get(str(i)) or intake_fao_name(facts_file, i) for i in areas}
    where = intake.basins_phrase(basins)
    genus = entry["name"].split()[0]
    similar = [{"speciesID": ids[n], "distinguishingText": f"{n}: {t}." } for n, t in look_alikes(entry) if n in ids]
    notes = [f"Staged in {SET['pass']} from the sources listed. Written and checked by an agent against those pages; no person has reviewed it."]
    notes += [f"Uncertain: {entry['u']}"] if "u" in entry else []
    notes += [f"Differs from the source table: {entry['n']}"] if "n" in entry else []
    notes += [f"Family: {family_note}"] if family_note else []
    area_names = lambda codes: ", ".join(intake.readable_fao(facts_file["faoAreaNames"].get(str(c)) or intake_fao_name(facts_file, c)) for c in codes)
    notes += [f"Places added from the records of OBIS and GBIF: {area_names(added)}."] if added else []
    notes += [f"Places left out because no record lies there: {area_names(dropped)}."] if dropped else []
    text = sentences(entry, "t") + (["Active at night."] if "night" in words_of(entry, "b") else []) + ([f"Varies: {entry['v']}"] if "v" in entry else [])
    listed_as = [source["accepted"]] if source and source["accepted"] != entry["name"] else []
    return {
        "id": ids[entry["name"]], "commonName": entry["common"], "scientificName": entry["name"], "aliases": entry["aliases"] + [a for a in listed_as if a not in entry["aliases"]],
        "categories": [category], "colors": sorted(set(nearest(main))), "markings": sorted(markings),
        "bodyShapes": ["disk"] if category == "ray" else [], "habitats": sorted(habitats), "regions": intake.regions_for(areas, countries), "behaviors": behaviours, "keywords": [],
        "minimumSizeCentimeters": None, "maximumSizeCentimeters": size, "minimumDepthMeters": shallow, "maximumDepthMeters": deep,
        "summary": intake.summary_text(noun, "", family["Family"], (family.get("CommonName") or "").strip().lower(), where, size, kind, shallow, deep),
        "distinguishingFeatures": text, "typicalHabitat": places_text(words_of(entry, "h"), shallow, deep),
        "geographicRange": intake.distribution_text(where, [names[i] for i in areas], len([c for c in countries if c])),
        "cautions": [entry["x"]] if "x" in entry else [intake.HAZARDS[h] for h in [((facts or {}).get("species") or {}).get("Dangerous") or ""] if h in intake.HAZARDS],
        "imageAssetName": None, "regionalOccurrence": "unknown", "regionalOccurrenceNotes": None, "subregions": [intake.readable_fao(names[i]) for i in areas],
        "appearanceVariants": [], "similarSpecies": similar, "bundledImage": None, "dataSources": data_sources(entry, source, facts, sources) + [register_source(listed, register["source"])],
        "review": {"status": "draft", "reviewerNotes": " ".join(notes), "reviewDate": None, "verifiedBy": None},
        "taxonomy": {"wormsAphiaID": listed["aphiaID"], "scientificNameAuthority": authority, "taxonomicClass": family["Class"], "order": family["Order"], "family": family["Family"],
                     "genus": genus, "acceptedScientificName": entry["name"], "sourceScientificName": source["accepted"] if source else entry["name"]},
        "measurements": {"typicalObservedMinimumCentimeters": None, "typicalObservedMaximumCentimeters": usual, "maximumRecordedCentimeters": size, "type": kind} if size else None,
        "tailShape": None, "mouthAndHeadShape": [], "finAndSpineClues": []}


def register_source(listed, source):
    return {"stableSourceID": f"WoRMS:AphiaID:{listed['aphiaID']}", "sourceName": "World Register of Marine Species, in the OBIS and GBIF species grids", "sourceURL": source["url"],
            "citationReference": f"Release of {source['release']}", "reviewedFields": ["scientificName", "taxonomy", "regions", "subregions", "geographicRange"],
            "accessedDate": source["accessedDate"] + "T00:00:00Z", "sourceLicense": "CC BY-NC 4.0", "sourceFields": []}


def intake_fao_name(facts_file, code):
    """The FAO name of an area no other staged species lives in."""
    names = json.loads((REPO / "Data/GlobalMarine/FishBase/Distribution.json").read_text())["payload"]["faoAreaNames"]
    return names[str(code)]


def make_observations(entry, record):
    """The evidence rows `enrich.py` reads: what each part looks like."""
    evidence = [{"field": f"Species.txt, {entry['name']}", "sources": entry["s"].split()}]
    base = {"form": "main", "basis": "researched", "evidence": evidence}
    rows = []
    for part, edge, colours in colours_of(entry):
        if part == "body" and edge:  # the spines or bumps that stand out from the body
            rows.append({**base, "kind": "pattern", "pattern": "marks", "colours": colours, "region": "body"})
        else:
            rows.append({**base, "kind": "colour", "colours": colours, "region": part, **({"edge": True} if edge else {})})
    rows += [{**base, "kind": "pattern", **row} for row in patterns_of(entry)]
    rows += [{**base, "kind": "feature", "value": f} for f in words_of(entry, "f")]
    rows += [{**base, "kind": "shape", "value": o} for o in words_of(entry, "o")]
    rows += [{**base, "kind": "habitat", "value": h} for h in words_of(entry, "h") if h not in record["habitats"]]
    rows += [{**base, "kind": "behaviour", "value": b} for b in words_of(entry, "b") if b not in record["behaviors"] and b != "night"]
    return {"id": record["id"], "name": record["scientificName"], "source": f"{FOLDER.name}/Species.txt", "read": SET["read"], "batch": f"expansion-{NUMBER}", "observations": rows}


def assemble():
    entries, sources, facts = read_species(SPECIES.read_text(encoding="utf-8")), json.loads(SOURCES.read_text()), json.loads(FACTS.read_text())
    register = json.loads(REGISTER.read_text())
    catalogue = json.loads((PACK / "Creatures.json").read_text())
    ids = {r["scientificName"]: r["id"] for r in catalogue}
    mine = {e["name"]: species_id(e, source_of(e["name"], sources)) for e in entries}
    records = [make_record(e, facts, sources, {**ids, **mine}, register) for e in entries]
    return entries, records, [make_observations(e, r) for e, r in zip(entries, records)]


def records_text(records):
    return "[\n" + ",\n".join(json.dumps(r, ensure_ascii=False) for r in records) + "\n]\n"


def outputs():
    _, records, rows = assemble()
    looks = {r["id"]: enrich.runtime_forms(enrich.resolve(enrich.merged(json.loads(json.dumps(o["observations"]))))[0], r) for r, o in zip(records, rows)}
    text = enrich.app_text({"schemaVersion": enrich.RUNTIME_SCHEMA, "note": "What the search would read of the staged species. For tests; never in the app.", "species": looks})
    return [(LOOKS, text), (RECORDS, records_text(records)), (OBSERVATIONS, "".join(json.dumps(r, ensure_ascii=False) + "\n" for r in rows))]


# ---------------------------------------------------------------- rules

def normal(name):
    return re.sub(r"[^a-z0-9 ]", "", " ".join(str(name).lower().replace("-", " ").replace("grey", "gray").split()))


def epithet_key(name):
    """A spelling that ignores the endings names differ by: linckii and lincki, cavernata and cavernatum."""
    genus, *rest = name.lower().split()
    return genus + " " + re.sub(r"(ii|i|us|um|a|ae|e|is|os|on)$", "", rest[0] if rest else "")


def problems(entries, records, rows, catalogue):
    """[(species, rule, what is wrong)]. Empty means every staged record may be offered to the owner."""
    found = []
    say = lambda name, rule, text: found.append((name, rule, text))
    before = [r for r in catalogue if (r["id"], r["scientificName"]) not in {(x["id"], x["scientificName"]) for x in records}]  # an activated set is not its own duplicate
    taken_ids = {r["id"] for r in before}
    scientific = {normal(r["scientificName"]): r for r in before}
    spelling = {epithet_key(r["scientificName"]): r for r in before}
    synonyms = {normal(a): r for r in before for a in r["aliases"]}
    common = {normal(r["commonName"]): r for r in before}
    numbers = {s["stableSourceID"]: r for r in before for s in r["dataSources"]}
    known = {r["scientificName"] for r in catalogue} | {r["scientificName"] for r in records}
    for field in ("id", "scientificName", "commonName"):
        for value, n in Counter(normal(r[field]) if field != "id" else r[field] for r in records).items():
            if n > 1:
                say(value, "duplicate", f"{n} staged records have this {field}")
    for value, n in Counter(epithet_key(r["scientificName"]) for r in records).items():
        if n > 1:
            say(value, "duplicate", "two staged names differ only in their ending")
    names = {normal(x): r["scientificName"] for r in records for x in (r["commonName"], r["scientificName"])}
    for entry, record, row in zip(entries, records, rows):
        name = record["scientificName"]
        if record["id"] in taken_ids:
            say(name, "identity", "its ID is already in the catalogue")
        if normal(name) in scientific or epithet_key(name) in spelling or normal(name) in synonyms:
            say(name, "duplicate", "the catalogue already has this species, spelling or synonym")
        for alias in record["aliases"]:
            if normal(alias) in synonyms:
                say(name, "common name", f"its other name {alias!r} is another name of {synonyms[normal(alias)]['scientificName']}")
            if normal(alias) in scientific:
                say(name, "duplicate", f"{alias} is a species in the catalogue")
            if normal(alias) in common or names.get(normal(alias), name) != name:
                say(name, "common name", f"its other name {alias!r} is another species' name")
        if normal(record["commonName"]) in common or normal(record["commonName"]) in synonyms:
            say(name, "common name", f"{record['commonName']!r} already names {(common.get(normal(record['commonName'])) or synonyms.get(normal(record['commonName'])))['scientificName']}")
        for source in record["dataSources"]:
            if source["stableSourceID"] in numbers:
                say(name, "duplicate", f"{source['stableSourceID']} is {numbers[source['stableSourceID']]['scientificName']}")
        try:
            catalogue_validation.validate_record(record)
        except Exception as error:  # the validator raises one error with every fault
            say(name, "schema", str(error)[:200])
        for flag in catalogue_validation.risk_flags(record):
            if flag != "no_english_common_name":
                say(name, "risk", flag)
        for observation in row["observations"]:
            for fault in enrich.row_errors(observation, record):
                say(name, "evidence", fault)
        rank, allowed = CLASSED[entry["group"]]
        if record["taxonomy"][{"Order": "order", "Class": "taxonomicClass", "Family": "family"}[rank]] not in allowed:
            say(name, "taxonomy", f"its {rank.lower()} isn't one of a {entry['group']}")
        shapes = [f for f in ("fiveArms", "manyArms") if f in words_of(entry, "f")]
        if entry["group"] == "sea star" and not shapes and "cushion" not in words_of(entry, "f"):
            say(name, "contradiction", "a sea star needs its number of arms, or to be a cushion")
        for pair in (("fiveArms", "manyArms"), ("longArms", "shortArms"), ("longTentacles", "shortTentacles"), ("smoothSkin", "longSpines"), ("gillPlume", "cerata"), ("clubs", "spears"), ("smoothSkin", "bumpySkin")):
            if set(pair) <= set(words_of(entry, "f")):
                say(name, "contradiction", f"it has both {pair[0]} and {pair[1]}")
        if record["bundledImage"] or record["imageAssetName"]:
            say(name, "image", "no record has an image")
        if record["review"]["status"] != "draft":
            say(name, "review", "a staged record is a draft")
        shallow, deep = record["minimumDepthMeters"], record["maximumDepthMeters"]
        if (shallow is None) != (deep is None) or (deep is not None and not 0 <= shallow <= deep <= 11000):
            say(name, "range", f"its depths {shallow} to {deep} m make no sense")
        size, kind, usual = size_of(entry)
        if size is not None and not 0 < size <= 2000:
            say(name, "range", f"{size} cm is no size")
        if size and kind == "totalLength" and entry["group"] in ("sea star", "sea anemone", "hermit crab"):
            say(name, "measurement", f"{kind} doesn't fit its group")
        if usual and usual > size:
            say(name, "measurement", "its usual size is above its largest")
        if not evidence_enough(entry):
            say(name, "evidence", "too little to tell it apart: a colour or marking, a feature of its body and a sentence are needed")
        for other, _ in look_alikes(entry):
            if other == name:
                say(name, "look-alike", "it is compared with itself")
        if not record["dataSources"] or not record["subregions"]:
            say(name, "source", "it needs a source and a place")
    return found


def evidence_enough(entry):
    """What a species needs before the search may be sure of it."""
    return bool("t" in entry and (colours_of(entry) or patterns_of(entry)) and (words_of(entry, "f") or len(patterns_of(entry)) > 0))


def unresolved_look_alikes(entries, catalogue):
    known = {r["scientificName"] for r in catalogue} | {e["name"] for e in entries}
    return [(e["name"], n) for e in entries for n, _ in look_alikes(e) if n not in known]


# ---------------------------------------------------------------- commands

def cmd_facts(options):
    entries, sources = read_species(SPECIES.read_text(encoding="utf-8")), json.loads(SOURCES.read_text())
    facts = read_facts(entries, sources, options.cache)
    head = {k: v for k, v in facts.items() if k != "species"}
    body = ",\n".join(f"{json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}" for k, v in facts["species"].items())
    FACTS.write_text(json.dumps(head, ensure_ascii=False)[:-1] + ', "species": {\n' + body + "\n}}\n", encoding="utf-8")
    print(f"{len(facts['species'])} species read from the pinned tables")


def cmd_build(options):
    stale = []
    for path, text in outputs():
        if path.exists() and path.read_text(encoding="utf-8") == text:
            continue
        stale.append(path.name)
        if not options.check:
            path.write_text(text, encoding="utf-8")
    if options.check and stale:
        raise SystemExit(f"Out of date: {', '.join(stale)}. Run python3 Tools/Expansion/expansion.py build")
    print("up to date" if not stale else f"wrote {', '.join(stale)}")


def cmd_check(options):
    entries, records, rows = assemble()
    catalogue = json.loads((PACK / "Creatures.json").read_text())
    found = problems(entries, records, rows, catalogue)
    for item in found:
        print(" | ".join(item))
    for name, other in unresolved_look_alikes(entries, catalogue):
        print(f"note: {name} is compared with {other}, which is in neither the catalogue nor this set; the comparison is left out")
    print(f"{len(records)} staged records: {dict(Counter(e['group'] for e in entries))}; {len(found)} problems")
    if found:
        raise SystemExit(1)


def cmd_activate(options):
    _, records, rows = assemble()
    text = records_text(records)
    if not RECORDS.exists() or RECORDS.read_text(encoding="utf-8") != text:
        raise SystemExit("The staged records are out of date. Run build and read them again first.")
    unknown = set(options.exclude) - {r["id"] for r in records}
    if unknown:
        raise SystemExit(f"not staged: {', '.join(sorted(unknown))}")
    (FOLDER / staged.ACTIVATION).write_text(json.dumps({
        "authorizedBy": options.authorized_by, "date": options.date or date.today().isoformat(), "decision": options.decision, "batch": BATCH,
        "recordsSHA256": hashlib.sha256(text.encode()).hexdigest(), "exclude": sorted(options.exclude)}, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{len(records) - len(options.exclude)} species will be in the catalogue when it is published. They are drafts until batch {BATCH} is reviewed.")


def cmd_deactivate(options):
    (FOLDER / staged.ACTIVATION).unlink(missing_ok=True)
    print("No staged species are active. Publish again to take them out of the catalogue.")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--set", type=int, default=1, choices=sorted(SETS), help="which staged set (default 1)")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("facts").add_argument("--cache", default=fetch.DEFAULT_CACHE)
    commands.add_parser("build").add_argument("--check", action="store_true")
    commands.add_parser("check")
    commands.add_parser("deactivate")
    activate = commands.add_parser("activate")
    activate.add_argument("--authorized-by", required=True)
    activate.add_argument("--decision", required=True)
    activate.add_argument("--date")
    activate.add_argument("--exclude", nargs="*", default=[])
    commands.add_parser("reports")
    trial = commands.add_parser("trial")
    trial.add_argument("folder", nargs="?", type=Path)
    options = parser.parse_args(argv)
    use(options.set)
    if options.command == "reports":
        if options.set > 1:
            # Run as a script this module has two copies; the reports read the one imported by name.
            import expansion
            expansion.use(NUMBER)
            import rosters
            return rosters.write()
        import reports
        return reports.write()
    if options.command == "trial":
        import trial as runner
        return runner.run(options.folder, options.set)
    return globals()[f"cmd_{options.command}"](options)


if __name__ == "__main__":
    sys.exit(main())
