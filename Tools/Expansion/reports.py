"""The registers and texts of CC-007I.1 about the expansion, from its data and the catalogue. CC-007I's own stay as it left them."""
import csv
import io
import json
import re
from collections import Counter

import enrich
import expansion as X

ILLUSTRATION = ("Ready for future illustration consideration", "Requires further scientific verification", "Requires owner review", "Unsuitable for illustration until corrected")
REGISTER = X.FOLDER / "NameRegister.json"
COMPLEXES = {"Acanthaster planci": "One name here for a complex. WoRMS also accepts A. benziei and A. mauritiensis; authors split off a Pacific form too. Nothing read tells them apart by sight."}
FACTS = json.loads((X.FOLDER / "SourceFacts.json").read_text(encoding="utf-8"))["species"]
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


def state(entry, record, sources, names):
    """(illustration state, why)"""
    if not X.evidence_enough(entry):
        return ILLUSTRATION[3], "Too little is known of its looks."
    status, why = standing(entry, record, sources, names)
    if "n" in entry or status in ("Not the accepted name", "Accepted; disputed species complex", "Accepted; family differs between registers"):
        return ILLUSTRATION[2], entry.get("n") or why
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
    out = ["# What the catalogue covers, and what the expansion adds", "", "Written by `python3 Tools/Expansion/expansion.py reports`. The first part is what Release shows; the second is the set that Debug and Internal have beside it.", "",
           "## The approved species", "", f"- **{n(len(catalogue))} species**, {n(len({r['scientificName'] for r in catalogue}))} different scientific names, {n(sum(v for k, v in groups.items() if k not in fishlike))} of them invertebrates.",
           f"- **Sea stars, sea anemones and hermit crabs: {sum('hermit' in r['commonName'].lower() or r['categories'][0] in ('sea star', 'sea anemone') for r in catalogue)}.**", "", "### By animal group", ""]
    out += markdown(["Group", "Species"], [(k, n(v)) for k, v in groups.most_common()])
    out += ["", "### By class", ""] + markdown(["Class", "Species"], [(k, n(v)) for k, v in classes.most_common()])
    out += ["", "### By FAO area", "", "A species counts in every area it lives in.", ""] + markdown(["Area", "Species"], [(k, n(v)) for k, v in areas.most_common()])
    out += ["", "### By habitat", ""] + markdown(["Habitat", "Species"], [(k, n(v)) for k, v in habitats.most_common()])
    out += ["", "### What is missing", ""] + markdown(["Not recorded", "Species", "Share"], [(k, n(v), share(v, len(catalogue))) for k, v in missing])
    out += ["", "### Names and duplicates", "", f"- Records that share a common name, ignoring hyphens and capitals: {sum(v for v in names.values() if v > 1)}. That share a scientific name or a spelling of it: {sum(v for v in science.values() if v > 1)}. That share a source number: {sum(v for v in numbers.values() if v > 1)}.",
            f"- Other names carried by more than one species: {sum(v > 1 for v in alias.values())}. The search treats these as names of a group.", f"- Records that list an older scientific name: {synonyms} by a rough count (another genus, the same species word).",
            f"- Records with a question still open after this pass: {len({r['speciesID'] for s in open_questions['sets'] for r in s['open'] if r['disposition'] == 'held'})}. See the [register](ScientificCorrections.md).",
            "- The other gaps, species by species: [species_data_issues.csv](../../../exports/species/species_data_issues.csv).", "", "No record was changed for any of these gaps: this pass corrects only the questions Codex sent.", ""]
    out += ["## The added species", "", f"**{len(records)} species**, all drafts: in Debug and Internal, never in Release.", ""]
    rows = []
    for group in X.SET["groups"]:
        own = [(e, r) for e, r in zip(entries, records) if e["group"] == group]
        has = lambda test: sum(bool(test(e, r)) for e, r in own)
        rows.append((group.capitalize() + "s", len(own), has(lambda e, r: X.colours_of(e)), has(lambda e, r: X.patterns_of(e)), has(lambda e, r: X.words_of(e, "f")), has(lambda e, r: r["maximumSizeCentimeters"]), has(lambda e, r: r["maximumDepthMeters"] is not None),
                     has(lambda e, r: r["similarSpecies"]), has(lambda e, r: r["commonName"] != r["scientificName"]), has(lambda e, r: "u" in e)))
    out += markdown(["Group", "Species", "Colour", "Marking", "Feature", "Size", "Depth", "Look-alikes", "English name", "Uncertainty noted"], rows + [("All", *(sum(r[i] for r in rows) for i in range(1, 10)))])
    out += ["", "### Where they live", ""] + markdown(["Area", "Added", "Approved"], [(k, v, n(areas[k])) for k, v in Counter(a for r in records for a in r["subregions"]).most_common()])
    used = Counter((e["group"], f) for e in entries for f in X.words_of(e, "f"))
    out += ["", "### Traits the new words and questions rest on", "", "A trait was added only where these records have it.", ""] + markdown(["Group", "Trait", "Species"], [(g, FEATURE_WORDS.get(f, f), v) for (g, f), v in sorted(used.items(), key=lambda i: (X.SET["groups"].index(i[0][0]), -i[1])) if f in FEATURE_WORDS])
    return "\n".join(out) + "\n"


def standing(entry, record, sources, names):
    """(taxonomic status, detail) of a staged species against the world register and the source tables."""
    row, listed = names[entry["name"]], X.source_of(entry["name"], sources)
    plain = lambda name: re.sub(r" \(.*?\)", "", name)
    if plain(row["acceptedName"]) != entry["name"]:
        return "Not the accepted name", f"WoRMS accepts {row['acceptedName']}."
    subgenus = f" WoRMS writes it with a subgenus: {row['acceptedName']}." if "(" in row["acceptedName"] else ""
    if entry["name"] in COMPLEXES:
        return "Accepted; disputed species complex", COMPLEXES[entry["name"]]
    if listed is None:
        return "Accepted; missing from SeaLifeBase", "SeaLifeBase has no page for it. WoRMS accepts it." + subgenus
    if listed["accepted"] != entry["name"]:
        return "Accepted; SeaLifeBase uses an older name", f"SeaLifeBase lists it as {listed['accepted']}, kept here as another name."
    if row["family"] != record["taxonomy"]["family"]:
        return "Accepted; family differs between registers", f"Listed here in {record['taxonomy']['family']}, as FishBase has it and the other fish do. WoRMS: {row['family']}."
    before = FACTS.get(f"{listed['server']}:{listed['code']}", {}).get("family", {}).get("Family")
    if before and before != record["taxonomy"]["family"]:
        return "Accepted; family reclassified", f"SeaLifeBase has {before}; WoRMS has {row['family']}, used here."
    return "Accepted", "The same name in WoRMS and in the source table." + subgenus


def decisions():
    """{species ID: (decision, reason)}, from the owner's activation."""
    path = X.FOLDER / "Activation.json"
    if not path.is_file():
        return {}, None
    decision = json.loads(path.read_text(encoding="utf-8"))
    return {i: "Left out by the decision" for i in decision["exclude"]}, decision


def activation(entries, records, sources, names):
    out, decision = decisions()
    rows = []
    for e, r in zip(entries, records):
        status, detail = standing(e, r, sources, names)
        picture, why = state(e, r, sources, names)
        enough = X.evidence_enough(e)
        rows.append((r["id"], r["commonName"], r["scientificName"], e["group"], names[e["name"]]["aphiaID"], status, detail, "Checked by an agent against WoRMS and the listed sources; no person has reviewed it",
                     "Eligible" if enough else "Too little evidence", picture, "Active as a draft in Debug and Internal" if decision and r["id"] not in out else "Not active", out.get(r["id"], ""), e.get("u", "")))
    return table(["speciesId", "commonName", "scientificName", "group", "wormsAphiaID", "taxonomicStatus", "taxonomicDetail", "verificationStatus", "identificationEligibility", "illustrationEligibility", "activationDecision", "exclusionReason", "uncertainty"], rows)


def taxonomy(entries, records, sources, names, found):
    register = json.loads(REGISTER.read_text(encoding="utf-8"))["source"]
    both = [(e, r, *standing(e, r, sources, names)) for e, r in zip(entries, records)]
    out = ["# Names and families of the 165 added species", "", "Written by `python3 Tools/Expansion/expansion.py reports`.", "",
           f"Every name was checked against the names, numbers and families WoRMS accepts, as published in the [OBIS and GBIF species grids]({register['url']}), release {register['release']}. WoRMS' own site can't be reached from the cloud session, so its remarks on why a name was changed were not read. No person has reviewed any of these species.", "",
           "## Result", ""]
    out += markdown(["Status", "Species"], Counter(s for _, _, s, _ in both).most_common())
    out += ["", f"- Accepted by WoRMS under the name used here: **{sum(s != 'Not the accepted name' for _, _, s, _ in both)} of {len(both)}**. With a WoRMS number: {sum(bool(r['taxonomy']['wormsAphiaID']) for r in records)}.",
            f"- Left out for want of an identity, a settled name or evidence: **{len(decisions()[0])}**.", f"- Problems left after the checks in `expansion.py check`, duplicates included: **{len(found)}**.", ""]
    for title, wanted, note in (("Missing from SeaLifeBase", "Accepted; missing from SeaLifeBase", "Absence from one database doesn't make a species doubtful: WoRMS accepts all of them, and each has records in the grids."),
                                ("Older name in SeaLifeBase", "Accepted; SeaLifeBase uses an older name", "The older name stays as another name, so a search for it works."),
                                ("Family reclassified", "Accepted; family reclassified", "The family is now the one WoRMS has."),
                                ("Family differs between registers", "Accepted; family differs between registers", "Fish follow FishBase in the whole catalogue, so this one does too."),
                                ("Disputed species complex", "Accepted; disputed species complex", "Kept, because the animal is unmistakable and its name is accepted. The record says so."),
                                ("Not the accepted name", "Not the accepted name", "")):
        rows = [(f"*{e['name']}*", r["commonName"], r["taxonomy"]["family"], names[e["name"]]["aphiaID"], names[e["name"]]["cells"], detail) for e, r, s, detail in both if s == wanted]
        if rows:
            out += ["## " + title, "", note, ""] + markdown(["Species", "Common name", "Family", "AphiaID", "Grid cells with records", "Detail"], rows) + [""]
    noted = [(f"*{e['name']}*", e["u"]) for e in entries if "u" in e]
    out += ["## Uncertainty written in the records", "", "Each stays with its record and its illustration entry.", ""] + markdown(["Species", "Note"], noted) + [""]
    out += ["## Places", "", "The grids also count where each species is recorded. An FAO area is added where it has at least 8 cells and 5% of them; an ocean the source table lists is dropped where none of 50 or more cells lies in it. A handful of stray records never adds a place. The rule is `places_from_register` in `expansion.py`.", "",
            "## Candidates never staged", ""] + markdown(["Outcome", "Candidates"], Counter(r[2] for r in rejected()).most_common())
    out += ["", "Each with its reason: [RejectedCandidates.csv](../CC-007I/RejectedCandidates.csv). None was reconsidered in this pass."]
    return "\n".join(out) + "\n"


def outputs():
    entries, records, observed = X.assemble()
    sources, names = json.loads(X.SOURCES.read_text()), json.loads(REGISTER.read_text(encoding="utf-8"))["species"]
    mine = {r["id"] for r in records}
    catalogue = [r for r in json.loads((X.PACK / "Creatures.json").read_text()) if r["id"] not in mine]
    found = X.problems(entries, records, observed, catalogue)
    both = list(zip(entries, records))
    states = [state(e, r, sources, names) for e, r in both]
    handover = table(["speciesId", "active", "scientificName", "commonName", "group", "state", "why", "looks", "features", "whatTellsItApart", "variation", "uncertainty", "ownerDecisionNeeded", "sources"],
                     sorted(((r["id"], "draft" if decisions()[1] and r["id"] not in decisions()[0] else "no", r["scientificName"], r["commonName"], e["group"], s, why, looks_text(e), feature_text(e), " ".join(X.sentences(e, "t")), e.get("v", ""), e.get("u", ""),
                              "yes" if s == ILLUSTRATION[2] else "no", " ; ".join(d["sourceURL"] for d in r["dataSources"])) for (e, r), (s, why) in zip(both, states)),
                            key=lambda row: (ILLUSTRATION.index(row[5]), X.SET["groups"].index(row[4]), row[2])))
    return {"ActivationRegister.csv": activation(entries, records, sources, names), "ExpansionIllustrations.csv": handover,
            "IdentificationCoverage.md": coverage(catalogue, entries, records), "TaxonomyReview.md": taxonomy(entries, records, sources, names, found)}, Counter(s for s, _ in states)


def write():
    files, states = outputs()
    X.REPORTS.mkdir(parents=True, exist_ok=True)
    for name, text in files.items():
        (X.REPORTS / name).write_text(text, encoding="utf-8")
    print(f"wrote {', '.join(files)}")
    for name, count in states.items():
        print(f"  {name}: {count}")
    return 0
