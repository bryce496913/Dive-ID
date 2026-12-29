#!/usr/bin/env python3
"""Where every fact the identification can use comes from, and how far it was checked.

    python3 Tools/Identification/evidence_audit.py --out Reports/Identification/CC-007F
    python3 Tools/Identification/evidence_audit.py --out FOLDER --rows FILE.jsonl   # and every observation, one a line

Every line of FILE has the species, form, trait, value, part, source and place in it, how it was
extracted, its class, confidence, review and whether the app uses it. That file is over 50 MB, so it
isn't kept: the same evidence always gives the same file. It reads the evidence and changes nothing.
"""
import argparse
import copy
import json
import sys
from collections import Counter, defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import enrich  # noqa: E402
import verification  # noqa: E402

RECORD_TRAITS = {"colors": "colour", "markings": "pattern", "bodyShapes": "shape", "habitats": "habitat", "behaviors": "behaviour", "regions": "region", "subregions": "region",
                 "mouthAndHeadShape": "feature", "tailShape": "feature", "maximumSizeCentimeters": "size", "maximumDepthMeters": "depth"}
CLASSES = {
    "structured_record": "Structured data of FishBase or SeaLifeBase in a species record the owner approved",
    "structured_source": "Coded fields of FishBase or SeaLifeBase, beside the record",
    "source_description": "Read by a program from a description in FishBase or SeaLifeBase",
    "identification_key": "Read by a program from an identification key in FishBase",
    "secondary_reference": "Read by a program from a Wikipedia article",
    "secondary_other_language": "Read by a program from a Wikipedia article in another language",
    "agent_read_page": "An agent opened the page and wrote the fact down",
    "excerpt_confirmed": "Found in a search excerpt; its own source was then read and says it",
    "excerpt_corroborated": "Found in a search excerpt; another source that was read says it",
    "excerpt_corrected": "Found in a search excerpt; the source says something else, and the correction is used",
    "excerpt_wrong": "Found in a search excerpt; what was read contradicts it or puts it on another form",
    "excerpt_unresolved": "Found in a search excerpt; nobody could check it",
    "agent_read_photo": "An agent looked at one licensed photograph of the species",
    "unknown": "No source is named",
}
BY_FILE = (("structured", enrich.OBSERVATIONS), ("secondary_reference", enrich.ARTICLES), ("identification_key", enrich.KEYS), ("secondary_other_language", enrich.TRANSLATED), ("agent_read_photo", enrich.PHOTOS))


def research_class(species, trait, rows):
    """(class, the verification record)."""
    if not verification.is_lead(trait):
        return ("agent_read_page" if trait["sources"] and all(s.get("url") or s.get("citation") for s in trait["sources"]) else "unknown"), None
    row = rows.get(verification.fact_id(species, trait))
    if row is None:
        return "excerpt_unresolved", None
    if row["outcome"] == "SOURCE_CONFIRMED": return "excerpt_confirmed", row
    if row["outcome"] == "INDEPENDENTLY_CORROBORATED": return "excerpt_corroborated", row
    if row.get("corrected"): return "excerpt_corrected", row
    return ("excerpt_wrong" if row["outcome"] in verification.WRONG else "excerpt_unresolved"), row


def is_used(row, active):
    return any(row["kind"] == a["kind"] and row["form"] == a["form"] and row.get("value") == a.get("value") and row.get("colours") == a.get("colours") and row.get("pattern") == a.get("pattern")
               and (row.get("region") == a.get("region") or a.get("region") == "listed") and bool(row.get("edge")) == bool(a.get("edge")) for a in active)


def observations():
    """Every observation, as a flat row; the same fact in two sources is two observations."""
    records = enrich.catalogue()
    names = {r["id"]: r["scientificName"] for r in records}
    stored = [(kind, {row["id"]: row for row in enrich.read_lines(path)}) for kind, path in BY_FILE]
    checked = verification.register()
    researched, refused = enrich.integrated_research(names)
    files = defaultdict(list)
    for path, evidence, n, trait in verification.traits():
        files[evidence["speciesID"]].append((path, n, trait))
    register = {row["id"]: row for row in enrich.read_lines(enrich.REGISTER)}
    for record in sorted(records, key=lambda r: r["scientificName"]):
        base = {"speciesID": record["id"], "name": record["scientificName"]}
        source = (record["dataSources"] or [{}])[0]
        for field, kind in RECORD_TRAITS.items():
            values = record.get(field)
            for value in values if isinstance(values, list) else [values] if values is not None else []:
                yield {**base, "variant": "main", "trait": kind, "value": value, "class": "structured_record" if source.get("stableSourceID") else "unknown", "source": source.get("stableSourceID"), "url": source.get("sourceURL"), "place": field,
                       "extraction": "imported from the published tables", "confidence": None, "review": f"{record['review']['status']} by {record['review'].get('verifiedBy')}", "licence": source.get("sourceLicense"), "used": True}
        rows = enrich.merged(copy.deepcopy([o for kind, found in stored[:4] if record["id"] in found for o in found[record["id"]]["observations"]] + researched.get(record["id"], [])))
        rows, _ = enrich.set_aside([r for r in rows if not enrich.row_errors(r, record)], record)
        active, disputes = enrich.resolve(rows)
        photo = [r for r in stored[4][1].get(record["id"], {}).get("observations", []) if not enrich.row_errors(r, record)]
        active = active + enrich.beside_text(photo, rows, record)[0]
        disputed = {(d["form"], d["region"]) for d in disputes}
        for kind, found in stored:
            own = found.get(record["id"])
            for row in own["observations"] if own else []:
                name = kind if kind != "structured" else "structured_source" if row["basis"] == "coded" else "source_description"
                evidence = row["evidence"][0] if row.get("evidence") else {}
                yield {**base, "variant": row["form"], "trait": row["kind"], "value": row.get("value") or row.get("colours"), **({"pattern": row["pattern"]} if "pattern" in row else {}), "part": row.get("region"), "class": name if own.get("source") and evidence else "unknown",
                       "source": own.get("source"), "url": own.get("url") or evidence.get("url"), "place": {k: v for k, v in evidence.items() if k != "references"}, "extraction": own.get("method") or f"a program, reader {own.get('reader')}", "confidence": own.get("confidence"), "review": "unreviewed",
                       "licence": own.get("licence") or ("CC BY-NC 4.0" if kind in ("structured", "identification_key") else "CC BY-SA 4.0"), "used": is_used(row, active), **({"conflicting": True} if row["kind"] == "colour" and (row["form"], row.get("region")) in disputed else {})}
        for path, n, trait in files.get(record["id"], []):
            name, row = research_class(record["id"], trait, checked)
            fact, unconfirmed = verification.for_runtime(record["id"], trait, checked, verification.policy())
            placed = enrich.researched_rows(fact) if fact else []
            used = any(is_used(r, active) for r in placed) or any(r["kind"] not in ("colour", "pattern", "feature") and is_used(r, active) for r in placed)
            yield {**base, "variant": trait["variant"], "trait": trait["trait"], "value": trait["value"], "part": trait["location"], "class": name, "source": trait["sources"][0]["citation"] if trait["sources"] else None, "url": trait["sources"][0].get("url") if trait["sources"] else None,
                   "place": f"{path.name} trait {n}", "extraction": "an agent, from a search excerpt" if verification.is_lead(trait) else "an agent, reading the page", "confidence": trait["confidence"], "review": trait["review"]["status"], "licence": None, "used": used,
                   **({"verification": row["id"], "outcome": row["outcome"]} if row else {}), **({"unconfirmed": True} if unconfirmed else {}), **({"conflicting": True} if trait["conflicts"] or row and row["outcome"] == "CONFLICTING_EVIDENCE" else {})}


def summary(rows, sink=None):
    total, used, traits, doubt = Counter(), Counter(), defaultdict(Counter), Counter()
    conflicts, sources, missing, species, only = 0, set(), [], defaultdict(set), Counter()
    for row in rows:
        if sink: sink.write(json.dumps(row, ensure_ascii=False) + "\n")
        name = row["class"]
        total[name] += 1; traits[row["trait"]][name] += 1; used[name] += row["used"]; doubt["unconfirmed and used"] += bool(row.get("unconfirmed") and row["used"])
        conflicts += bool(row.get("conflicting"))
        if name == "unknown" or not row["source"]: missing.append(f"{row['name']}: {row['trait']} {row['value']}")
        if row["trait"] in ("colour", "pattern", "feature", "primary_colour", "diagnostic_anatomy") and row["used"]: species[row["speciesID"]].add(name)
    for classes in species.values():
        if classes <= {"excerpt_unresolved"}: only["only unconfirmed excerpts"] += 1
        elif classes <= {"agent_read_photo"}: only["only one photograph"] += 1
        elif classes <= {"secondary_reference", "secondary_other_language", "agent_read_photo"}: only["only Wikipedia or a photograph"] += 1
    return {"schemaVersion": 1, "observations": sum(total.values()), "used": sum(used.values()), "classes": {k: {"meaning": v, "observations": total[k], "used": used[k]} for k, v in CLASSES.items()},
            "traits": {k: dict(sorted(v.items())) for k, v in sorted(traits.items())}, "conflicting": conflicts, "unconfirmedAndUsed": doubt["unconfirmed and used"], "withoutSource": missing,
            "speciesWhoseLooksRestOn": dict(only), "speciesWithAnyLook": len(species), "reviewedByAPersonBesidesTheRecords": 0}


def excerpts():
    rows, facts = verification.register(), verification.leads()
    out = {"facts": len(facts), "problems": verification.errors(rows, facts), "policy": verification.policy()}
    groups = {"used before CC-007F": lambda t: t["confidence"] != "low", "withheld before CC-007F": lambda t: t["confidence"] == "low"}
    seen = Counter((e["speciesID"], t["trait"], t["value"], t["location"], t["variant"]) for _, e, t in facts)
    out["sameFactTwice"] = sum(v - 1 for v in seen.values())
    for title, chosen in groups.items():
        own = [rows.get(verification.fact_id(e["speciesID"], t)) for _, e, t in facts if chosen(t)]
        out[title] = {"facts": len(own), "outcomes": dict(Counter(r["outcome"] if r else "NOT_LOOKED_INTO" for r in own).most_common()), "eligibility": dict(Counter(verification.eligibility(r) for r in own).most_common())}
    closed = [r for r in rows.values() if r.get("closed")]
    out["settled in CC-007E"] = {"facts": len(closed), "outcomes": dict(Counter(r["outcome"] for r in closed)), "corrected": sum(bool(r.get("corrected")) for r in closed)}
    return out


def markdown(data):
    lines = ["# Where the identification evidence comes from", "", "Made by `Tools/Identification/evidence_audit.py`. The same fact in two sources counts as two observations. **None of this is a claim that a fact is right**: it says who said it and who looked.", "",
             f"**{data['observations']:,} observations; the app uses {data['used']:,}.** {len(data['withoutSource'])} have no source. {data['conflicting']:,} disagree with another. {data['unconfirmedAndUsed']} are used but marked as unconfirmed: they help to rank and never make a match look sure.", "",
             "| Class | Observations | Used |", "|---|---:|---:|"]
    lines += [f"| {v['meaning']} | {v['observations']:,} | {v['used']:,} |" for v in data["classes"].values()]
    lines += ["", "Not used means set aside: a source with less standing said something else, two sources clash, a photo repeats what a text says, or the fact failed its check.", "",
              f"**Reviewed by a person:** the {4798:,} species records, which the owner approved in batches. Nothing beside them has been (D-CC-43).", "", "## Species whose looks rest on little", "", "| | Species |", "|---|---:|"]
    lines += [f"| {k[0].upper() + k[1:]} | {v} |" for k, v in data["speciesWhoseLooksRestOn"].items()]
    e = data["excerpts"]
    lines += ["", f"## The {e['facts']} facts found in search excerpts", "", "| Outcome | " + " | ".join(k[0].upper() + k[1:] for k in list(e) if "CC-007" in k) + " |", "|---|---:|---:|---:|"]
    groups = [e[k] for k in e if "CC-007" in k]
    for name in sorted({n for g in groups for n in g["outcomes"]}, key=lambda n: -sum(g["outcomes"].get(n, 0) for g in groups)):
        lines.append(f"| `{name}` | " + " | ".join(str(g["outcomes"].get(name, 0)) for g in groups) + " |")
    lines.append("| **All** | " + " | ".join(f"**{g['facts']}**" for g in groups) + " |")
    lines += ["", "What the app may do with them: " + "; ".join(f"{k}: " + ", ".join(f"{n} {c}" for n, c in e[k]["eligibility"].items()) for k in e if "eligibility" in str(e[k]) and isinstance(e[k], dict) and "eligibility" in e[k]) + f". Unresolved facts are \"{e['policy']}\" for now ([D-CC-62](../../../coordination/DECISIONS.md)).", ""]
    return "\n".join(lines)


def review(rows):
    """The register as a page: what turned out wrong, and what is still open."""
    def said(fact):
        return " ".join(str(x) for x in (fact.get("trait", "").replace("_", " "), fact.get("location"), fact.get("value")) if x)

    def link(source):
        return f"[{source['source']}]({source['url']})" if source and source.get("url") else (source or {}).get("source", "")

    out = ["# Facts first found in search excerpts, one by one", "",
           "Made by `Tools/Identification/evidence_audit.py` from [the register](../../../Data/Identification/Verification/ExcerptVerification.jsonl), which has every fact with its species, form, source, what was read and how. "
           "This page lists those that didn't hold and those still open. **An agent did the checking. No person has.**", ""]
    for title, test in (("Facts the app used before CC-007F", lambda r: not r.get("closed") and r["confidenceThen"] != "low"),
                        ("Facts held back before CC-007F", lambda r: not r.get("closed") and r["confidenceThen"] == "low")):
        mine = [r for r in rows if test(r)]
        out += [f"## {title}: {len(mine)}", ""]
        for name, wanted, text in (("Corrected", ("corrected",), "The corrected fact is used."), ("Left out", ("withheld",), "What was read says otherwise."), ("Still open", ("unresolved",), "Nobody could read the page, and nothing else that was read settles it.")):
            chosen = sorted((r for r in mine if verification.eligibility(r) in wanted), key=lambda r: (r["name"], r["id"]))
            out += [f"### {name}: {len(chosen)}", "", text, ""]
            if name == "Still open":
                out += ["| Species | Form | The excerpt gave | To read |", "|---|---|---|---|"]
                out += [f"| *{r['name']}* | {r['variant']} | {said(r['fact'])} | {(r['sources'][0].get('url') or r['sources'][0]['citation'])} |" for r in chosen]
            else:
                out += ["| Species | Form | The excerpt gave | Found | Read |", "|---|---|---|---|---|"]
                for r in chosen:
                    fix = r.get("corrected") or {}
                    found = "; ".join(x for x in (", ".join(f"{k.replace('_', ' ')}: {v}" for k, v in fix.items()), r.get("note")) if x)
                    out.append(f"| *{r['name']}* | {r['variant']} | {said(r['fact'])} | {found} | {link(r.get('verifiedWith'))} |")
            out.append("")
        out.append(f"The other {sum(verification.eligibility(r) == 'eligible' for r in mine)} hold: their own page or another source that was read says the same.")
        out.append("")
    return "\n".join(out)


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--rows", type=Path)
    options = parser.parse_args(arguments)
    options.out.mkdir(parents=True, exist_ok=True)
    sink = options.rows.open("w", encoding="utf-8") if options.rows else None
    data = summary(observations(), sink)
    if sink: sink.close()
    data["excerpts"] = excerpts()
    (options.out / "EvidenceProvenance.json").write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    (options.out / "EvidenceProvenance.md").write_text(markdown(data), encoding="utf-8")
    (options.out / "ExcerptReview.md").write_text(review(list(verification.register().values())), encoding="utf-8")
    print(f"{data['observations']} observations, {data['used']} used, {len(data['withoutSource'])} without a source")


if __name__ == "__main__":
    main()
