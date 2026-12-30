#!/usr/bin/env python3
"""Add to what the search knows about how each species looks, from sources, with the evidence kept.

    python3 Tools/Identification/enrich.py mine [selection]     read the pinned FishBase tables (needs pyarrow and fetch.py's tables)
    python3 Tools/Identification/enrich.py articles [selection]  read the Wikipedia articles that wikipedia.py kept
    python3 Tools/Identification/enrich.py build                 make the app's file and the register from the evidence
    python3 Tools/Identification/enrich.py build --check         fail when they are out of date
    python3 Tools/Identification/enrich.py validate              check the evidence, the app's file and the register
    python3 Tools/Identification/enrich.py status [selection]    what is known, missing and disputed
    python3 Tools/Identification/enrich.py show SPECIES          one species: record, evidence, what the search gets
    python3 Tools/Identification/enrich.py photos --date DAY     the readings of photographs in Data/Identification/PhotoReadings.txt
    python3 Tools/Identification/enrich.py languages --date DAY  in how many Wikipedias each species has an article (needs wikipedia.py for all five)
    python3 Tools/Identification/enrich.py integrate FILE        let the build use a researched file

Selection: --species ID|NAME  --family NAME  --group CATEGORY  --missing TRAIT  --batch NAME  --limit N

    Data/Identification/Enrichment/SourceObservations.jsonl   evidence read from FishBase and SeaLifeBase
    Data/Identification/Enrichment/ArticleObservations.jsonl  evidence read from Wikipedia
    Data/Identification/Research/<speciesID>.json             evidence researched by hand or by Codex
    Data/Identification/Enrichment/IntegratedResearch.json    which researched files the search may use
    Data/Identification/Enrichment/Register.jsonl             one line per species: done, missing, disputed
    Data/Identification/Enrichment/Distinctions.jsonl         what tells look-alikes of one genus apart
    DiveID/Resources/IdentificationPacks/Global/Enrichment.json   what the app reads

No species record changes. `mine` skips species already read by the same reader, so a stopped
run continues where it was. Docs/SPECIES_ENRICHMENT.md explains the rules.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
import re
import sys
import urllib.parse
from collections import Counter, defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
sys.path[:0] = [str(HERE), str(HERE.parent / "FishBaseIntake")]
import audit_traits  # noqa: E402
import describe  # noqa: E402
import gloss  # noqa: E402
import idkeys  # noqa: E402
import trait_evidence  # noqa: E402
import verification  # noqa: E402
sys.path.append(str(HERE.parent / "Expansion"))
import staged  # noqa: E402

CATALOGUE = REPO / "DiveID/Resources/IdentificationPacks/Global/Creatures.json"
RUNTIME = REPO / "DiveID/Resources/IdentificationPacks/Global/Enrichment.json"
FOLDER = REPO / "Data/Identification/Enrichment"
OBSERVATIONS = FOLDER / "SourceObservations.jsonl"
ARTICLES = FOLDER / "ArticleObservations.jsonl"
KEYS = FOLDER / "KeyObservations.jsonl"
KEY_TITLES = FOLDER / "IdentificationKeys.json"
TRANSLATED = FOLDER / "TranslatedObservations.jsonl"
PHOTO_READINGS = REPO / "Data/Identification/PhotoReadings.txt"
KNOWN_IN = FOLDER / "Languages.json"
PHOTOS = FOLDER / "PhotoObservations.jsonl"
PHOTO_ARCHIVE = REPO / "archive/legacy-species-images"
LANGUAGES = {"de": "German", "fr": "French", "es": "Spanish", "it": "Italian"}
INTEGRATED = FOLDER / "IntegratedResearch.json"
REGISTER = FOLDER / "Register.jsonl"
DISTINCTIONS = FOLDER / "Distinctions.jsonl"
CONFUSED = REPO / "Data/Identification/ConfusedPairs.txt"
RESEARCH = REPO / "Data/Identification/Research"
READER = 5  # raise when describe.py reads the same text differently
# Reader 4 drops places and habits a text denies or says of others ("absent from seagrass", "sand paper").
# Reader 5 keeps "ventral part of the body" and "yellow iris, blotched" to that part, and reads on over a line break.
# The Wikipedia texts (21 GB to fetch) were not read again: what reader 3 found in them stands.
STILL_GOOD = {3, READER}
RUNTIME_SCHEMA = 1

COLOURS = {"black", "blue", "brown", "gray", "green", "olive", "orange", "red", "silver", "white", "yellow", "pink", "purple", "dark"}
REGIONS = {"body", "head", "face", "eye", "mouth", "snout", "forehead", "chin", "cheek", "gill", "back", "belly", "side", "front", "rear", "dorsalFin", "pectoralFin",
           "pelvicFin", "analFin", "fins", "tail", "tailBase", "claws", "legs", "antennae", "arms", "mantleEdge", "disc", "column", "rhinophores", "gillPlume", "cerata"}
FIN_REGIONS = {"dorsalFin", "pectoralFin", "pelvicFin", "analFin", "fins", "tail"}
KINDS = {"stripes", "spots", "eyespot", "patches", "saddles", "net", "marks"}
DIRECTIONS = {"vertical", "horizontal", "diagonal", "ring"}
FORMS = {"main", "juvenile", "male", "female", "initialPhase", "terminalPhase"}
ADULT = FORMS - {"juvenile"}  # a parrotfish is described by its phases, and those are what a diver sees
# The eight records of the first Caribbean catalogue cite other sources; these are their entries,
# found by accepted name in the pinned tables.
FIRST_RECORDS = {
    "00000000-0000-0000-0000-000000000003": ("fb", 944),  # Acanthurus coeruleus
    "00000000-0000-0000-0000-000000000010": ("fb", 1250),  # Aetobatus narinari
    "fc213eff-6ba6-53ab-b288-f6e654299e68": ("fb", 3609),  # Holacanthus ciliaris
    "eff286cc-2c87-5393-b00d-e158fd48e3aa": ("fb", 1118),  # Pomacanthus paru
    "00000000-0000-0000-0000-000000000006": ("fb", 5195),  # Pterois volitans
    "00000000-0000-0000-0000-000000000005": ("fb", 1161),  # Sparisoma viride
    "00000000-0000-0000-0000-000000000008": ("fb", 1235),  # Sphyraena barracuda
    "00000000-0000-0000-0000-000000000009": ("slb", 67018),  # Chelonia mydas
}
SHAPES = {"serpentine", "elongated", "torpedo", "compressed", "round", "flat", "boxy", "leaflike", "lumpy"}
FEATURES = {name for name, _ in describe.FEATURES} | {"beak", "longSpines", "bigTeeth", "shell", "flippers", "wings", "claws", "antennae", "arms", "ridges", "sucker", "legs", "smallMouth", "bigMouth",
            "forkedTail", "crescentTail", "roundedTail", "pointedTail", "squareTail", "tallDorsal", "smallSecondDorsal", "hammerHead", "saw", "pointedHead", "stinger", "frill", "cheekSpine", "inflates", "upturnedMouth", "eyesOneSide",
            # CC-007I: sea stars, sea anemones and hermit crabs.
            "fiveArms", "manyArms", "longArms", "shortArms", "cushion", "smoothSkin", "longTentacles", "shortTentacles", "bubbleTips", "carpet", "feathery", "hostsFish", "hostsShrimp",
            "borrowedShell", "oneBigClaw", "hairy", "carriesAnemone",
            # CC-007J: nudibranchs and mantis shrimps.
            "gillPlume", "cerata", "clubs", "spears", "transparent"}
HABITATS = {value for kind, value, _ in describe.LIVES if kind == "habitat"} | {"reef", "deep", "shallow"}
BEHAVIOURS = {value for kind, value, _ in describe.LIVES if kind == "behaviour"} | {"swaying", "attacking", "flying", "hunting", "clinging", "swimming", "feeding"}
FAMILIES = [{"red", "orange", "pink"}, {"brown", "olive", "dark", "black"}, {"gray", "silver", "white"}, {"blue", "green", "purple"}, {"yellow", "orange", "brown"}, {"gray", "dark", "brown", "olive"},
            {"pink", "purple", "red"}, {"brown", "red"}, {"green", "olive", "yellow"}, {"blue", "gray", "silver"}, {"blue", "black", "dark"}, {"dark", "gray", "blue", "purple"}, {"white", "yellow"}]
# A part a species can't have. Finding one means the text was misread or damaged.
MISSING_PARTS = {"sea urchin": FIN_REGIONS | {"tail", "tailBase", "snout", "forehead", "gill", "cheek"}, "sea star": FIN_REGIONS | {"tail", "tailBase", "snout", "head", "gill"},
                 "sea anemone": FIN_REGIONS | {"tail", "tailBase", "snout", "head", "gill"},
                 "sea cucumber": FIN_REGIONS | {"tail", "tailBase", "gill", "cheek"}, "jellyfish": FIN_REGIONS | {"tail", "head", "gill"}, "octopus": {"dorsalFin", "analFin", "pelvicFin", "pectoralFin", "tail"},
                 "turtle": {"dorsalFin", "analFin", "pelvicFin", "gill"}, "crustacean": {"dorsalFin", "analFin", "pelvicFin", "pectoralFin", "gill"}}
# The other way round: parts only these animals have.
LIMBS = {"claws", "legs", "antennae", "arms", "mantleEdge", "disc", "column", "rhinophores", "gillPlume", "cerata"}
LIMBS_OF = {"crustacean": {"claws", "legs", "antennae"}, "horseshoe crab": {"legs"}, "mollusk": {"antennae", "arms", "mantleEdge", "rhinophores", "gillPlume", "cerata"}, "octopus": {"arms", "mantleEdge"}, "squid": {"arms"},
            "jellyfish": {"arms"}, "sea cucumber": {"arms"}, "sea star": {"arms", "disc"}, "sea anemone": {"arms", "disc", "column"}, "worm": {"arms"}}
WANTED = {"colour": "Main body colour", "part_colour": "Colour of the tail, a fin or another part", "pattern": "A marking with its colour and place", "shape": "Body shape", "feature": "A feature of the anatomy",
          "life": "Behaviour or habitat beyond the reef"}


# ---------------------------------------------------------------- reading and writing

def read_lines(path):
    return [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines() if line.strip()] if path.exists() else []


def lines(rows):
    return "".join(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n" for row in rows)


def catalogue():
    return json.loads(CATALOGUE.read_text(encoding="utf-8"))


def source_key(record):
    for source in record["dataSources"]:
        name, _, code = source["stableSourceID"].partition(":SpecCode:")
        if code and name in ("FishBase", "SeaLifeBase"):
            return {"FishBase": "fb", "SeaLifeBase": "slb"}[name], int(code)
    return FIRST_RECORDS.get(record["id"])


def select(records, options, register=None):
    chosen = records
    if options.species:
        wanted = {s.lower() for s in options.species}
        chosen = [r for r in chosen if r["id"] in wanted or r["scientificName"].lower() in wanted or r["commonName"].lower() in wanted]
        if not chosen:
            raise SystemExit("No species with that ID or name.")
    if options.family:
        chosen = [r for r in chosen if audit_traits.group_name(r).lower() == options.family.lower()]
    if options.group:
        chosen = [r for r in chosen if options.group.lower() in r["categories"]]
    if register and options.missing:
        chosen = [r for r in chosen if options.missing in register[r["id"]]["missing"]]
    if register and options.batch:
        chosen = [r for r in chosen if options.batch in (register[r["id"]].get(b) for b in ("batch", "articleBatch", "keyBatch", "translatedBatch"))]
    return chosen


# ---------------------------------------------------------------- mining the source tables

CODED_STRIPES = {"HorStripesTTI": "horizontal", "VerStripesTTI": "vertical", "DiaStripesTTI": "diagonal", "CurStripesTTI": None}
CODED_FINS = {"DorsalFinI": "dorsalFin", "CaudalFinI": "tail", "AnalFinI": "analFin"}
MORPH = ["AddChars", "RemarkSex", *CODED_STRIPES, "SpotsTTI", "SpotsTTIII", *CODED_FINS, "Attributes", "DorsalAttributes"]


def coded(morph):
    """Observations from the source's own coded fields. "Absent" is not used: one description in
    six contradicts it, so it means "not noted" at least as often as "none". Nor is "mainly
    dorsal" or "lateral": it says how far the markings reach, not that they are on the back."""
    found = []

    def add(field, **values):
        found.append({**values, "form": "main", "basis": "coded", "evidence": [{"field": f"morphdat.{field}"}]})

    for field, direction in CODED_STRIPES.items():
        if (morph.get(field) or "").strip() == "present":
            add(field, kind="pattern", pattern="stripes", colours=[], region=None, direction=direction)
    spots = (morph.get("SpotsTTI") or "").strip()
    if spots in ("one spot only", "more than one spot"):
        region = "tailBase" if (morph.get("SpotsTTIII") or "").strip() == "on caudal peduncle only" else None
        add("SpotsTTI", kind="pattern", pattern="spots", colours=[], region=region, count=[1, 1] if spots == "one spot only" else None)
    for field, region in CODED_FINS.items():
        marks = (morph.get(field) or "").strip()
        if marks in ("one spot or stripe", "more than one spot or stripe"):
            add(field, kind="pattern", pattern="marks", colours=[], region=region, count=[1, 1] if marks.startswith("one") else None)
    if "filament" in (morph.get("Attributes") or ""):
        add("Attributes", kind="feature", value="streamer")
    if "very elongated" in (morph.get("DorsalAttributes") or ""):
        add("DorsalAttributes", kind="feature", value="streamer")
    return found


def stated(fields):
    """Observations from the source's own words."""
    found, skipped = describe.read(fields)
    return observation_rows(found), skipped


def observation_rows(found):
    out = []
    for item in found:
        row = {"kind": item["kind"], "form": item["stage"], "basis": "stated", "evidence": [{"field": item["field"], "span": item["span"], **({"references": item["references"]} if item["references"] else {}), **item.get("source", {})}]}
        if item["kind"] == "colour":
            row.update(colours=item["colours"], region=item["place"], **({"edge": True} if item["edge"] else {}))
        elif item["kind"] == "pattern":
            row.update(pattern=item["pattern"], colours=item["colours"], region=item["place"], direction=item["direction"], count=item["count"])
        else:
            row["value"] = item["value"]
            if item.get("measured"):
                row["measured"] = item["measured"]
        out.append(row)
    return out


def identity(row):
    return tuple(json.dumps(row.get(k), sort_keys=True) for k in ("kind", "form", "colours", "region", "edge", "pattern", "direction", "count", "value"))


def merged(rows):
    """The same observation from two places in the source is one observation with two pieces of evidence."""
    seen, out = {}, []
    for row in rows:
        row = {k: v for k, v in row.items() if v is not None}
        key = identity(row)
        if key in seen:
            seen[key]["evidence"] += [e for e in row["evidence"] if e not in seen[key]["evidence"]]
            if row["basis"] != seen[key]["basis"]:
                seen[key]["basis"] = "researched" if "researched" in (row["basis"], seen[key]["basis"]) else "stated"
        else:
            seen[key] = row
            out.append(row)
    return out


def joined_direction(rows):
    """Where the source codes one stripe direction and describes one set of stripes, they are the same stripes."""
    codes = [r for r in rows if r["basis"] == "coded" and r.get("pattern") == "stripes"]
    described = [r for r in rows if r["basis"] == "stated" and r.get("pattern") == "stripes" and r["form"] == "main" and r.get("region") in (None, "side", "back", "belly")]
    if len(codes) != 1 or len(described) != 1 or not codes[0].get("direction") or described[0].get("direction"):
        return rows
    described[0]["direction"] = codes[0]["direction"]
    described[0]["evidence"] += codes[0]["evidence"]
    return [r for r in rows if r is not codes[0]]


def wording(record, text):
    """A lobster's or shrimp's "abdomen" and "telson" are the tail a diver sees, not a belly. The
    words are swapped for others of the same length, so spans still fit the original."""
    if text and "crustacean" in record["categories"]:
        text = re.sub(r"\b(?:abdomen|telson|uropods|tail fan|pleon)\b", lambda m: "tail".ljust(len(m.group(0))), text, flags=re.I)
    return text


def can_have(feature, record):
    """Whether the word that gave this feature means it in this kind of animal."""
    kinds = set(record["categories"])
    if (record.get("taxonomy") or {}).get("order") in {"Nudibranchia", "Doridida"}:
        kinds.add("nudibranch")  # a sea slug can be warty; a clam's or snail's text says that of its shell
    return feature not in describe.FEATURES_OF or bool(describe.FEATURES_OF[feature] & kinds)


def fitting(rows, record):
    return [r for r in rows if r["kind"] != "feature" or can_have(r["value"], record)]


def damaged(text):
    return bool(re.search("\ufffd|Ã.|â€", text or ""))


def mine_species(species_row, morph, ecology, record=None):
    fields = {"morphdat.AddChars": morph.get("AddChars"), "morphdat.RemarkSex": morph.get("RemarkSex"), "species.Comments": species_row.get("Comments"),
              "ecology.AddRems": " ".join(str(e.get("AddRems") or "") for e in ecology) or None}
    broken = sorted(name for name, text in fields.items() if damaged(text))
    fields = {name: wording(record, text) if record else text for name, text in fields.items() if text and name not in broken}
    rows, skipped = stated(fields)
    if record: rows = fitting(rows, record)
    return merged(joined_direction(merged(rows + coded(morph)))), skipped, sorted(fields), broken


def write_rows(path, done, records):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(lines(done[r["id"]] for r in sorted(records, key=lambda r: r["scientificName"]) if r["id"] in done), encoding="utf-8")


def pending_species(options, records, done):
    """Selected species this reader hasn't read, most useful first: the research queue's own order,
    then how likely a diver is to meet it."""
    register = {row["id"]: row for row in read_lines(REGISTER)}
    chosen = [r for r in select(records, options, register) if options.again or done.get(r["id"], {}).get("reader") != READER]
    queue = {row["speciesID"]: row["rank"] for row in json.loads(audit_traits.QUEUE.read_text())["species"]} if audit_traits.QUEUE.exists() else {}
    return sorted(chosen, key=lambda r: (queue.get(r["id"], 10**6), -audit_traits.familiarity(r), r["id"]))


def batches(pending, options, done, prefix):
    pending = pending[:options.limit] if options.limit else pending
    size = options.batch_size
    last = max([int(m.group(1)) for row in done.values() if (m := re.fullmatch(rf"{prefix}-(\d+)", row.get("batch", "")))] or [0])
    for n, start in enumerate(range(0, len(pending), size)):
        yield f"{prefix}-{last + 1 + n:02d}", pending[start:start + size]


# Articles a search by name attached to the wrong species, where the title isn't in the catalogue to show it.
OTHER_SPECIES = {("Goniopsis cruentata", "Goniopsis pelii")}


def is_another_species(name, title, names):
    """Whether an article's title is the scientific name of some other animal than `name`."""
    title = re.sub(r" \(.*\)$", "", title.replace("_", " "))
    return title != name and (title in names or (name, title) in OTHER_SPECIES)


def right_articles(row, names):
    """The row without what was read in an article about another species; None if nothing is left of it."""
    wrong = {(a.get("language"), a["title"]) for a in row.get("articles", [{"title": row["source"].split(":", 1)[1]}]) if is_another_species(row["name"], a["title"], names)}
    if not wrong:
        return row
    kept = []
    for item in row["observations"]:
        evidence = [e for e in item["evidence"] if (e.get("language"), e["article"]) not in wrong]
        if evidence: kept.append({**item, "evidence": evidence})
    articles = [a for a in row.get("articles", []) if (a["language"], a["title"]) not in wrong]
    if not articles or not kept:
        return None
    return {**row, "source": "Wikipedia:" + ", ".join(f"{a['language']}:{a['title']}" for a in articles), "articles": articles, "observations": kept}


def read_articles(options):
    records = catalogue()
    texts = defaultdict(list)
    for part in sorted((options.cache / "wikipedia").glob("*.jsonl")):
        for article in map(json.loads, part.read_text(encoding="utf-8").splitlines()):
            texts[article["id"]].append(article)
    if not texts:
        raise SystemExit("No articles. Run python3 Tools/Identification/wikipedia.py first.")
    done = {row["id"]: row for row in read_lines(ARTICLES)}
    pending = [r for r in pending_species(options, records, done) if r["id"] in texts]
    if not pending:
        print("Nothing to read: every selected species is done.")
    for name, batch in batches(pending, options, done, "article"):
        total = 0
        for record in batch:
            article = max(texts[record["id"]], key=lambda a: (a["name"] == record["scientificName"], len(a["text"])))  # the accepted name first
            names = [article["title"], record["commonName"], record["scientificName"], *record["aliases"]]
            found, skipped = describe.read_article(wording(record, article["text"]), names)
            rows = fitting(observation_rows(found), record)
            for row in rows:
                for evidence in row["evidence"]:
                    evidence["article"] = article["title"]
            rows = merged(rows)
            total += len(rows)
            done[record["id"]] = {"id": record["id"], "name": record["scientificName"], "source": f"Wikipedia:{article['title']}", "url": "https://en.wikipedia.org/wiki/" + urllib.parse.quote(article["title"].replace(" ", "_")),
                                  "release": "2023-06-01", "textDigest": hashlib.sha256(article["text"].encode()).hexdigest()[:16], "reader": READER, "batch": done.get(record["id"], {}).get("batch", name), "read": options.date,
                                  **({"leftOut": dict(sorted(skipped.items()))} if skipped else {}), "observations": rows}
        names = {r["scientificName"] for r in records}
        write_rows(ARTICLES, {i: right for i, row in done.items() if (right := right_articles(row, names))}, records)
        print(f"{name}: {len(batch)} species, {total} observations")


def tables_of(options):
    import fetch
    return fetch, fetch.load_manifest()


def read_keys(options):
    """FishBase's identification keys: every choice that leads to a species."""
    fetch, manifest = tables_of(options)
    records = catalogue()
    done = {row["id"]: row for row in read_lines(KEYS)}
    keys = {row["KeyCode"]: row for row in fetch.read_table(manifest, options.tables, "fb", "keys", ["KeyCode", "RefNo", "Description"], offline=True)}
    couplets = fetch.read_table(manifest, options.tables, "fb", "keyquestions", ["KeyCode", "CoupleNum", "CouplePart", "Question", "NextCouple", "SpecCode"], offline=True)
    codes = {source_key(r)[1]: r for r in records if (source_key(r) or ("",))[0] == "fb"}
    steps = idkeys.statements(couplets, keys, codes)
    pending = [r for r in pending_species(options, records, done) if source_key(r) and source_key(r)[0] == "fb" and source_key(r)[1] in steps]
    if not pending:
        print("Nothing to read: every selected species is done.")
    for name, batch in batches(pending, options, done, "key"):
        total = 0
        for record in batch:
            own = steps[source_key(record)[1]]
            found, skipped = idkeys.read(own, {code: keys[code]["RefNo"] for code, *_ in own})
            rows = merged(fitting(observation_rows(found), record))
            total += len(rows)
            done[record["id"]] = {"id": record["id"], "name": record["scientificName"], "source": f"FishBase:Keys:{','.join(str(c) for c in sorted({code for code, *_ in own}))}", "release": manifest["servers"]["fb"]["release"],
                                  "reader": READER, "batch": done.get(record["id"], {}).get("batch", name), "read": options.date, **({"leftOut": dict(sorted(skipped.items()))} if skipped else {}), "observations": rows}
        write_rows(KEYS, done, records)
        print(f"{name}: {len(batch)} species, {total} observations")
    used = sorted({e["key"] for row in done.values() for o in row["observations"] for e in o["evidence"]})
    if used:
        KEY_TITLES.write_text(json.dumps({"source": "FishBase v26.06, table keys", "licence": "CC BY-NC 4.0", "url": "https://www.fishbase.se/keys/description.php?keycode=<key>",
                                          "keys": {str(c): {"title": keys[c]["Description"], "reference": keys[c]["RefNo"]} for c in used}}, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")


def read_translated(options):
    """The German, French, Spanish and Italian articles that wikipedia.py kept, through gloss.py."""
    records = catalogue()
    texts = defaultdict(dict)
    for language in LANGUAGES:
        for part in sorted((options.cache / f"wikipedia-{language}").glob("*.jsonl")):
            for article in map(json.loads, part.read_text(encoding="utf-8").splitlines()):
                own = texts[article["id"]].get(language)
                if own is None or len(article["text"]) > len(own["text"]):
                    texts[article["id"]][language] = article
    if not texts:
        raise SystemExit("No articles. Run python3 Tools/Identification/wikipedia.py --language de first.")
    done = {row["id"]: row for row in read_lines(TRANSLATED)}
    pending = [r for r in pending_species(options, records, done) if r["id"] in texts]
    if not pending:
        print("Nothing to read: every selected species is done.")
    for name, batch in batches(pending, options, done, "translated"):
        total = 0
        for record in batch:
            rows, skipped, used = [], Counter(), []
            for language, article in texts[record["id"]].items():
                found, left = gloss.read_article(article["text"], language, [article["title"], record["scientificName"], *record["aliases"]], crustacean="crustacean" in record["categories"])
                for item in found:
                    item["source"] = {"article": article["title"], "language": language, "read": item.pop("read")}
                rows += observation_rows(found)
                skipped.update(left)
                used.append({"language": language, "title": article["title"], "url": f"https://{language}.wikipedia.org/wiki/" + urllib.parse.quote(article["title"].replace(" ", "_")), "textDigest": hashlib.sha256(article["text"].encode()).hexdigest()[:16]})
            rows = [r for r in merged(rows) if not row_errors(r, record)]  # a fish with claws is a wrong word, not a find
            total += len(rows)
            done[record["id"]] = {"id": record["id"], "name": record["scientificName"], "source": "Wikipedia:" + ", ".join(f"{u['language']}:{u['title']}" for u in used), "articles": used, "release": "2023-06-01", "reader": READER,
                                  "batch": done.get(record["id"], {}).get("batch", name), "read": options.date, **({"leftOut": dict(sorted(skipped.items()))} if skipped else {}), "observations": rows}
        names = {r["scientificName"] for r in records}
        write_rows(TRANSLATED, {i: right for i, row in done.items() if row["observations"] and (right := right_articles(row, names))}, records)
        print(f"{name}: {len(batch)} species, {total} observations")


PHOTO_PARTS = {"b": "body", "t": "tail", "tb": "tailBase", "f": "fins", "df": "dorsalFin", "af": "analFin", "pf": "pectoralFin", "vf": "pelvicFin", "h": "head", "be": "belly", "bk": "back"}
PHOTO_WORDS = {"barbels": "chin"}
CAST = {"blue", "green", "gray", "purple"}  # what deep or murky water adds to a photograph


def photo_rows(reading, tinted, photo):
    """The observations of one reading. In a photograph with a strong blue or green cast, the
    colours that water adds are left out."""
    form, rows = "main", []
    clear = lambda text: [c for c in dict.fromkeys(describe.COLOUR.get(w, w) for w in text.split(",") if w) if not (tinted and c in CAST)]
    for item in reading.split():
        part, value = item.split("=", 1)
        edge = part.endswith("!")
        part = part.rstrip("!")
        row = {"kind": "colour", "form": form, "basis": "photo", "evidence": [{"field": "photo", "photo": photo}]}
        if part == "form":
            form = value
            continue
        if part == "m":
            kind, colours, place, direction, count = (value.split(":") + [""] * 4)[:5]
            if kind == "bars": kind, direction = "stripes", direction or "vertical"
            low, _, high = count.partition("-")
            found = clear(colours)
            if not found: continue
            row |= {"kind": "pattern", "pattern": kind, "colours": found, "region": place or None, "direction": direction or None, "count": [int(low), int(high or low)] if low else None}
            row = {k: v for k, v in row.items() if v is not None}
        else:
            found = clear(value)
            if not found: continue
            row |= {"colours": found, "region": PHOTO_PARTS.get(part) or PHOTO_WORDS.get(part, part), **({"edge": True} if edge else {})}
        rows.append(row)
    return rows


def has_cast(path):
    from PIL import Image, ImageStat
    red, green, blue = ImageStat.Stat(Image.open(path).convert("RGB")).mean
    return red < 0.72 * max(green, blue)


def read_photos(options):
    """PhotoReadings.txt, with each photograph's credit, as observations."""
    names = {r["id"]: r["scientificName"] for r in catalogue()}
    manifest = json.loads((PHOTO_ARCHIVE / "legacy_image_manifest.json").read_text(encoding="utf-8"))
    images = {(x["speciesID"], x["imageID"].rsplit(":", 1)[1]): x for v in manifest.values() if isinstance(v, list) for x in v if isinstance(x, dict) and "imageID" in x}
    rows = []
    for line in PHOTO_READINGS.read_text(encoding="utf-8").splitlines():
        if line.startswith("#") or not line.strip(): continue
        key, reading = (x.strip() for x in line.split("|"))
        species, photo = key.split()
        image = images[(species, photo)]
        tinted = reading != "-" and has_cast(REPO / image["archivedPath"])
        rows.append({"id": species, "name": names[species], "source": f"iNaturalist:photo:{photo}", "url": image["sourcePageURL"], "photographer": image["photographer"], "licence": image["licence"],
                     "method": "read from one photograph by an agent", "read": options.date, "confidence": "medium", "review": "unreviewed", **({"cast": True} if tinted else {}),
                     "observations": merged(photo_rows(reading, tinted, photo)) if reading != "-" else []})
    PHOTOS.write_text(lines(sorted(rows, key=lambda r: r["name"])), encoding="utf-8")
    print(f"{len(rows)} photographs, {sum(bool(r['observations']) for r in rows)} with something to use, {sum('cast' in r for r in rows)} with a colour cast")


SEXES = FORMS - {"main", "juvenile"}
SPLIT_FINS = FIN_REGIONS - {"tail", "fins"}


def beside_text(photo, rows, record):
    """(observations to use, confirmed, contradicted, unusable) of a photograph's observations beside
    everything written about the species. A photograph only fills a gap. Where a text already speaks
    of the same part, the photograph is noted as agreeing or not and changes nothing. If the species
    has different sexes or phases, a photograph that doesn't show which is not used."""
    use, confirmed, against, unusable = [], [], [], []
    colours = [r for r in rows if r["kind"] == "colour"]
    phases = any(r["form"] in SEXES and r["region"] in ("body", "tail", "head", "listed", "fins") for r in colours)
    stated_parts = defaultdict(list)
    for text in audit_traits.free_features(record):
        if match := PART_STATEMENT.match(text.strip()):
            found = [describe.COLOUR[w.lower()] for w in match.groups()[:2] if w and w.lower() in describe.COLOUR]
            if found: stated_parts[PART_WORDS[match.group(3).lower()]].append(found)
    own = [describe.COLOUR.get(c.lower(), c.lower()) for c in record["colors"]]
    for row in photo:
        same = [r for r in rows if r["form"] == row["form"]]
        if row["form"] == "main" and phases:
            unusable.append(row); continue
        if row["kind"] == "colour":
            region = row["region"]
            regions = {region, "fins"} if region in SPLIT_FINS else SPLIT_FINS | {"fins"} if region == "fins" else {region}
            says = [r["colours"] for r in same if r["kind"] == "colour" and r["region"] in regions and bool(r.get("edge")) == bool(row.get("edge"))]
            if not row.get("edge") and row["form"] == "main": says += [c for r in regions for c in stated_parts.get(r, [])]
            if region == "body" and row["form"] == "main" and not says:
                listed = [r["colours"] for r in same if r["kind"] == "colour" and r["region"] == "listed"] or ([own] if own else [])
                if listed and not any(agree(row["colours"], c) for c in listed):
                    against.append(row); continue
        else:
            marked = [r for r in same if r["kind"] == "pattern" and r.get("colours")]
            says = [r["colours"] for r in marked if r["pattern"] == row["pattern"]]
            if marked and not says:
                unusable.append(row); continue  # the text already gives the markings, and what one calls a spot another calls a patch
        if not says: use.append(row)
        elif any(agree(row["colours"], c) for c in says): confirmed.append(row)
        else: against.append(row)
    return use, confirmed, against, unusable


def mine(options):
    import fetch  # the pinned tables, verified by checksum
    manifest = fetch.load_manifest()
    records = catalogue()
    done = {row["id"]: row for row in read_lines(OBSERVATIONS)}
    pending = [r for r in pending_species(options, records, done) if source_key(r)]
    pending = pending[:options.limit] if options.limit else pending
    if not pending:
        print("Nothing to read: every selected species is done.")
        return
    keys = {source_key(r) for r in pending}

    def table(server, name, column, wanted):
        rows = fetch.read_table(manifest, options.tables, server, name, [column, *wanted], offline=True, optional=wanted)
        return [row for row in rows if (server, int(row[column] or 0)) in keys]

    species_rows, morphs, ecologies = {}, defaultdict(dict), defaultdict(list)
    for server in sorted({k[0] for k in keys}):
        for row in table(server, "species", "SpecCode", ["Comments"]):
            species_rows[(server, int(row["SpecCode"]))] = row
        for row in table(server, "morphdat", "Speccode", MORPH):
            own = morphs[(server, int(row["Speccode"]))]
            for name, value in row.items():
                if value not in (None, "") and name not in own:
                    own[name] = value
        for row in table(server, "ecology", "SpecCode", ["AddRems"]):
            ecologies[(server, int(row["SpecCode"]))].append(row)
    for name, batch in batches(pending, options, done, "source"):
        total = 0
        for record in batch:
            key = source_key(record)
            rows, skipped, fields, broken = mine_species(species_rows.get(key, {}), morphs.get(key, {}), ecologies.get(key, []), record)
            total += len(rows)
            done[record["id"]] = {"id": record["id"], "name": record["scientificName"], "source": f"{ {'fb': 'FishBase', 'slb': 'SeaLifeBase'}[key[0]]}:SpecCode:{key[1]}",
                                  "release": manifest["servers"][key[0]]["release"] if "servers" in manifest else manifest.get("release"), "reader": READER, "batch": done.get(record["id"], {}).get("batch", name), "read": options.date,
                                  "fields": fields, **({"damaged": broken} if broken else {}), **({"leftOut": dict(sorted(skipped.items()))} if skipped else {}), "observations": rows}
        # Written after every batch, so a stopped run loses at most one.
        write_rows(OBSERVATIONS, done, records)
        print(f"{name}: {len(batch)} species, {total} observations")


# ---------------------------------------------------------------- researched evidence

VARIANTS = {"all": "main", "adult": "main", "juvenile": "juvenile", "male": "male", "female": "female", "initial_phase": "initialPhase", "terminal_phase": "terminalPhase"}
PLACE_WORDS = {"claw tips": ("claws", True), "mantle edge": ("mantleEdge", False), "tentacles": ("antennae", False), "gill cover": ("gill", False), "tail edge": ("tail", True), "tail tips": ("tail", True), "tail fin": ("tail", False), "behind the head": ("gill", False), "behind head": ("gill", False), "behind the eye": ("gill", False), "tail base": ("tailBase", False),
               "whole body": ("body", False), "through the eye": ("eye", False), "along the side": ("side", False), "fin edges": ("fins", True), "shell": ("body", False), "back fin": ("dorsalFin", False)}


def place(words):
    """(region, is an edge) of a location written in words; (None, False) when it gives none."""
    if not words:
        return None, False
    text = words.lower().strip()
    if text in PLACE_WORDS:
        return PLACE_WORDS[text]
    parts = re.findall(r"[a-z]+", text)
    edge = bool(set(parts) & describe.EDGES)
    parts = [p for p in parts if p not in describe.EDGES and p not in ("the", "of", "its", "on")]
    clause = describe.Clause(parts)
    for i in sorted(clause.places):
        found = clause.place_at(i)[0]
        if None not in found:
            return found[0], edge
    return None, edge


# How a researcher writes a feature, where describe.py's patterns for scientific prose don't fit.
RESEARCHED_FEATURES = {
    "diamond-shaped disc": "diamondDisc", "round disc": "roundDisc", "very wide disc": "wideDisc", "short tail": "shortTail", "flap of skin on the tail": "tailFlap", "rows of thorns": "thorny",
    "very long whip-like tail": "whipTail longTail", "very long tail": "longTail", "horns on the head": "horns", "tall back fin": "tallDorsal", "second back fin smaller": "smallSecondDorsal", "back fins the same size": "equalDorsals",
    "ridge along the back": "ridges", "ridges along the body": "ridges", "long pectoral fins": "fanFins", "blunt snout": "bluntHead", "broad blunt head": "bluntHead", "pointed snout": "longSnout", "long snout": "longSnout", "long pointed snout": "longSnout",
    "huge mouth": "bigMouth", "barbels": "barbels", "covers itself with seaweed": "decorated", "eyes on long stalks": "stalkedEyes", "paddle-shaped back legs": "paddleLegs", "very long legs": "longLegs", "long slender claws": "longClaws", "one claw larger than the other": "claws",
    "see-through body": "transparent", "bumpy skin": "bumpySkin", "fin running around the whole body": "frill", "very long arms": "arms", "long antennae": "antennae", "very long spiny antennae": "antennae", "long spike-like tail": "whipTail",
}


def researched_rows(trait):
    """What the search can use of one researched trait; [] when its words fit none of its terms."""
    form = VARIANTS.get(trait["variant"])
    if form is None or trait["value"] is None:
        return []
    words = [w for w, *_ in describe.tokens(trait["value"])]
    region, edge = place(trait["location"])
    kind = trait["trait"]
    base = {"form": form, "basis": "researched"}
    if kind in ("primary_colour", "secondary_colour", "tail_colour", "fin_colour"):
        colours, i = [], 0
        while i < len(words):
            if words[i] in describe.COLOUR and not (words[i] in describe.TINTS and i + 1 < len(words) and words[i + 1] in describe.COLOUR):
                colours.append(describe.COLOUR[words[i]])
            i += 1
        colours = list(dict.fromkeys(colours))
        where = region or {"tail_colour": "tail", "fin_colour": "fins"}.get(kind, "body")
        if not colours:
            return []
        if kind == "secondary_colour" and not region:
            return [{**base, "kind": "colour", "colours": colours, "region": "listed"}]
        return [{**base, "kind": "colour", "colours": colours, "region": where, **({"edge": True} if edge else {})}]
    if kind in ("pattern", "pattern_location"):
        rows = []
        for item in describe.read_clause(words):
            if item["kind"] == "pattern":
                rows.append({k: v for k, v in {**base, "kind": "pattern", "pattern": item["pattern"], "colours": item["colours"], "region": region if region and region != "body" else item["place"], "direction": item["direction"], "count": item["count"]}.items() if v is not None})
        return rows
    if kind in ("diagnostic_anatomy", "distinguishing_feature"):
        if names := RESEARCHED_FEATURES.get(re.sub(r"^an? ", "", trait["value"].lower())):
            return [{**base, "kind": "feature", "value": name} for name in names.split()]
        return [{**base, "kind": "feature", "value": name} for name, pattern in describe.FEATURES if describe.matches(pattern, [w for w in words if w != ","])]
    if kind == "body_shape":
        shape = next((s for s in SHAPES if s in words), None) or ("boxy" if "box" in words else "serpentine" if "eel" in words or "snake" in words else "round" if "globular" in words or "ball" in words else None)
        return [{**base, "kind": "shape", "value": shape}] if shape else []
    if kind in ("behaviour", "habitat"):
        return [{**base, "kind": k, "value": v} for k, v, pattern in describe.LIVES if k == kind and describe.matches(pattern, words)]
    return []


def research_files():
    return sorted(RESEARCH.glob("*.json")) if RESEARCH.exists() else []


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def wikipedia_read(trait):
    """Which Wikipedia a researched trait came from, if only from one: the same article read by a
    machine and by a researcher is one source, not two."""
    hosts = {match.group(1) if (match := re.match(r"https://(\w+)\.wikipedia\.(?:org|com)/", s.get("url") or "")) else None for s in trait["sources"]}
    return {"wikipedia": hosts.pop()} if len(hosts) == 1 and None not in hosts else {}


def integrated_research(names):
    """{species ID: rows} of researched files listed for integration, and what was refused and why.

    A fact found in a search excerpt goes in as its verification record says: as written, corrected, marked
    as unconfirmed, or not at all (`verification.py`). The research file keeps it as it was found."""
    checked, unresolved = verification.register(), verification.policy()
    listed = {row["file"]: row for row in json.loads(INTEGRATED.read_text())["files"]} if INTEGRATED.exists() else {}
    rows, refused = defaultdict(list), []
    for path in research_files():
        entry = listed.get(path.name)
        if entry is None:
            continue
        evidence = json.loads(path.read_text(encoding="utf-8"))
        problems = trait_evidence.errors(evidence, names)
        if entry["sha256"] != digest(path):
            problems = ["it changed after it was listed for integration"]
        if problems:
            refused.append((path.name, problems[0]))
            continue
        for n, trait in enumerate(evidence["traits"]):
            fact, isUnconfirmed = verification.for_runtime(evidence["speciesID"], trait, checked, unresolved)
            isSure = trait["confidence"] in ("high", "medium") or verification.is_lead(trait)  # an excerpt's record decides, not the first guess
            usable = fact is not None and (trait["review"]["status"] == "accepted" or trait["review"]["status"] == "unreviewed" and isSure and not trait["conflicts"])
            if usable:
                for row in researched_rows(fact):
                    rows[evidence["speciesID"]].append({**row, "evidence": [{"research": path.name, "trait": n, **({"unconfirmed": True} if isUnconfirmed else {}), **wikipedia_read(trait)}]})
    refused += [(name, "the file is missing") for name in listed if not (RESEARCH / name).exists()]
    return {i: merged(r) for i, r in rows.items()}, refused


# ---------------------------------------------------------------- resolving and building

def agree(a, b):
    a, b = set(a), set(b)
    return bool(a & b) or any(a & family and b & family for family in FAMILIES)


def is_secondary(row):
    """Read only from an identification key or through a glossary: it fills a gap or agrees, and
    never outweighs a plain description of the species."""
    return all("key" in e or "language" in e for e in row["evidence"])


def set_aside(rows, record):
    """(rows to use, secondary rows the search must not use).

    A secondary colour goes when it contradicts the record or a plain description. A secondary
    pattern goes when it says only that there are spots or stripes, or when a plain description
    already gives the usual look's markings with their colour and has no such kind: what one
    language calls a spot another calls a patch, and a loose word would blur a good record."""
    says = defaultdict(list)
    for text in audit_traits.free_features(record):
        match = PART_STATEMENT.match(text.strip())
        colours = [describe.COLOUR[w.lower()] for w in match.groups()[:2] if w and w.lower() in describe.COLOUR] if match else []
        if colours:
            says[("main", PART_WORDS[match.group(3).lower()])].append(colours)
    if len(record["colors"]) == 1 and record["colors"][0].lower() in COLOURS:
        says[("main", "body")].append([record["colors"][0].lower()])
    plain = lambda row: row["kind"] == "colour" and not row.get("edge")
    for row in rows:
        if plain(row) and not is_secondary(row) and not is_unconfirmed(row):
            says[(row["form"], row["region"])].append(row["colours"])
    markings = [r for r in rows if r["kind"] == "pattern" and r["form"] == "main" and not is_secondary(r) and not is_unconfirmed(r)]
    described = {r["pattern"] for r in markings} if any(r.get("colours") for r in markings) else None
    features = {r["value"] for r in rows if r["kind"] == "feature" and not is_secondary(r) and not is_unconfirmed(r)}
    tails = {side: {r["value"] for r in rows if r["kind"] == "feature" and r["value"] in describe.TAILS and r["form"] != "juvenile" and is_secondary(r) == side} for side in (False, True)}
    kept, aside = [], []
    for row in rows:
        out = False
        if is_secondary(row) and plain(row):
            out = not all(agree(row["colours"], own) for own in says.get((row["form"], row["region"]), []))
        elif is_secondary(row) and row["kind"] == "pattern":
            bare = not any(row.get(k) for k in ("colours", "region", "direction", "count"))
            out = bare or bool(described) and row["form"] == "main" and row["pattern"] not in described
        elif is_secondary(row) and row["kind"] == "feature":
            out = OPPOSITE.get(row["value"]) in features
        if row["kind"] == "feature" and row["value"] in describe.TAILS:
            # The record's own tail shape stands, except "truncate", which is set aside until another
            # source settles it (D-CC-46). Otherwise the plain descriptions decide, then the others,
            # and only if they give one shape. A young animal's tail is not the species'.
            out = record.get("tailShape") not in (None, "", "truncate") or not FINNED & set(record["categories"]) or row["form"] == "juvenile" or not describe.one_tail(tails[False] or tails[True]) \
                or is_secondary(row) and bool(tails[False])
        (aside if out else kept).append(row)
    return kept, aside


def is_unconfirmed(row):
    """Nobody could compare it with the page it was found on, and nothing else says it."""
    return all(e.get("unconfirmed") for e in row["evidence"])


def resolve(rows):
    """(rows the search may use, disputes). Two statements give one part of one form colours with
    nothing in common: neither is used for that part. For the body, both colours stay as colours
    the animal can have, and neither is called its main colour. Research settles a dispute."""
    active, disputes = [], []
    groups = defaultdict(list)
    for row in rows:
        if row["kind"] == "colour" and not row.get("edge"):
            groups[(row["form"], row["region"])].append(row)
        else:
            active.append(row)
    for (form, region), items in groups.items():
        # What nobody could check gives way to anything that was read, and settles nothing.
        read = [r for r in items if not is_unconfirmed(r)]
        items = [r for r in items if r in read or all(agree(r["colours"], o["colours"]) for o in read)]
        settled = [r for r in items if r["basis"] == "researched" and not is_unconfirmed(r)]
        if settled:
            items = settled + [r for r in items if is_unconfirmed(r)]
        clash = next(((a, b) for i, a in enumerate(items) for b in items[i + 1:] if not agree(a["colours"], b["colours"])), None)
        if clash and region != "listed":
            disputes.append({"form": form, "region": region, "colours": [a["colours"] for a in items]})
            if region == "body":
                active += [{**r, "region": "listed"} for r in items]
        else:
            active += items
    return active, disputes


def both_sources(row):
    """FishBase and Wikipedia say exactly the same."""
    return len({"article" in e for e in row["evidence"] if "research" not in e and "key" not in e and "language" not in e}) == 2


def source_count(row):
    """How many separate sources say it. Each Wikipedia is one; so is each key."""
    return len({f"wikipedia:{e['wikipedia']}" if "wikipedia" in e else f"research:{e['research']}" if "research" in e else f"key:{e['key']}" if "key" in e else f"wikipedia:{e.get('language', 'en')}" if "article" in e else "source" for e in row["evidence"]})


FINNED = {"fish", "eel", "shark", "ray", "seahorse"}
OPPOSITE = {"longSnout": "bluntHead", "bluntHead": "longSnout"}
PART_WORDS = {"tail": "tail", "caudal fin": "tail", "tail base": "tailBase", "dorsal fin": "dorsalFin", "anal fin": "analFin", "pectoral fins": "pectoralFin", "pelvic fins": "pelvicFin", "fins": "fins", "head": "head", "snout": "snout",
              "belly": "belly", "back": "back"}
PART_STATEMENT = re.compile(rf"^(\w+)(?: and (\w+))? ({'|'.join(PART_WORDS)})\.?$", re.I)


def superseded(record, rows):
    """Statements of the record that its own source contradicts: "Black tail" where the source has a
    black spot on the tail, or only a black edge. The first import kept the colour and the part
    and lost what joined them."""
    main = [r for r in rows if r["form"] == "main" and not is_secondary(r)]
    found = []
    for text in audit_traits.free_features(record):
        match = PART_STATEMENT.match(text.strip())
        if not match:
            continue
        region = PART_WORDS[match.group(3).lower()]
        colours = [describe.COLOUR[w.lower()] for w in match.groups()[:2] if w and w.lower() in describe.COLOUR]
        whole = [r for r in main if r["kind"] == "colour" and r["region"] == region and not r.get("edge")]
        part = [r for r in main if r.get("region") == region and (r["kind"] == "pattern" or r.get("edge"))]
        if colours and not any(agree(colours, r["colours"]) for r in whole) and (whole or any(set(colours) & set(r.get("colours", [])) for r in part)):
            found.append({"statement": text, "region": region, "colours": colours, "sourceSays": [in_words(r) for r in whole or part]})
    return found


def says_less(a, b):
    """Whether marking `a` is `b` with something left out: "stripes" beside "two black stripes"."""
    if a is b or a["pattern"] != b["pattern"] or a.get("region") != b.get("region"):
        return False
    same = all(a.get(k) is None or a.get(k) == b.get(k) for k in ("direction", "count"))
    weight = lambda r: (len(r.get("colours", [])), bool(r.get("direction")), bool(r.get("count")))
    return same and (not a.get("colours") or set(a["colours"]) == set(b["colours"])) and weight(a) != weight(b)


def runtime_forms(rows, record):
    """The app's form of a species' rows. Lists that only repeat the record are left out."""
    patterns = [r for r in rows if r["kind"] == "pattern"]
    # A marking that was read stays beside a fuller one that nobody could check.
    rows = [r for r in rows if r["kind"] != "pattern" or not any(r["form"] == o["form"] and says_less(r, o) and is_unconfirmed(o) <= is_unconfirmed(r) for o in patterns)]
    forms = defaultdict(lambda: defaultdict(list))
    for row in rows:
        form, kind = forms[row["form"]], row["kind"]
        before = {k: len(v) for k, v in form.items()}
        if kind == "colour":
            form["c"].append(f"{row['region']}{'!' if row.get('edge') else ''}:{','.join(row['colours'])}")
        elif kind == "pattern":
            count = row.get("count")
            form["p"].append(":".join([row["pattern"], ",".join(row.get("colours", [])), row.get("region") or "", row.get("direction") or "", f"{count[0]}-{count[1]}" if count else ""]).rstrip(":"))
        elif kind == "feature":
            form["f"].append(row["value"])
        elif kind == "shape":
            if row["value"] not in record["bodyShapes"]:
                form["s"].append(row["value"])
        elif kind == "habitat":
            if row["value"] not in record["habitats"]:
                form["h"].append(row["value"])
        elif row["value"] not in record["behaviors"]:
            form["b"].append(row["value"])
        if is_unconfirmed(row) and kind in ("colour", "pattern", "feature"):
            form["u"] += [v for k, values in list(form.items()) if k != "u" for v in values[before.get(k, 0):]]
    out = []
    for name in sorted(forms, key=lambda n: (n != "main", n)):
        values = {k: list(dict.fromkeys(v)) for k, v in sorted(forms[name].items()) if v}
        if "u" in values:
            sure = [r for r in rows if r["form"] == name and not is_unconfirmed(r)]
            told = {f"{r['region']}{'!' if r.get('edge') else ''}:{','.join(r['colours'])}" for r in sure if r["kind"] == "colour"} | {r["value"] for r in sure if r["kind"] == "feature"}
            values["u"] = [u for u in values["u"] if u not in told]
            if not values["u"]: del values["u"]
        if name == "main" and (wrong := superseded(record, rows)):
            values["x"] = [f"{w['region']}:{','.join(w['colours'])}" for w in wrong]
        # A form with nothing to see has nothing to compare; where it lives counts for the species.
        if values:
            out.append({"form": name, **values})
    return out


def missing(record, rows):
    """What a diver would describe and neither the record nor the evidence has."""
    main = [r for r in rows if r["form"] in ADULT]
    has = audit_traits.coverage(record)
    gaps = []
    if not (has["primary_colour"] or any(r["kind"] == "colour" and r["region"] in ("body", "back", "side") and not r.get("edge") for r in main)): gaps.append("colour")
    if not (has["tail_colour"] or any(r["kind"] == "colour" and r["region"] not in ("body", "back", "side", "belly", "listed") for r in main)): gaps.append("part_colour")
    if not (has["pattern_located"] or any(r["kind"] == "pattern" and (r.get("colours") or r.get("region")) for r in main)): gaps.append("pattern")
    if not (has["body_shape"] or any(r["kind"] == "shape" for r in main)): gaps.append("shape")
    if not (has["diagnostic_anatomy"] or any(r["kind"] == "feature" for r in main)): gaps.append("feature")
    if not (has["behaviour"] or has["habitat"] or any(r["kind"] in ("behaviour", "habitat") for r in rows)): gaps.append("life")
    return gaps


def assemble():
    """Everything `build` writes, from the evidence."""
    records = catalogue()
    names = {r["id"]: r["scientificName"] for r in records}
    mined = {row["id"]: row for row in read_lines(OBSERVATIONS)}
    articles = {row["id"]: row for row in read_lines(ARTICLES)}
    key_rows = {row["id"]: row for row in read_lines(KEYS)}
    translated = {row["id"]: row for row in read_lines(TRANSLATED)}
    photos = {row["id"]: row for row in read_lines(PHOTOS)}
    expansion = staged.observations()  # of staged species the owner let in; none otherwise
    researched, refused = integrated_research(names)
    waiting = defaultdict(list)
    listed = {row["file"] for row in json.loads(INTEGRATED.read_text())["files"]} if INTEGRATED.exists() else set()
    for path in research_files():
        if path.name not in listed:
            waiting[path.stem].append(path.name)
    species, register, looks = {}, [], {}
    for record in sorted(records, key=lambda r: r["scientificName"]):
        own = mined.get(record["id"])
        article = articles.get(record["id"])
        others = [row for row in (key_rows.get(record["id"]), translated.get(record["id"]), expansion.get(record["id"])) if row]
        rows = merged(copy.deepcopy([o for row in (own, article, *others) if row for o in row["observations"]] + researched.get(record["id"], [])))
        rows = [r for r in rows if not row_errors(r, record)]  # one bad observation doesn't cost a species the rest
        rows, aside = set_aside(rows, record)
        active, disputes = resolve(rows)
        photo = [r for r in photos.get(record["id"], {}).get("observations", []) if not row_errors(r, record)]
        added, confirmed, against, unusable = beside_text(photo, rows, record)
        active = active + added
        looks[record["id"]] = active
        forms = runtime_forms(active, record)
        if forms:
            species[record["id"]] = forms
        counts = Counter(r["basis"] for r in rows)
        sources = [row["source"] for row in (own, article, *others) if row]
        before = missing(record, [])
        gaps = missing(record, active)
        if not own and not article and not others and not researched.get(record["id"]):
            state = "not_researched" if source_key(record) else "record_only"
        elif researched.get(record["id"]):
            state = "researched"
        elif rows:
            state = "source_read"
        else:
            state = "source_says_nothing"
        register.append({"id": record["id"], "name": record["scientificName"], "family": audit_traits.group_name(record), "state": state, "level": level(record, active), "levelBefore": level(record, []),
                         **({"batch": own["batch"]} if own else {}), **({"articleBatch": article["batch"]} if article else {}), **({"keyBatch": key_rows[record["id"]]["batch"]} if record["id"] in key_rows else {}), **({"translatedBatch": translated[record["id"]]["batch"]} if record["id"] in translated else {}), "lastRead": max([row["read"] for row in (own, article, *others) if row], default=None), "sources": sources,
                         "observations": dict(sorted(counts.items())), "inBothSources": sum(both_sources(r) for r in rows), "inSeveralSources": sum(source_count(r) > 1 for r in rows), "forms": sorted({r["form"] for r in active} - {"main"}),
                         **({"photo": {k: v for k, v in (("source", photos[record["id"]]["source"]), ("added", [in_words(r) for r in added]), ("agrees", [in_words(r) for r in confirmed]), ("disagrees", [in_words(r) for r in against]), ("notUsed", [in_words(r) for r in unusable])) if v}} if photo else {}), "filled": [g for g in before if g not in gaps], "missing": gaps,
                         **({"disputed": disputes} if disputes else {}), **({"setAside": [in_words(r) for r in aside]} if aside else {}), **({"superseded": wrong} if (wrong := superseded(record, active)) else {}), **({"leftOut": own["leftOut"]} if own and own.get("leftOut") else {}),
                         **({"awaitingReview": waiting[record["id"]]} if record["id"] in waiting else {}), "integrated": bool(forms)})
    app = {"schemaVersion": RUNTIME_SCHEMA, "reader": READER, "note": "Made by Tools/Identification/enrich.py from Data/Identification. Don't edit.", **({"languages": known} if (known := known_in()) else {}), "species": species}
    return app, register, refused, distinctions(records, looks)


# ---------------------------------------------------------------- telling look-alikes apart

def visible(rows):
    """{what: value} of the usual look, for comparing two species. Only what is known is in it."""
    look = {}
    for row in rows:
        if row["form"] != "main":
            continue
        if row["kind"] == "colour" and row["region"] != "listed":
            look.setdefault(("colour", row["region"] + (" edge" if row.get("edge") else "")), set()).update(row["colours"])
        elif row["kind"] == "pattern" and row["pattern"] in ("stripes", "spots", "saddles", "eyespot"):
            where = row.get("region") or "body"
            if row.get("colours"): look.setdefault((f"{row['pattern']} colour", where), set()).update(row["colours"])
            if row.get("direction"): look.setdefault((f"{row['pattern']} direction", where), set()).add(row["direction"])
            if row.get("count"): look.setdefault((f"{row['pattern']} count", where), []).append(tuple(row["count"]))
        elif row["kind"] == "shape":
            look.setdefault(("shape", "body"), set()).add(row["value"])
    return look


def compare(a, b):
    """(alike, differs) between two looks. Something only one of them is known to have is neither:
    the other may have it too, unrecorded."""
    alike, differs = [], []
    for key in sorted(set(a) & set(b)):
        if key[0].endswith("count"):
            same = any(x[0] <= y[1] and y[0] <= x[1] for x in a[key] for y in b[key])
            values = [sorted({str(x) if x == y else f"{x}-{y}" for x, y in side[key]}) for side in (a, b)]
        else:
            same = agree(a[key], b[key]) if "colour" in key[0] else bool(a[key] & b[key])
            values = [sorted(a[key]), sorted(b[key])]
        (alike if same else differs).append({"trait": key[0], "part": key[1], "values": values})
    return alike, differs


def distinctions(records, looks):
    """For each species, the up to three of its genus that look most like it, and what tells them apart.
    Pairs divers often confuse are compared too, and stay in the list when nothing recorded differs."""
    genera = defaultdict(list)
    for record in records:
        look = visible(looks.get(record["id"], []))
        if look: genera[record["scientificName"].split(" ")[0]].append((record, look))
    pairs = {}
    for members in genera.values():
        for record, look in members:
            ranked = []
            for other, its in members:
                if other is not record:
                    alike, differs = compare(look, its)
                    if differs and alike: ranked.append((-len(alike) + len(differs), other["scientificName"], other))
            for _, _, other in sorted(ranked, key=lambda x: x[:2])[:3]:
                first, second = sorted((record, other), key=lambda r: r["scientificName"])
                pairs[(first["scientificName"], second["scientificName"])] = (first, second)
    out, by_name, confused = [], {r["scientificName"]: r for r in records}, set()
    for line in CONFUSED.read_text(encoding="utf-8").splitlines() if CONFUSED.exists() else ():
        names = tuple(sorted(x.strip() for x in line.split("|")))
        if line.startswith("#") or len(names) != 2 or not set(names) <= set(by_name): continue
        confused.add(names)
        pairs[names] = tuple(by_name[n] for n in names)
    for names, (first, second) in sorted(pairs.items()):
        alike, differs = compare(visible(looks.get(first["id"], [])), visible(looks.get(second["id"], [])))
        out.append({"ids": [first["id"], second["id"]], "names": list(names), **({"oftenConfused": True} if names in confused else {}), "differs": differs, "alike": [f"{x['trait']}, {x['part']}" for x in alike]})
    return out


def level(record, rows):
    """complete, partially_useful or generic_only, by the rules of audit_traits.py with the evidence added."""
    has = dict(audit_traits.coverage(record))
    main = [r for r in rows if r["form"] in ADULT]
    colours = [r for r in main if r["kind"] == "colour"]
    patterns = [r for r in main if r["kind"] == "pattern"]
    has["any_colour"] |= bool(colours) or any(r.get("colours") for r in patterns)
    has["pattern"] |= bool(patterns)
    has["pattern_located"] |= any(r.get("colours") or r.get("region") for r in patterns)
    has["body_shape"] |= any(r["kind"] == "shape" for r in main)
    has["diagnostic_anatomy"] |= any(r["kind"] == "feature" and r["value"] not in describe.TAILS for r in main)
    return audit_traits.completeness(has)


def read_languages(options):
    """In which Wikipedias each species has an article: how widely it is known. wikipedia.py keeps them."""
    known = defaultdict(set)
    for language in ("en", *LANGUAGES):
        folder = options.cache / ("wikipedia" if language == "en" else f"wikipedia-{language}")
        snapshot = json.loads((HERE / ("wikipedia-snapshot.json" if language == "en" else "wikipedia-languages.json")).read_text(encoding="utf-8"))
        wanted, parts = set((snapshot if language == "en" else snapshot[language])["files"]), list(folder.glob("*.jsonl"))
        missing = wanted - {p.stem for p in parts}
        if missing:
            raise SystemExit(f"{len(missing)} files of the {language} Wikipedia weren't read. A species in one would look unknown. Run wikipedia.py --language {language} again.")
        for part in parts:
            for line in part.read_text(encoding="utf-8").splitlines():
                known[json.loads(line)["id"]].add(language)
    KNOWN_IN.write_text(json.dumps({"note": "The Wikipedias, of the five that were read, with an article about the species. Only how widely it is known: never evidence about how it looks.",
                                    "source": "Wikipedia, 1 June 2023 (TensorFlow Datasets wikipedia/20230601)", "read": options.date, "of": ["en", *LANGUAGES], "species": {
                                        r["id"]: sorted(known[r["id"]]) for r in sorted(catalogue(), key=lambda r: r["id"]) if r["id"] in known}}, separators=(",", ":")).replace('],"', '],\n"') + "\n", encoding="utf-8")
    print(f"{len(known)} species have an article; by number of languages: {dict(sorted(Counter(map(len, known.values())).items()))}")


def known_in():
    """Species by the number of Wikipedias that describe them, for the app's file."""
    if not KNOWN_IN.exists():
        return {}
    groups = defaultdict(list)
    for species, languages in json.loads(KNOWN_IN.read_text(encoding="utf-8"))["species"].items():
        groups[str(len(languages))].append(species)
    return {count: sorted(groups[count]) for count in sorted(groups)}


def app_text(app):
    """One species a line: small, and a change shows as the species it changes."""
    head = {k: v for k, v in app.items() if k != "species"}
    body = ",\n".join(f"{json.dumps(i)}:{json.dumps(forms, separators=(',', ':'))}" for i, forms in sorted(app["species"].items()))
    return json.dumps(head, ensure_ascii=False)[:-1] + ', "species": {\n' + body + "\n}}\n"


def build(options):
    app, register, refused, apart = assemble()
    for name, reason in refused:
        print(f"not used: {name}: {reason}")
    outputs = [(RUNTIME, app_text(app)), (REGISTER, lines(register)), (DISTINCTIONS, lines(apart))]
    if options.check:
        stale = [p.name for p, text in outputs if not p.exists() or p.read_text(encoding="utf-8") != text]
        if stale or refused:
            raise SystemExit("Out of date: " + ", ".join(stale or ["research files"]) + ". Run python3 Tools/Identification/enrich.py build")
        print("The app's file and the register are up to date.")
        return
    for path, text in outputs:
        path.write_text(text, encoding="utf-8")
    print(f"{len(app['species'])} species in the app's file; {len(register)} in the register; {sum(bool(p['differs']) for p in apart)} pairs of look-alikes told apart")


# ---------------------------------------------------------------- validating

def row_errors(row, record):
    """What makes an observation unusable."""
    found = []
    check = lambda ok, message: None if ok else found.append(message)
    check(row.get("form") in FORMS, f"form {row.get('form')!r} is unknown")
    check(row.get("basis") in ("coded", "stated", "researched", "photo"), f"basis {row.get('basis')!r} is unknown")
    check(bool(row.get("evidence")), "it has no evidence")
    kind = row.get("kind")
    region = row.get("region")
    if kind in ("colour", "pattern"):
        unknown = [c for c in row.get("colours", []) if c not in COLOURS]
        check(not unknown, f"colours {unknown} are unknown")
        check(region in REGIONS or region is None and kind == "pattern" or region == "listed", f"body part {region!r} is unknown")
        lacking = set().union(*(MISSING_PARTS.get(c, set()) for c in record["categories"])) if record["categories"] else set()
        if region in LIMBS and not any(region in LIMBS_OF.get(c, ()) for c in record["categories"]): lacking.add(region)
        check(region not in lacking, f"a {record['categories'][0] if record['categories'] else 'animal'} has no {region}")
    if kind == "colour":
        check(bool(row.get("colours")), "it names no colour")
        check(not row.get("edge") or region in FIN_REGIONS | {"claws", "legs", "arms", "disc", "column", "mantleEdge", "rhinophores", "gillPlume", "cerata"}, f"an edge colour on {region}")
    elif kind == "pattern":
        check(row.get("pattern") in KINDS, f"pattern {row.get('pattern')!r} is unknown")
        check(row.get("direction") in DIRECTIONS | {None}, f"direction {row.get('direction')!r} is unknown")
        check(not row.get("direction") or row.get("pattern") == "stripes", f"{row.get('pattern')} with a direction")
        count = row.get("count")
        check(count is None or len(count) == 2 and 1 <= count[0] <= count[1] <= 60, f"count {count} is impossible")
    elif kind in ("feature", "shape", "habitat", "behaviour"):
        allowed = {"feature": FEATURES, "shape": SHAPES, "habitat": HABITATS, "behaviour": BEHAVIOURS}[kind]
        check(row.get("value") in allowed, f"{kind} {row.get('value')!r} is unknown")
        check(kind != "feature" or can_have(row.get("value"), record), f"a {record['categories'][0] if record['categories'] else 'animal'} with {row.get('value')}")
    else:
        found.append(f"kind {kind!r} is unknown")
    for evidence in row.get("evidence", []):
        if "research" not in evidence:
            check(bool(evidence.get("field")), "its evidence names no source field")
            if row.get("basis") == "stated" and "span" in evidence:
                check(len(evidence["span"]) == 2 and 0 <= evidence["span"][0] < evidence["span"][1], f"its span {evidence['span']} is impossible")
    return found


def validate_rows(records, mined):
    """(errors, warnings). An error keeps one observation out; the rest of the species stays usable."""
    by_id, names = {r["id"]: r for r in records}, {r["scientificName"] for r in records}
    errors, warnings, seen = [], [], set()
    for row in mined:
        where = f"{row.get('name')} ({row.get('id')})"
        record = by_id.get(row.get("id"))
        if record is None:
            errors.append(f"{where}: this ID is not in the catalogue"); continue
        if row["id"] in seen: errors.append(f"{where}: listed twice")
        seen.add(row["id"])
        if record["scientificName"] != row["name"]: errors.append(f"{where}: the catalogue calls it {record['scientificName']}")
        key = source_key(record)
        expected = f"{ {'fb': 'FishBase', 'slb': 'SeaLifeBase'}[key[0]]}:SpecCode:{key[1]}" if key else None
        if not str(row.get("source")).startswith(("Wikipedia:", "FishBase:Keys:", "iNaturalist:")) and row.get("source") != expected: errors.append(f"{where}: read from {row.get('source')}, but its record cites {expected}")
        if str(row.get("source")).startswith("Wikipedia:") and right_articles(row, names) != row: errors.append(f"{where}: read from an article about another species: {row['source']}")
        good = STILL_GOOD if str(row.get("source")).startswith("Wikipedia:") else {READER}
        if row.get("reader") not in good and "photographer" not in row: errors.append(f"{where}: read by an older version of describe.py; run mine")
        known = set()
        for n, item in enumerate(row["observations"]):
            errors += [f"{where}: observation {n}: {e}" for e in row_errors(item, record)]
            if identity(item) in known: errors.append(f"{where}: observation {n}: the same observation twice")
            known.add(identity(item))
        if row.get("damaged"): warnings.append(f"{where}: damaged source text not used: {', '.join(row['damaged'])}")
        for dispute in resolve(row["observations"])[1]:
            warnings.append(f"{where}: disputed {dispute['region']} colour ({dispute['form']}): " + " / ".join("+".join(c) for c in dispute["colours"]))
        largest = record.get("maximumSizeCentimeters")
        for variant in record["appearanceVariants"]:
            if largest and (variant.get("maximumSizeCentimeters") or 0) > largest: errors.append(f"{where}: its {variant['id']} form is larger than the species")
    return errors, warnings


def validate(options):
    records = catalogue()
    errors, warnings = validate_rows(records, read_lines(OBSERVATIONS))
    for path in (ARTICLES, KEYS, TRANSLATED, PHOTOS):
        more = validate_rows(records, read_lines(path))
        errors += more[0]; warnings += more[1]
    titles = json.loads(KEY_TITLES.read_text(encoding="utf-8"))["keys"] if KEY_TITLES.exists() else {}
    errors += [f"{row['name']}: key {e['key']} is not in {KEY_TITLES.name}" for row in read_lines(KEYS) for o in row["observations"] for e in o["evidence"] if str(e["key"]) not in titles]
    errors += [f"{row['name']}: language {e['language']!r} is unknown" for row in read_lines(TRANSLATED) for o in row["observations"] for e in o["evidence"] if e["language"] not in LANGUAGES]
    names = {r["id"]: r["scientificName"] for r in records}
    ids = Counter(r["id"] for r in records)
    errors += [f"catalogue: {i} is used by {n} species" for i, n in ids.items() if n > 1]
    for record in records:
        low, high = record.get("minimumDepthMeters"), record.get("maximumDepthMeters")
        if low is not None and high is not None and low > high: errors.append(f"{record['scientificName']}: depth {low}-{high} m is the wrong way round")
        if (record.get("maximumSizeCentimeters") or 1) <= 0: errors.append(f"{record['scientificName']}: size {record['maximumSizeCentimeters']} cm")
        if (record.get("taxonomy") or {}).get("genus") not in (None, record["scientificName"].split(" ")[0]): errors.append(f"{record['scientificName']}: its genus is recorded as {record['taxonomy']['genus']}")
        for text in audit_traits.damaged_text(record): warnings.append(f"{record['scientificName']}: {text['field']} looks cut off or damaged: {text['text'][:80]}")
        for text in audit_traits.contradictions(record): warnings.append(f"{record['scientificName']}: {text}")
    for path in research_files():
        try:
            evidence = json.loads(path.read_text(encoding="utf-8"))
            problems = trait_evidence.errors(evidence, names)
        except ValueError as error:
            problems = [f"can't be read: {error}"]
        errors += [f"{path.name}: {p}" for p in problems]
        if not problems:
            if path.stem != evidence["speciesID"]: errors.append(f"{path.name}: the file is named after another species than {evidence['speciesID']}")
            for n, trait in enumerate(evidence["traits"]):
                if trait["value"] and trait["trait"] not in ("similar_species", "size", "depth", "life_stage_appearance", "correction") and not researched_rows(trait):
                    warnings.append(f"{path.name}: traits[{n}]: the search has no term for {trait['value']!r}")
    errors += verification.errors(verification.register(), verification.leads())
    _, _, refused, _ = assemble()
    errors += [f"{name}: listed for integration, but {reason}" for name, reason in refused]
    show = lambda title, items: print(f"{title}: {len(items)}" + "".join(f"\n  {i}" for i in (items if options.all else items[:20])) + (f"\n  … {len(items) - 20} more (--all)" if len(items) > 20 and not options.all else ""))
    show("Errors", errors); show("For scientific review", warnings)
    build(argparse.Namespace(check=True))
    if errors:
        raise SystemExit(1)


# ---------------------------------------------------------------- looking

def status(options):
    register = {row["id"]: row for row in read_lines(REGISTER)}
    chosen = [register[r["id"]] for r in select(catalogue(), options, register)]
    count = lambda key: ", ".join(f"{k} {v}" for k, v in Counter(row[key] for row in chosen).most_common())
    print(f"{len(chosen)} species\n  research: {count('state')}\n  before:   {count('levelBefore')}\n  now:      {count('level')}")
    print("  missing:  " + ", ".join(f"{k} {v}" for k, v in Counter(g for row in chosen for g in row["missing"]).most_common()))
    print(f"  disputed: {sum(bool(row.get('disputed')) for row in chosen)}   awaiting review: {sum(bool(row.get('awaitingReview')) for row in chosen)}")
    for row in chosen[:options.limit or (20 if len(chosen) > 20 else len(chosen))]:
        print(f"  {row['name']}: {row['level']}; missing {', '.join(row['missing']) or 'nothing'}")


def in_words(row):
    form = "" if row["form"] == "main" else f"[{row['form']}] "
    if row["kind"] == "colour":
        return f"{form}{row['region']}{' edge' if row.get('edge') else ''}: {' and '.join(row['colours'])}"
    if row["kind"] == "pattern":
        count = row.get("count")
        parts = ["" if not count else str(count[0]) if count[0] == count[1] else f"{count[0]}-{count[1]}", row.get("direction") or "", " and ".join(row.get("colours", [])), row["pattern"], f"on {row['region']}" if row.get("region") else ""]
        return form + " ".join(p for p in parts if p)
    return f"{form}{row['kind']}: {row['value']}"


def show(options):
    records = catalogue()
    names = {r["id"]: r["scientificName"] for r in records}
    mined = {row["id"]: row for row in read_lines(OBSERVATIONS)}
    articles = {row["id"]: row for row in read_lines(ARTICLES)}
    others = [{row["id"]: row for row in read_lines(path)} for path in (KEYS, TRANSLATED)]
    photos = {row["id"]: row for row in read_lines(PHOTOS)}
    researched, _ = integrated_research(names)
    for record in select(records, options):
        print(f"{record['commonName']} ({record['scientificName']}) {record['id']}\n  record: {', '.join(record['colors']) or 'no colours'}; {', '.join(record['markings']) or 'no markings'}; {'; '.join(audit_traits.words(record)) or 'no features in words'}")
        rows = merged(mined.get(record["id"], {}).get("observations", []) + articles.get(record["id"], {}).get("observations", []) + [o for layer in others for o in layer.get(record["id"], {}).get("observations", [])] + researched.get(record["id"], []))
        rows, aside = set_aside(rows, record)
        for row in rows:
            print(f"  {row['basis']}: {in_words(row)}  <- {', '.join(dict.fromkeys((LANGUAGES.get(e.get('language'), '') + ' Wikipedia ' if 'article' in e else '') + (e.get('field') or e['research']) for e in row['evidence']))}")
        for row in aside:
            print(f"  set aside, a plain description says otherwise or says it better: {in_words(row)}")
        for title, group in zip(("a photograph shows", "a photograph agrees", "a photograph shows otherwise, not used", "a photograph shows, not used"), beside_text(photos.get(record["id"], {}).get("observations", []), rows, record)):
            for row in group: print(f"  {title}: {in_words(row)}")
        for dispute in resolve(rows)[1]:
            print(f"  disputed: {dispute}")


def integrate(options):
    """List research files so the build may use them. Listing is a decision someone makes; it isn't a
    review, and it changes no trait's review status."""
    names = {r["id"]: r["scientificName"] for r in catalogue()}
    listed = {row["file"]: row for row in json.loads(INTEGRATED.read_text(encoding="utf-8"))["files"]} if INTEGRATED.exists() else {}
    for path in options.files:
        path = RESEARCH / path.name
        if not path.exists(): raise SystemExit(f"{path.name} isn't in Data/Identification/Research")
        problems = trait_evidence.errors(json.loads(path.read_text(encoding="utf-8")), names)
        if problems: raise SystemExit(f"{path.name}: {problems[0]}")
        listed[path.name] = {"file": path.name, "species": names[path.stem], "sha256": digest(path)}
    INTEGRATED.write_text(json.dumps({"note": "Research files the build may use. A file that changes after it was listed is refused until it is listed again.", "files": [listed[k] for k in sorted(listed)]}, indent=1) + "\n", encoding="utf-8")
    print(f"{len(options.files)} listed, {len(listed)} in all. Now run: enrich.py build")


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0], formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    for name in ("mine", "articles", "keys", "translated", "photos", "languages", "build", "validate", "status", "show", "integrate"):
        command = commands.add_parser(name)
        if name == "integrate":
            command.add_argument("files", nargs="+", type=Path, help="files in Data/Identification/Research")
        if name in ("mine", "articles", "keys", "translated", "status", "show"):
            for flag in ("--family", "--group", "--missing", "--batch"):
                command.add_argument(flag, choices=sorted(WANTED) if flag == "--missing" else None)
            command.add_argument("--limit", type=int)
            command.add_argument("--species", action="append", default=[]) if name != "show" else command.add_argument("species", nargs="+")
        if name in ("mine", "keys"):
            command.add_argument("--tables", type=Path, default=REPO / "Data/GlobalMarine/FishBase/cache", help="folder that fetch.py filled")
        if name in ("articles", "translated", "languages"):
            command.add_argument("--cache", type=Path, default=REPO / "Data/Identification/cache", help="folder that wikipedia.py filled")
        if name in ("mine", "articles", "keys", "translated"):
            command.add_argument("--again", action="store_true", help="read species again that are already done")
            command.add_argument("--batch-size", type=int, default=500)
            command.add_argument("--date", required=True, help="today, YYYY-MM-DD")
        if name in ("photos", "languages"):
            command.add_argument("--date", required=True, help="the day they were read, YYYY-MM-DD")
        if name == "build":
            command.add_argument("--check", action="store_true")
        if name == "validate":
            command.add_argument("--all", action="store_true")
    options = parser.parse_args(arguments)
    {"mine": mine, "articles": read_articles, "keys": read_keys, "translated": read_translated, "photos": read_photos, "languages": read_languages, "build": build, "validate": validate, "status": status, "show": show, "integrate": integrate}[options.command](options)


if __name__ == "__main__":
    main()
