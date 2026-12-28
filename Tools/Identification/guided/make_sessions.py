#!/usr/bin/env python3
"""Builds the guided-identification session fixtures from the text files beside this script.

  make_sessions.py           writes DiveIDTests/Fixtures/GuidedDevelopment.v2.json and GuidedCheck.v2.json
                             and, for comparing questions about fins (CC-007D), GuidedFins.v1.json,
                             and, for sharks, rays and invertebrates (CC-007E), GuidedOthers.v1.json and GuidedOthersCheck.v1.json
  make_sessions.py --check   fails when a fixture is not what the text files say, or a frozen file changed

The text files are easier to read and correct than the JSON. Docs/GUIDED_IDENTIFICATION.md#measure-it
explains the two sets; Data/Evaluation/GuidedProtocol.v2.json freezes them.
"""
import csv, hashlib, json, pathlib, re, sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[2]
FIXTURES = ROOT / "DiveIDTests" / "Fixtures"
PROTOCOLS = [ROOT / "Data" / "Evaluation" / name for name in ("GuidedProtocol.v2.json", "OthersProtocol.v1.json")]
COLORS = "black white gray brown red orange yellow green blue".split()
CHOICES = {
    "animal": "fish sharkRay eel other".split(), "bodyPlan": "legs shell arms none".split(),
    "shape": "snake long tall flat box leaf lumpy".split(),
    **{t: COLORS for t in ("bodyColor", "tailColor", "finColor", "headColor", "stripeColor", "spotColor", "limbColor")},
    "markings": "stripes spots patches plain".split(), "stripeDirection": "vertical horizontal diagonal".split(),
    "stripeCount": "one few several many".split(), "spotCount": "one few many".split(), "spotPlace": "tail head back side".split(),
    "tailShape": "forked rounded straight pointed".split(), "snout": "long tube short".split(),
    **{t: ["yes", "no"] for t in ("whiskers", "spines", "antennae", "claws")}, "head": "bump horns tufts none".split(),
    "size": "tiny small medium large".split(), "place": "reef sand water seagrass mangrove anemone".split(),
    "activity": "resting hiding buried hovering grazing crawling".split(), "company": "alone pair group".split(),
    "depth": "shallow middle deep".split(), "finTips": "dark white yellow blue none".split(),
    # CC-007E: what is told apart on sharks, rays and invertebrates. Not every one is a question in the app.
    "discShape": "round diamond wide shark".split(), "tailLength": "long short".split(), "tailMarks": "bands white dark plain".split(),
    "width": "small medium large huge".split(), "backFins": "same smaller".split(), "skin": "smooth bumps".split(), "shellKind": "spiral halves ear".split(),
    **{t: ["dark", "white", "none"] for t in ("backFinTip", "tailEdge")}, **{t: ["yes", "no"] for t in ("rough", "limbBands", "seeThrough")},
}
KINDS = "vague short informal broad partial uncertain wrongcolour wronganswer conflict habitat behaviour notsure outside".split()
# "Round" is how a pufferfish or a crab looks; the question offers "tall or round from the side".
SAME = {"round": "tall"}


def rows(path, columns):
    for number, line in enumerate(path.read_text().splitlines(), 1):
        if line.strip() and not line.startswith("#"):
            cells = [cell.strip() for cell in line.split("|")]
            yield number, cells + [""] * (columns - len(cells))


def values(topic, text, where):
    if text in ("", "-"):
        return []
    found = [(value.strip() if value.strip() in CHOICES[topic] else SAME.get(value.strip(), value.strip())) for value in re.split(r"[,+]", text)]
    bad = [value for value in found if value not in CHOICES[topic]]
    if bad:
        raise SystemExit(f"{where}: {topic} has no choice {bad}")
    return list(dict.fromkeys(found))


def animals(path):
    result = {}
    for number, cells in rows(path, 14):
        name, shape, body, tail, fins, head, markings, stripes, spots, end, size, place, activity, company, *extra = cells
        where, truth = f"{path.name}:{number}", {}

        def put(topic, text):
            found = values(topic, text, where)
            if found:
                truth[topic] = found

        for topic, text in [("shape", shape), ("bodyColor", body), ("tailColor", tail), ("finColor", fins), ("headColor", head), ("markings", markings),
                            ("tailShape", end), ("size", size), ("place", place), ("activity", activity), ("company", company)]:
            put(topic, text)
        for text, topics in ((stripes, ("stripeDirection", "stripeColor", "stripeCount")), (spots, ("spotColor", "spotCount", "spotPlace"))):
            # Commas separate the three; within one, "+" or a comma without a space separates values.
            if text not in ("", "-"):
                for topic, part in zip(topics, text.split(", ")):
                    put(topic, part)
        given = dict(item.strip().split("=") for item in ";".join(extra).split(";") if "=" in item)
        kind = given.get("animal", "fish")
        # What anyone would have seen of such an animal, unless the sheet says otherwise.
        usual = {"fish": dict(whiskers="no", spines="no", head="none", snout="short"), "eel": dict(whiskers="no", spines="no", snout="short", head="none", shape="snake"),
                 "sharkRay": dict(whiskers="no", spines="no", head="none"), "other": {}}[kind]
        for topic, text in {**usual, "animal": kind, **given}.items():
            if topic not in truth or topic in given:
                put(topic, text)
        if name in result:
            raise SystemExit(f"{where}: {name} is listed twice")
        result[name] = truth
    return result


PROVENANCE = {
    "fins": "Written by an agent for CC-007D on 2026-12-28, before any question about fins was changed, to compare ways of asking about them. The descriptions are synthetic and no diver wrote them. The answers come "
            "from general field-guide knowledge of the living animals, not from the app's records, so a record can disagree. Not reviewed by a person. Never use as evidence about a species.",
}
PROVENANCE["others"] = PROVENANCE["otherscheck"] = PROVENANCE["fins"].replace("CC-007D", "CC-007E").replace("question about fins was changed, to compare ways of asking about them", "record, ranking or question was changed, to measure sharks, rays and invertebrates")
FIXTURE = {"development": "GuidedDevelopment.v2", "check": "GuidedCheck.v2", "fins": "GuidedFins.v1", "others": "GuidedOthers.v1", "otherscheck": "GuidedOthersCheck.v1"}
PREFIX = {"others": "oth", "otherscheck": "otc"}


def build(which):
    sheet, sessions, used = animals(HERE / f"animals-{which}.txt"), [], set()
    for number, cells in rows(HERE / f"sessions-{which}.txt", 6):
        species, kind, tags, description, wrong, only = cells[:6]
        where = f"sessions-{which}.txt:{number}"
        # "| |" before what the diver remembers: nothing is answered wrongly.
        if kind not in KINDS:
            raise SystemExit(f"{where}: no kind “{kind}”")
        session = {"id": f"{PREFIX.get(which, which[:3])}-{len(sessions) + 1:03d}", "description": description, "tags": [kind] + tags.split(",")}
        if species != "-":
            if species not in sheet:
                raise SystemExit(f"{where}: {species} is not in the animal sheet")
            used.add(species)
            session["species"] = species
        else:
            session["expectedStops"] = ["outsideCatalogue"]
        if wrong:
            session["wrong"] = {}
            for item in wrong.split(";"):
                topic, choice = item.strip().split("=")
                session["wrong"][topic] = values(topic, choice, where)
                if set(session["wrong"][topic]) & set(sheet[species].get(topic, [])):
                    raise SystemExit(f"{where}: the wrong answer is right")
        if only:
            session["knowsOnly"] = [] if only == "none" else only.split(",")
            if any(topic not in CHOICES for topic in session["knowsOnly"]):
                raise SystemExit(f"{where}: unknown topic")
        sessions.append(session)
    missing = set(sheet) - used
    if missing:
        raise SystemExit(f"{which}: no session for {sorted(missing)}")
    return {
        "schemaVersion": 1, "suiteID": f"guided-{which}.{FIXTURE[which][-2:]}",
        "provenance": PROVENANCE.get(which) or "Written by an agent for CC-007B on 2026-12-28, before the ranking was changed. The descriptions are synthetic and no diver wrote them. The answers come "
                      "from general field-guide knowledge of the living animals, not from the app's records, so a record can disagree. Not reviewed by a person. Never use as evidence about a species.",
        "species": sheet, "scenarios": sessions}


def text(value):
    return json.dumps(value, ensure_ascii=False, indent=1) + "\n"


def main():
    names = {row["scientificName"]: row["family"] for row in csv.DictReader(open(ROOT / "exports/species/species_master_export.csv"))}
    built = {which: build(which) for which in FIXTURE}
    families = {}
    for which, fixture in built.items():
        absent = [name for name in fixture["species"] if name not in names]
        if absent:
            raise SystemExit(f"{which}: not in the catalogue: {absent}")
        families[which] = {names[name] for name in fixture["species"]}
    shared = families["development"] & families["check"]
    problems = []
    for which, fixture in built.items():
        path = FIXTURES / f"{FIXTURE[which]}.json"
        if "--check" in sys.argv:
            if not path.exists() or path.read_text() != text(fixture):
                problems.append(f"{path.name} is out of date")
        else:
            path.write_text(text(fixture))
        print(f"{which}: {len(fixture['species'])} species, {len(fixture['scenarios'])} sessions")
    print("families in both sets:", ", ".join(sorted(shared)) or "none")
    both = set(built["others"]["species"]) & set(built["otherscheck"]["species"])
    if both:
        problems.append(f"in both CC-007E sets: {sorted(both)}")
    for protocol in filter(pathlib.Path.exists, PROTOCOLS):
        for name, digest in json.loads(protocol.read_text())["fixtureSHA256"].items():
            if hashlib.sha256((FIXTURES / name).read_bytes()).hexdigest() != digest:
                problems.append(f"{name} changed after it was frozen")
    if problems:
        raise SystemExit("\n".join(problems))


if __name__ == "__main__":
    main()
