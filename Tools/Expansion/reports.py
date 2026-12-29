"""The tables and the two generated texts of CC-007I, from the staged data and the catalogue."""
import csv
import io
import json
from collections import Counter

import enrich
import expansion as X

ILLUSTRATION = ("Ready for future illustration consideration", "Requires further scientific verification", "Requires owner review", "Unsuitable for illustration until corrected")
REJECTED = X.FOLDER / "Rejected.txt"
FEATURE_WORDS = {"fiveArms": "five arms", "manyArms": "more than five arms", "longArms": "long, thin arms", "shortArms": "short or thick arms", "cushion": "hardly any arms", "smoothSkin": "smooth surface",
                 "bumpySkin": "bumps or knobs", "longSpines": "spines", "longTentacles": "long tentacles", "shortTentacles": "short tentacles", "carpet": "like a carpet", "feathery": "fine and fluffy",
                 "bubbleTips": "tentacle tips like bubbles", "hostsFish": "fish live in it", "hostsShrimp": "shrimps or crabs live in it", "oneBigClaw": "one claw much bigger", "hairy": "hairy legs or claws",
                 "carriesAnemone": "sea anemones on its shell"}


def table(header, rows):
    out = io.StringIO()
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow(header)
    writer.writerows(rows)
    return out.getvalue()


def looks_text(entry):
    parts = [("edge or tips of the " if edge else "") + (part if part != "body" else "whole") + ": " + ", ".join(colours) for part, edge, colours in X.colours_of(entry)]
    for row in X.patterns_of(entry):
        parts.append(" ".join(filter(None, [" and ".join(row.get("colours", [])), row["pattern"], f"on the {row['region']}" if "region" in row else "", f"({row['direction']})" if "direction" in row else ""])))
    return "; ".join(parts)


def feature_text(entry):
    return "; ".join(FEATURE_WORDS.get(f, enrich.FEATURES.get(f, f) if isinstance(enrich.FEATURES, dict) else f) for f in X.words_of(entry, "f"))


def pages(entry, sources):
    """The pages that say what it looks like; the tables of SeaLifeBase and FishBase don't."""
    return [k for k in entry["s"].split() if k != "b"]


def state(entry, record, sources):
    """(illustration state, why)"""
    source = X.source_of(entry["name"], sources)
    if not X.evidence_enough(entry):
        return ILLUSTRATION[3], "Too little is known of its looks."
    if source is None or source["accepted"] != entry["name"] or "n" in entry:
        why = "Not in SeaLifeBase: name, family and places come from the pages read." if source is None else f"SeaLifeBase lists it as {source['accepted']}." if source["accepted"] != entry["name"] else entry["n"]
        return ILLUSTRATION[2], why
    if "u" in entry or len(pages(entry, sources)) < 1 or record["maximumSizeCentimeters"] is None:
        return ILLUSTRATION[1], entry.get("u") or "No size was found."
    return ILLUSTRATION[0], ""


def rejected():
    group = outcome = reason = None
    for number, line in enumerate(REJECTED.read_text(encoding="utf-8").splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("== "):
            group, outcome, reason = [p.strip() for p in line[3:].split("|")]
            continue
        name, _, own = (p.strip() for p in line.partition("|"))
        yield group, name, outcome, own or reason


def markdown(header, rows):
    return ["| " + " | ".join(header) + " |", "|" + "|".join("---:" if i and all(str(r[i]).replace(",", "").replace("%", "").strip().isdigit() for r in rows) else "---" for i in range(len(header))) + "|"] + ["| " + " | ".join(map(str, r)) + " |" for r in rows]


def coverage(catalogue, entries, records):
    n = lambda v: f"{v:,}"
    share = lambda some, all_: f"{100 * some / all_:.0f}%"
    groups = Counter(r["categories"][0] for r in catalogue)
    classes = Counter((r.get("taxonomy") or {}).get("taxonomicClass") or "Not recorded" for r in catalogue)
    areas, habitats = Counter(a for r in catalogue for a in r["subregions"]), Counter(h for r in catalogue for h in r["habitats"])
    fishlike = {"fish", "eel", "seahorse", "shark", "ray", "turtle"}
    issues = {}
    with open(X.REPO / "exports/species/species_data_issues.csv", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            issues.setdefault(row["issueCategory"], set()).add(row["speciesId"])
    looks = json.loads((X.PACK / "Enrichment.json").read_text())["species"]
    missing = [("English name", sum(r["commonName"] == r["scientificName"] for r in catalogue)), ("Colour in the record", sum(not r["colors"] for r in catalogue)),
               ("Colour or marking in the record or the search evidence", sum(not r["colors"] and not r["markings"] and not any(f.get("c") or f.get("p") for f in looks.get(r["id"], [])) for r in catalogue)),
               ("Sentence on what tells it apart", sum(not r["distinguishingFeatures"] for r in catalogue)), ("Largest size", sum(r["maximumSizeCentimeters"] is None for r in catalogue)),
               ("Depth", sum(r["maximumDepthMeters"] is None for r in catalogue)), ("Habitat", sum(not r["habitats"] for r in catalogue)), ("Places", sum(not r["subregions"] for r in catalogue))]
    names = Counter(X.normal(r["commonName"]) for r in catalogue)
    science = Counter(X.epithet_key(r["scientificName"]) for r in catalogue)
    alias = Counter(X.normal(a) for r in catalogue for a in set(r["aliases"]))
    numbers = Counter(s["stableSourceID"] for r in catalogue for s in r["dataSources"] if ":SpecCode:" in s["stableSourceID"])
    open_questions = json.loads((X.REPO / "Data/GlobalMarine/Corrections.json").read_text())
    synonyms = sum(any(a[:1].isupper() and a.split()[0] != r["scientificName"].split()[0] and len(a.split()) == 2 and a.split()[1][:4] == r["scientificName"].split()[1][:4] for a in r["aliases"]) for r in catalogue)
    out = ["# What the catalogue covers, and what the staged species add", "", "Written by `python3 Tools/Expansion/expansion.py reports`. The first part is the baseline of CC-007I, after its corrections; the second is the staged set, which isn't in the app.", "",
           "## Today", "", f"- **{n(len(catalogue))} species**, {n(len({r['scientificName'] for r in catalogue}))} different scientific names, {n(sum(v for k, v in groups.items() if k not in fishlike))} of them invertebrates.",
           f"- **Sea stars, sea anemones and hermit crabs: {sum('hermit' in r['commonName'].lower() or r['categories'][0] in ('sea star', 'sea anemone') for r in catalogue)}.**", "", "### By animal group", ""]
    out += markdown(["Group", "Species"], [(k, n(v)) for k, v in groups.most_common()])
    out += ["", "### By class", ""] + markdown(["Class", "Species"], [(k, n(v)) for k, v in classes.most_common()])
    out += ["", "### By FAO area", "", "A species counts in every area it lives in.", ""] + markdown(["Area", "Species"], [(k, n(v)) for k, v in areas.most_common()])
    out += ["", "### By habitat", ""] + markdown(["Habitat", "Species"], [(k, n(v)) for k, v in habitats.most_common()])
    out += ["", "### What is missing", ""] + markdown(["Not recorded", "Species", "Share"], [(k, n(v), share(v, len(catalogue))) for k, v in missing])
    out += ["", "### Names and duplicates", "", f"- Records that share a common name, ignoring hyphens and capitals: {sum(v for v in names.values() if v > 1)}. That share a scientific name or a spelling of it: {sum(v for v in science.values() if v > 1)}. That share a source number: {sum(v for v in numbers.values() if v > 1)}.",
            f"- Other names carried by more than one species: {sum(v > 1 for v in alias.values())}. The search treats these as names of a group.", f"- Records that list an older scientific name: {synonyms} by a rough count (another genus, the same species word).",
            f"- Records with a question still open after this pass: {len({r['speciesID'] for s in open_questions['sets'] for r in s['open'] if r['disposition'] == 'held'})}. See the [register](CorrectionRegister.md).",
            "- The other gaps, species by species: [species_data_issues.csv](../../../exports/species/species_data_issues.csv).", "", "No record was changed for any of these gaps: this pass corrects only the approved questions.", ""]
    out += ["## The staged species", "", f"**{len(records)} species**, all drafts, none in the app.", ""]
    rows = []
    for group in X.GROUPS:
        own = [(e, r) for e, r in zip(entries, records) if e["group"] == group]
        has = lambda test: sum(bool(test(e, r)) for e, r in own)
        rows.append((group.capitalize() + "s", len(own), has(lambda e, r: X.colours_of(e)), has(lambda e, r: X.patterns_of(e)), has(lambda e, r: X.words_of(e, "f")), has(lambda e, r: r["maximumSizeCentimeters"]), has(lambda e, r: r["maximumDepthMeters"] is not None),
                     has(lambda e, r: r["similarSpecies"]), has(lambda e, r: r["commonName"] != r["scientificName"]), has(lambda e, r: "u" in e)))
    out += markdown(["Group", "Species", "Colour", "Marking", "Feature", "Size", "Depth", "Look-alikes", "English name", "Uncertainty noted"], rows + [("All", *(sum(r[i] for r in rows) for i in range(1, 10)))])
    out += ["", "### Where they live", ""] + markdown(["Area", "Staged", "Today"], [(k, v, n(areas[k])) for k, v in Counter(a for r in records for a in r["subregions"]).most_common()])
    used = Counter((e["group"], f) for e in entries for f in X.words_of(e, "f"))
    out += ["", "### Traits the new words and questions rest on", "", "A trait was added only where staged records have it.", ""] + markdown(["Group", "Trait", "Species"], [(g, FEATURE_WORDS.get(f, f), v) for (g, f), v in sorted(used.items(), key=lambda i: (list(X.GROUPS).index(i[0][0]), -i[1])) if f in FEATURE_WORDS])
    return "\n".join(out) + "\n"


def taxonomy(entries, records, sources, catalogue, found):
    out = ["# Taxonomy and duplicate checks", "", "Written by `python3 Tools/Expansion/expansion.py reports`.", "",
           "Names were checked against the pinned SeaLifeBase and FishBase v26.06 tables, which carry WoRMS numbers (AphiaID). WoRMS itself can't be reached from the cloud session, so **nothing here was compared with WoRMS as it is today**.", "", "## Result", ""]
    how = Counter()
    for e in entries:
        s = X.source_of(e["name"], sources)
        how["Accepted under the same name" if s and s["accepted"] == e["name"] else "Listed under another name" if s else "Not in SeaLifeBase"] += 1
    out += markdown(["In the pinned tables", "Species"], list(how.items()))
    out += ["", f"- With a WoRMS number: {sum(bool(r['taxonomy']['wormsAphiaID']) for r in records)} of {len(records)}.", f"- Problems left after the checks below: **{len(found)}**.", f"- Catalogue species that share a name, spelling, synonym, source number or ID with a staged one: **0**.", "",
            "## Names that differ from SeaLifeBase", "", "The staged name is the one the pages read use now. The older name is kept as another name, so a search for it still works.", ""]
    out += markdown(["Staged as", "SeaLifeBase has", "Group"], [(f"*{e['name']}*", f"*{s['accepted']}*", e["group"]) for e in entries if (s := X.source_of(e["name"], sources)) and s["accepted"] != e["name"]])
    out += ["", "## Not in SeaLifeBase", "", "Their family, authority and places come from the pages read, and they have no WoRMS number here. **Check these seven first.**", ""]
    out += markdown(["Species", "Family", "Places from the pages read"], [(f"*{e['name']}*", r["taxonomy"]["family"], ", ".join(r["subregions"])) for e, r in zip(entries, records) if X.source_of(e["name"], sources) is None])
    out += ["", "## Species that need a decision about their name", "", "- ***Acanthaster planci***: staged as one species, as SeaLifeBase has it. Some authors split off the Pacific form (*A. solaris*) and the eastern Pacific one (*A. ellisii*). This pass read nothing that tells them apart by sight.",
            "- ***Radianthus***: SeaLifeBase still calls these *Heteractis*. *Heteractis aurora* keeps its name.", "- ***Exaiptasia diaphana***: SeaLifeBase also ties *Exaiptasia* to *Andresia*, another animal. That link was ignored.",
            "- **Tube anemones** (Ceriantharia) are not sea anemones and were left out.", "", "## Rules every staged record passes", "",
            "`python3 Tools/Expansion/expansion.py check` applies them and fails on the first set that breaks one.", "",
            "- Its scientific name, its spelling without the ending, its synonyms, its ID and its source number are new to the catalogue and to the set.", "- Its common name and other names belong to no other species.",
            "- It passes the catalogue's own validator and risk rules: ranges, units, places, known words.", "- Its measurement suits its group: no total length for a sea star, an anemone or a hermit crab.",
            "- Its traits fit its group and don't contradict each other: not five arms and more than five, not smooth and spiny.", "- A sea star has a number of arms or is a cushion.", "- It has a colour or marking, a feature or marking, and a sentence that tells it apart. Without them it isn't staged.",
            "- It has a source and a place, no picture, and is a draft.", "", "## Candidates not staged", ""]
    rows = list(rejected())
    out += markdown(["Outcome", "Candidates"], Counter(r[2] for r in rows).most_common())
    out += ["", "Each one with its reason: [RejectedCandidates.csv](RejectedCandidates.csv). \"Reserve\" means possible later, not refused."]
    return "\n".join(out) + "\n"


def corrected():
    """Every catalogue species this pass corrected, for the illustration side. Reads Codex's folders, changes nothing."""
    review = X.REPO / "Reports/IllustrationReview/CX-008"
    pictures = {p.name: p.parents[2].name for p in sorted(review.glob("*/exports/contract/*"))}
    pilots = {p.name for p in (X.REPO / "Data/SpeciesIllustrations/Records").glob("*")}
    rows = []
    for correction in next(s for s in json.loads((X.REPO / "Data/GlobalMarine/Corrections.json").read_text())["sets"] if s["id"] == "CC-007I")["corrections"]:
        i, impact = correction["speciesID"], correction["illustrationImpact"]
        batch = pictures.get(i) or ("pilot" if i in pilots else "")
        unaffected = impact.startswith("None")
        if not batch:
            review_needed, again = "No picture yet: use the corrected record", "Not applicable"
        elif unaffected:
            review_needed, again = "No", "No"
        else:
            review_needed, again = "Yes: Codex compares the picture with the corrected detail", "Only if the picture shows the old detail"
        for change in correction["changes"]:
            show = lambda v: "; ".join(v) if isinstance(v, list) else "" if v is None else str(v)
            rows.append((i, correction["scientificName"], correction["commonName"], correction["request"], change["field"], show(change.get("from")), show(change.get("to")), correction["reason"], batch, "no" if unaffected else impact, review_needed, again))
    return table(["speciesId", "scientificName", "commonName", "request", "field", "before", "now", "nature", "pictureInBatch", "pictureMayBeAffected", "reviewRequired", "regenerationRecommended"], rows)


def outputs():
    entries, records, observed = X.assemble()
    sources, catalogue = json.loads(X.SOURCES.read_text()), json.loads((X.PACK / "Creatures.json").read_text())
    mine = {r["id"] for r in records}
    catalogue = [r for r in catalogue if r["id"] not in mine]
    found = X.problems(entries, records, observed, catalogue)
    both = list(zip(entries, records))
    roster = table(["speciesId", "scientificName", "commonName", "group", "status", "family", "largestSizeCm", "measurement", "depthMinM", "depthMaxM", "faoAreas", "pagesRead", "eligibleForConfidentMatch", "uncertainty"],
                   [(r["id"], r["scientificName"], r["commonName"], e["group"], "staged draft", r["taxonomy"]["family"], r["maximumSizeCentimeters"], (r["measurements"] or {}).get("type"), r["minimumDepthMeters"], r["maximumDepthMeters"], "; ".join(r["subregions"]),
                     len(e["s"].split()), "yes" if X.evidence_enough(e) else "no", e.get("u", "")) for e, r in both])
    register = table(["speciesId", "scientificName", "source", "title", "url", "revision", "retrieved", "licence", "usedFor", "verification"],
                     [(r["id"], r["scientificName"], s["sourceName"], s["citationReference"] or "", s["sourceURL"], s["stableSourceID"].partition("@")[2], s["accessedDate"][:10], s["sourceLicense"] or "not stated; facts only", "; ".join(s["reviewedFields"]),
                       "machine-extracted from the pinned table" if ":SpecCode:" in s["stableSourceID"] else "read by an agent; no person has checked it") for _, r in both for s in r["dataSources"]])
    refused = table(["scientificName", "group", "outcome", "reason"], [(name, group, outcome, reason) for group, name, outcome, reason in rejected()])
    states = [state(e, r, sources) for e, r in both]
    handover = table(["speciesId", "scientificName", "commonName", "group", "state", "why", "looks", "features", "whatTellsItApart", "variation", "uncertainty", "sources"],
                     sorted(((r["id"], r["scientificName"], r["commonName"], e["group"], s, why, looks_text(e), feature_text(e), " ".join(X.sentences(e, "t")), e.get("v", ""), e.get("u", ""), " ; ".join(d["sourceURL"] for d in r["dataSources"])) for (e, r), (s, why) in zip(both, states)),
                            key=lambda row: (ILLUSTRATION.index(row[4]), list(X.GROUPS).index(row[3]), row[1])))
    return {"ExpansionRoster.csv": roster, "SourceRegister.csv": register, "RejectedCandidates.csv": refused, "IllustrationHandover.csv": handover,
            "CorrectedSpecies.csv": corrected(), "IdentificationCoverage.md": coverage(catalogue, entries, records), "TaxonomyValidation.md": taxonomy(entries, records, sources, catalogue, found)}, Counter(s for s, _ in states)


def write():
    files, states = outputs()
    X.REPORTS.mkdir(parents=True, exist_ok=True)
    for name, text in files.items():
        (X.REPORTS / name).write_text(text, encoding="utf-8")
    print(f"wrote {', '.join(files)}")
    for name, count in states.items():
        print(f"  {name}: {count}")
    return 0
