"""What the evidence gained since an earlier commit: species, characteristics and where they came from.

    python3 Tools/Identification/compare_evidence.py --since COMMIT --name CC-007A

It writes Reports/Identification/<name>-evidence.json and <name>-species.md. A species counts as enriched
only if the search can now use something it could not before. The same fact in other words, a fact
its record already had, and a colour listed without its place don't count.
"""
from __future__ import annotations

import argparse
import contextlib
import io
import json
import subprocess
import tarfile
import tempfile
from collections import Counter, defaultdict
from pathlib import Path
from unittest import mock

import audit_traits
import describe
import enrich

REPO = enrich.REPO
OUT = REPO / "Reports/Identification"
LAYERS = [("FishBase and SeaLifeBase", "OBSERVATIONS"), ("English Wikipedia", "ARTICLES"), ("FishBase identification keys", "KEYS"), ("German, French, Spanish and Italian Wikipedia", "TRANSLATED")]
KIND_OF = {"spots": "spots", "stripes": "stripes", "bars": "stripes", "patches": "patches", "blotches": "patches", "saddles": "saddles", "eyespot": "eyespot"}


@contextlib.contextmanager
def files_of(commit):
    """The evidence files as they were."""
    inside = [str(p.relative_to(REPO)) for p in (enrich.FOLDER, enrich.RESEARCH, enrich.RUNTIME)]
    with tempfile.TemporaryDirectory() as folder:
        packed = subprocess.run(["git", "archive", commit, *inside], cwd=REPO, check=True, capture_output=True).stdout
        tarfile.open(fileobj=io.BytesIO(packed)).extractall(folder, filter="data")
        moved = lambda path: Path(folder) / path.relative_to(REPO)
        names = ["FOLDER", "RESEARCH", "RUNTIME", "OBSERVATIONS", "ARTICLES", "KEYS", "TRANSLATED", "INTEGRATED", "REGISTER", "DISTINCTIONS"]
        with mock.patch.multiple(enrich, **{n: moved(getattr(enrich, n)) for n in names}):
            yield


def snapshot(records):
    """The app's evidence, the register and every distinct observation with its layers."""
    names = {r["id"]: r["scientificName"] for r in records}
    observed = defaultdict(dict)
    for label, path in LAYERS:
        for row in enrich.read_lines(getattr(enrich, path)):
            for item in row["observations"]:
                observed[row["id"]].setdefault(enrich.identity(item), set()).add(label)
    for species, rows in enrich.integrated_research(names)[0].items():
        for item in rows:
            observed[species].setdefault(enrich.identity(item), set()).add("Read by a researcher")
    return {"app": json.loads(enrich.RUNTIME.read_text(encoding="utf-8"))["species"], "register": {r["id"]: r for r in enrich.read_lines(enrich.REGISTER)},
            "observed": observed, "pairs": sum(1 for _ in enrich.read_lines(enrich.DISTINCTIONS))}


def pattern_parts(value):
    kind, colours, region, direction, count = (value.split(":") + [""] * 5)[:5]
    return kind, [c for c in colours.split(",") if c], region, direction, count


def facts(forms):
    """Single facts of one species: {(form, what, part, value)}."""
    out = set()
    for form in forms:
        name = form["form"]
        for value in form.get("c", []):
            region, _, colours = value.partition(":")
            if region != "listed":
                out |= {(name, "colour", region, c) for c in colours.split(",")}
        for value in form.get("p", []):
            kind, colours, region, direction, count = pattern_parts(value)
            if kind == "marks" and not (colours or region):
                continue
            out.add((name, "marking", kind, ""))
            out |= {(name, "marking colour", kind, c) for c in colours}
            out |= {(name, what, kind, v) for what, v in (("marking place", region), ("marking direction", direction), ("marking number", count)) if v}
        for key, what in (("f", "feature"), ("s", "shape"), ("h", "habitat"), ("b", "behaviour")):
            out |= {(name, what, "", v) for v in form.get(key, [])}
    return out


def of_record(record):
    """What the record itself already says, in the same terms."""
    out = {("main", "marking", KIND_OF[m], "") for m in record["markings"] if m in KIND_OF}
    if len(record["colors"]) == 1:
        out.add(("main", "colour", "body", record["colors"][0].lower()))
    for text in audit_traits.free_features(record):
        if match := enrich.PART_STATEMENT.match(text.strip()):
            out |= {("main", "colour", enrich.PART_WORDS[match.group(3).lower()], describe.COLOUR[w.lower()]) for w in match.groups()[:2] if w and w.lower() in describe.COLOUR}
    return out


LIFE = {"habitat", "behaviour"}


def gained(before, after, record):
    return facts(after) - facts(before) - of_record(record)


def words(forms):
    """The app's evidence of one species, for people."""
    out = []
    for form in forms:
        items = []
        for value in form.get("c", []):
            region, _, colours = value.partition(":")
            part = audit_part(region)
            items.append(f"{part} {colours.replace(',', ' and ')}")
        for value in form.get("p", []):
            kind, colours, region, direction, count = pattern_parts(value)
            low, _, high = count.partition("-")
            items.append(" ".join(x for x in (low if low == high else count, direction, " and ".join(colours), kind, f"on {audit_part(region)}" if region else "") if x))
        items += [describe_name(v) for k in ("f", "s") for v in form.get(k, [])]
        if items:
            out.append(("" if form["form"] == "main" else f"*{describe_name(form['form'])}:* ") + "; ".join(items))
    return " / ".join(out) or "nothing seen on the animal"


def describe_name(value):
    return "".join(f" {c.lower()}" if c.isupper() else c for c in value)


def audit_part(region):
    return "some part" if region == "listed" else describe_name(region.rstrip("!")) + (" edge" if region.endswith("!") else "")


def recorded_words(record):
    seen = [", ".join(record["colors"]) or "no colours", ", ".join(record["markings"]) or "no markings", *audit_traits.free_features(record)[:4]]
    return "; ".join(seen)


def separable(record, forms):
    """Enough to pick it out without asking for a fish's body shape: a main colour, and a placed
    marking, a coloured part or a feature."""
    has = audit_traits.with_evidence(audit_traits.coverage(record), forms)
    part = any(c.split(":")[0] not in ("body", "listed", "back", "side", "belly") for f in forms if f["form"] != "juvenile" for c in f.get("c", []))
    return bool(has["any_colour"] and (has["pattern_located"] or part or has["tail_colour"] or has["diagnostic_anatomy"]))


def compare(records, old, new):
    species, kinds, removed = [], Counter(), Counter()
    for record in records:
        i = record["id"]
        fresh = gained(old["app"].get(i, []), new["app"].get(i, []), record)
        for form, what, *_ in facts(old["app"].get(i, [])) - facts(new["app"].get(i, [])):
            removed[what] += 1
        if not fresh:
            continue
        kinds.update(what for _, what, *_ in fresh)
        layers = set().union(*(where for key, where in new["observed"].get(i, {}).items() if key not in old["observed"].get(i, {})))
        species.append({"id": i, "name": record["scientificName"], "commonName": record["commonName"], "groups": record["categories"], "seen": sorted(" ".join(x for x in f if x and x != "main") for f in fresh if f[1] not in LIFE),
                        "life": sorted(f[3] for f in fresh if f[1] in LIFE), "from": sorted(layers), "levelBefore": old["register"][i]["level"], "level": new["register"][i]["level"]})
    groups = {}
    for group in sorted({c for r in records for c in r["categories"]}):
        own = [r for r in records if group in r["categories"]]
        level = lambda data, name: sum(data["register"][r["id"]]["level"] == name for r in own)
        apart = lambda data: sum(separable(r, data["app"].get(r["id"], [])) for r in own)
        groups[group] = {"species": len(own), "enriched": sum(group in s["groups"] and bool(s["seen"]) for s in species), "nothingSeenBefore": level(old, "generic_only"), "nothingSeen": level(new, "generic_only"),
                         "completeBefore": level(old, "complete"), "complete": level(new, "complete"), "tellableBefore": apart(old), "tellable": apart(new)}
    count = lambda data: Counter(layer for rows in data["observed"].values() for where in rows.values() for layer in where)
    known = lambda data: {(i, k) for i, rows in data["observed"].items() for k in rows}
    hand = {(i, k) for i, rows in new["observed"].items() for k, where in rows.items() if "Read by a researcher" in where}
    parts = lambda data: sum(1 for forms in data["app"].values() for f in facts(forms) if f[1] == "colour" and f[2].rstrip("!") not in ("body",))
    marks = lambda data: sum(1 for forms in data["app"].values() for form in forms for p in form.get("p", []) if any(pattern_parts(p)[1:]))
    levels = lambda data: dict(Counter(r["level"] for r in data["register"].values()).most_common())
    return {
        "species": len(records), "enriched": len(species), "enrichedInWhatIsSeen": sum(bool(s["seen"]) for s in species), "enrichedOnlyInHowItLives": sum(not s["seen"] for s in species),
        "newFacts": dict(kinds.most_common()), "withdrawnFacts": dict(removed.most_common()), "levelsBefore": levels(old), "levels": levels(new),
        "observations": {"before": len(known(old)), "now": len(known(new)), "new": len(known(new) - known(old)), "withdrawn": len(known(old) - known(new)), "perSourceBefore": dict(count(old)), "perSource": dict(count(new)),
                         "readByAgent": len(hand), "machineReadOnly": len(known(new) - hand), "reviewedByAPerson": 0, "awaitingAPerson": len(known(new))},
        "colouredPartsBefore": parts(old), "colouredParts": parts(new), "describedMarkingsBefore": marks(old), "describedMarkings": marks(new), "speciesInApp": [len(old["app"]), len(new["app"])],
        "speciesReadByAgent": [sum(any("Read by a researcher" in w for w in rows.values()) for rows in d["observed"].values()) for d in (old, new)],
        "disputedSpecies": [sum(bool(r.get("disputed")) for r in d["register"].values()) for d in (old, new)], "setAside": sum(len(r.get("setAside", [])) for r in new["register"].values()),
        "lookAlikePairs": [old["pairs"], new["pairs"]], "groups": groups, "list": species}


def markdown(report, name, commit, records, old, new):
    by_id = {r["id"]: r for r in records}
    out = [f"# {name}: species the search learned about", "", f"Every species whose evidence gained something since `{commit}`, made by `Tools/Identification/compare_evidence.py`. **No species record changed, and no person has reviewed this evidence.**",
           "A fact counts only if neither the species' record nor the earlier evidence had it.", "", f"- {report['enriched']:,} species gained something: {report['enrichedInWhatIsSeen']:,} in what a diver sees, {report['enrichedOnlyInHowItLives']:,} only in where or how they live.",
           f"- New single facts: " + ", ".join(f"{v:,} × {k}" for k, v in report["newFacts"].items()) + ".", "", "## Before and after", "", "Thirty well-known species from different groups. \"Before\" is what the search knew beside the record.", ""]
    seen = [s for s in report["list"] if len(s["seen"]) >= 3]
    wanted = [("crustacean", 6), ("mollusk", 4), ("squid", 1), ("octopus", 1), ("sea cucumber", 2), ("shark", 2), ("ray", 1), ("eel", 2), ("fish", 11)]
    for group, n in wanted:
        own = sorted((s for s in seen if group in s["groups"]), key=lambda s: ("Read by a researcher" not in s["from"], -audit_traits.familiarity(by_id[s["id"]]), s["name"]))
        for s in own[:n]:
            out += [f"**{s['commonName']}** (*{s['name']}*, {group})", "", f"- Record: {recorded_words(by_id[s['id']])}", f"- Before: {words(old['app'].get(s['id'], []))}", f"- Now: {words(new['app'][s['id']])}", ""]
    out += ["## All of them", "", "| Species | New, seen on the animal | New, where and how it lives | From |", "|---|---|---|---|"]
    short = {"FishBase and SeaLifeBase": "FishBase", "English Wikipedia": "Wikipedia en", "FishBase identification keys": "keys", "German, French, Spanish and Italian Wikipedia": "Wikipedia de/fr/es/it", "Read by a researcher": "read by Claude Code"}
    out += [f"| {s['commonName']} (*{s['name']}*) | {', '.join(describe_name(x) for x in s['seen'])} | {', '.join(s['life'])} | {', '.join(short[x] for x in s['from']) or 'read again'} |" for s in report["list"]]
    return "\n".join(out) + "\n"


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--since", required=True, metavar="COMMIT")
    parser.add_argument("--name", required=True, help="the start of the two file names")
    options = parser.parse_args(arguments)
    records = enrich.catalogue()
    with files_of(options.since):
        old = snapshot(records)
    new = snapshot(records)
    report = compare(records, old, new)
    (OUT / f"{options.name}-species.md").write_text(markdown(report, options.name, options.since, records, old, new), encoding="utf-8")
    report["list"] = [{k: v for k, v in s.items() if k != "groups"} for s in report["list"]]
    (OUT / f"{options.name}-evidence.json").write_text(json.dumps({"schemaVersion": 1, "since": options.since, **report}, ensure_ascii=False, separators=(",", ":")).replace('{"id":', '\n{"id":') + "\n", encoding="utf-8")
    print(json.dumps({k: v for k, v in report.items() if k not in ("list", "groups")}, indent=1))


if __name__ == "__main__":
    main()
