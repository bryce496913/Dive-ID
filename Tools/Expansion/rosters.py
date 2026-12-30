"""The registers of a staged set that is not active yet (set 2 onwards), from its data and the catalogue."""
from collections import Counter, defaultdict
import json

import expansion as X
import reports as R

# How to draw it so that what tells it apart shows. A suggestion for Codex, nothing a source says.
VIEW = {"nudibranch": "From above and a little to one side, head to the left, so the horns, the gills or growths on the back, and the edge all show.",
        "mantis shrimp": "From the side and a little above, head to the left, so the eyes, the folded front arms and the opened tail fan all show."}
FEATURES = {"gillPlume": "feathery gill tuft on the back", "cerata": "finger-like growths on the back", "clubs": "front arms like clubs", "spears": "front arms like spears", "frill": "wavy edge", "bumpySkin": "bumps",
            "transparent": "partly see-through", "hairy": "furry look"}
TITLES = {"nudibranch": "Nudibranchs", "mantis shrimp": "Mantis shrimps"}


def looks_like(entries, catalogue):
    """Pairs a source tells apart, and pairs whose recorded looks overlap though no source compares them."""
    told, near = [], []
    known = {r["scientificName"] for r in catalogue} | {e["name"] for e in entries}
    for e in entries:
        told += [(e["name"], other, how, "yes" if other in known else "no") for other, how in X.look_alikes(e)]
    pairs = {frozenset((a, b)) for a, b, _, _ in told}
    body = {e["name"]: {c for part, edge, colours in X.colours_of(e) if part == "body" for c in colours} for e in entries}
    kinds = {e["name"]: {p["pattern"] for p in X.patterns_of(e)} for e in entries}
    features = {e["name"]: set(X.words_of(e, "f")) & {"gillPlume", "cerata", "clubs", "spears", "bumpySkin"} for e in entries}
    for i, a in enumerate(entries):
        for b in entries[i + 1:]:
            m, n = a["name"], b["name"]
            if a["group"] != b["group"] or frozenset((m, n)) in pairs or not body[m] or not body[n]:
                continue
            shared = body[m] & body[n]
            if len(shared) * 2 > len(body[m] | body[n]) and kinds[m] & kinds[n] and features[m] == features[n]:
                near.append((m, n, ", ".join(sorted(shared)), ", ".join(sorted(kinds[m] & kinds[n]))))
    return told, near


def taxonomy(entries, records, sources, names, found):
    register = json.loads(R.REGISTER.read_text(encoding="utf-8"))["source"]
    both = [(e, r, *R.standing(e, r, sources, names)) for e, r in zip(entries, records)]
    count = Counter(e["group"] for e in entries)
    out = [f"# Names and families of set {X.NUMBER}", "", f"Written by `python3 Tools/Expansion/expansion.py --set {X.NUMBER} reports`.", "",
           f"Every name was checked against the names, numbers, families and orders WoRMS accepts, as published in the [OBIS and GBIF species grids]({register['url']}), release {register['release']}. WoRMS' own site can't be reached from the cloud session, so its remarks on why a name was changed were not read. An agent did this. No person has reviewed any of these species.", "",
           "## Result", "", f"{len(entries)} species: " + ", ".join(f"{n} {TITLES[g].lower()}" for g, n in count.items()) + ".", ""]
    out += R.markdown(["Status", "Species"], Counter(s for _, _, s, _ in both).most_common())
    out += ["", f"- Accepted by WoRMS under the name used here: **{sum(s != 'Not the accepted name' for _, _, s, _ in both)} of {len(both)}**.",
            f"- Problems left after `expansion.py --set {X.NUMBER} check`, duplicates and names shared with the catalogue included: **{len(found)}**.", "",
            "## Orders", "", "WoRMS keeps the dorids (with a gill tuft) in the order Doridida and the others in Nudibranchia. Both are nudibranchs to divers and in the app. Sea hares, sap-sucking slugs and headshield slugs are other orders, and none is in this set.", ""]
    out += R.markdown(["Order", "Species"], Counter(r["taxonomy"]["order"] for r in records).most_common()) + [""]
    for title, wanted, note in (("Missing from SeaLifeBase", "Accepted; missing from SeaLifeBase", "Places come from the grids, and depth or size only from a page that gives it."),
                                ("Older name in SeaLifeBase", "Accepted; SeaLifeBase uses an older name", "The older name stays as another name, so a search for it works."),
                                ("Family reclassified", "Accepted; family reclassified", "The family is the one WoRMS has now."),
                                ("Disputed species complex", "Accepted; disputed species complex", ""), ("Not the accepted name", "Not the accepted name", "")):
        rows = [(f"*{e['name']}*", r["commonName"], r["taxonomy"]["family"], names[e["name"]]["aphiaID"], names[e["name"]]["cells"], detail) for e, r, s, detail in both if s == wanted]
        if rows:
            out += ["## " + title, ""] + ([note, ""] if note else []) + R.markdown(["Species", "Common name", "Family", "AphiaID", "Grid cells with records", "Detail"], rows) + [""]
    out += ["## Uncertainty written in the records", ""] + R.markdown(["Species", "Note"], [(f"*{e['name']}*", e["u"]) for e in entries if "u" in e]) + [""]
    out += ["## Species not staged", ""] + R.markdown(["Outcome", "Species"], Counter(r[2] for r in R.rejected()).most_common()) + ["", "Each with its reason: [RejectedCandidates.csv](RejectedCandidates.csv)."]
    return "\n".join(out) + "\n"


def lookalikes(entries, catalogue):
    told, near = looks_like(entries, catalogue)
    out = ["## Pairs the records tell apart", "", "From the `similarSpecies` of each record. Its page shows them.", ""]
    out += R.markdown(["Species", "Looks like", "How it differs", "In the app or staged"], [(f"*{a}*", f"*{b}*", how, there) for a, b, how, there in told])
    out += ["", "## Pairs whose recorded looks overlap", "", "Same main colours, the same kind of markings and the same parts, and no page read compares them. Only another part, size or place separates these, and the app must not be sure of either.", ""]
    out += R.markdown(["Species", "And", "Shared colours", "Shared markings"], [(f"*{a}*", f"*{b}*", c, k) for a, b, c, k in near])
    return "\n".join(out) + "\n"


def outputs():
    entries, records, observed = X.assemble()
    sources, names = json.loads(X.SOURCES.read_text(encoding="utf-8")), json.loads(R.REGISTER.read_text(encoding="utf-8"))["species"]
    mine = {r["id"] for r in records}
    catalogue = [r for r in json.loads((X.PACK / "Creatures.json").read_text(encoding="utf-8")) if r["id"] not in mine]
    found, both = X.problems(entries, records, observed, catalogue), list(zip(entries, records))
    R.FEATURE_WORDS.update(FEATURES)
    roster = R.table(["speciesId", "scientificName", "commonName", "otherNames", "group", "status", "order", "family", "wormsAphiaID", "taxonomicStatus", "largestSizeCm", "measurement", "depthMinM", "depthMaxM", "faoAreas", "pagesRead", "looks", "features", "eligibleForConfidentMatch", "humanReview", "uncertainty"],
                     [(r["id"], r["scientificName"], r["commonName"], "; ".join(r["aliases"]), e["group"], "staged draft, not active", r["taxonomy"]["order"], r["taxonomy"]["family"], names[e["name"]]["aphiaID"], R.standing(e, r, sources, names)[0],
                       r["maximumSizeCentimeters"], (r["measurements"] or {}).get("type"), r["minimumDepthMeters"], r["maximumDepthMeters"], "; ".join(r["subregions"]), len(e["s"].split()), R.looks_text(e), R.feature_text(e),
                       "yes" if X.evidence_enough(e) else "no", "none", e.get("u", "")) for e, r in both])
    register = R.table(["speciesId", "scientificName", "source", "title", "url", "revision", "retrieved", "licence", "usedFor", "verification", "disagreement"],
                       [(r["id"], r["scientificName"], s["sourceName"], s["citationReference"] or "", s["sourceURL"], s["stableSourceID"].partition("@")[2], s["accessedDate"][:10], s["sourceLicense"] or "not stated; facts only", "; ".join(s["reviewedFields"]),
                         "machine-extracted from the pinned table" if ":SpecCode:" in s["stableSourceID"] or s["stableSourceID"].startswith("WoRMS:") else "read by an agent; no person has checked it", e.get("n", "")) for e, r in both for s in r["dataSources"]])
    refused = R.table(["scientificName", "group", "outcome", "reason"], [(name, group, outcome, reason) for group, name, outcome, reason in R.rejected()])
    states = [R.state(e, r, sources, names) for e, r in both]
    handover = R.table(["speciesId", "scientificName", "commonName", "group", "state", "why", "looks", "features", "whatTellsItApart", "variation", "suggestedView", "uncertainty", "speciesReferences"],
                       sorted(((r["id"], r["scientificName"], r["commonName"], e["group"], s, why, R.looks_text(e), R.feature_text(e), " ".join(X.sentences(e, "t")), e.get("v", ""), VIEW[e["group"]], e.get("u", ""), " ; ".join(d["sourceURL"] for d in r["dataSources"])) for (e, r), (s, why) in zip(both, states)),
                              key=lambda row: (R.ILLUSTRATION.index(row[4]), X.SET["groups"].index(row[3]), row[1])))
    return {"ExpansionRoster.csv": roster, "SourceRegister.csv": register, "RejectedCandidates.csv": refused, "IllustrationHandover.csv": handover,
            "TaxonomyValidation.md": taxonomy(entries, records, sources, names, found)}, lookalikes(entries, catalogue), Counter(s for s, _ in states)


MARK = "<!-- Written by expansion.py reports from here on. -->\n"


def write():
    files, pairs, states = outputs()
    X.REPORTS.mkdir(parents=True, exist_ok=True)
    for name, text in files.items():
        (X.REPORTS / name).write_text(text, encoding="utf-8")
    # What was concluded from them is written by hand above the mark.
    path = X.REPORTS / "LookalikeAnalysis.md"
    before = path.read_text(encoding="utf-8").partition(MARK)[0] if path.is_file() else "# Look-alikes\n\n"
    path.write_text(before + MARK + "\n" + pairs, encoding="utf-8")
    print(f"wrote {', '.join(files)}, LookalikeAnalysis.md")
    for name, count in states.items():
        print(f"  {name}: {count}")
    return 0
