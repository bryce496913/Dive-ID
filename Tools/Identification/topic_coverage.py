"""What each follow-up question can read, and what it did in the guided evaluation.

The app itself says what its questions know, so this can't drift from it:

    DIVEID_TOPIC_READINGS=now.json swift test --filter testWhatEachQuestionKnows
    DIVEID_TOPIC_EVIDENCE=none DIVEID_TOPIC_READINGS=records.json swift test --filter testWhatEachQuestionKnows
    python3 Tools/Identification/topic_coverage.py now.json --records records.json [--before earlier.json]

It writes Reports/Identification/TopicCoverage.json and .md. Every species is counted once per topic:

- not applicable: the question makes no sense for the animal, or it is about markings nobody has recorded on it
- recorded: it has a usable value. "conflicting" ones among them have sources that disagree about that part
- unknown: it applies and nothing is recorded. Unknown is never "no".
"""
from __future__ import annotations

import argparse
import json
from collections import Counter, defaultdict
from pathlib import Path

import enrich

REPO = enrich.REPO
GUIDED = REPO / "Reports/Identification/GuidedEvaluation.json"
OUT = REPO / "Reports/Identification/TopicCoverage.json"
OUT_MD = OUT.with_suffix(".md")
MARKING = {"stripeDirection": 1, "stripeCount": 1, "stripeColor": 1, "spotCount": 2, "spotColor": 2, "spotPlace": 2}  # bits of `markings`
PARTS = {"bodyColor": {"body"}, "tailColor": {"tail"}, "finColor": {"fins", "dorsalFin", "pectoralFin"}, "headColor": {"head", "face"}, "limbColor": {"legs", "claws"}}


def states(readings):
    """{topic: {species: "inapplicable" | "unknown" | choices as a bit set}}"""
    out = {}
    for topic, values in readings["topics"].items():
        if topic in MARKING:
            has = dict(zip(readings["species"], readings["topics"]["markings"]))
            out[topic] = {s: "inapplicable" if v == -1 or not v and not has[s] & MARKING[topic] else v or "unknown" for s, v in zip(readings["species"], values)}
        else:
            out[topic] = {s: "inapplicable" if v == -1 else v or "unknown" for s, v in zip(readings["species"], values)}
    return out


def recorded(state):
    return {s: v for s, v in state.items() if isinstance(v, int)}


def separated_share(values):
    """Of all pairs of recorded species, the share with no answer in common: how well it divides them."""
    counts = Counter(values)
    total = sum(counts.values())
    if total < 2:
        return 0.0
    apart = sum(a * b for x, a in counts.items() for y, b in counts.items() if x < y and not x & y)
    return round(apart / (total * (total - 1) / 2), 4)


def usage(guided):
    """How often each question was asked, answered and helped the described species forward."""
    out = defaultdict(Counter)
    for scenario in guided["scenarios"]:
        place = scenario["initial"]["positionAmongAll"]
        for question in scenario["questions"]:
            row = out[question["topic"]]
            row["asked"] += 1
            answered = question["answer"] != "Not sure"
            row["answered"] += answered
            now = question["positionAmongAll"]
            if scenario["species"] and answered and place and now:
                row["movedUp"] += now < place
                row["movedDown"] += now > place
            place = now or place
    return out


def cover(readings, alone, before, guided, records, register, pairs):
    now, bare, earlier = states(readings), states(alone), states(before) if before else None
    groups = {r["id"]: r["categories"] for r in records}
    disputed = {row["id"]: {d["region"] for d in row.get("disputed", [])} for row in register}
    waiting = {row["id"] for row in register if row.get("awaitingReview")}
    used, topics = usage(guided), []
    for topic in readings["order"]:
        state = now[topic]
        has = recorded(state)
        eligible = [s for s, v in state.items() if v != "inapplicable"]
        by_group = defaultdict(lambda: [0, 0])
        for species in eligible:
            for group in groups[species]:
                by_group[group][0] += 1
                by_group[group][1] += species in has
        look = [(a, b) for a, b in pairs if a in has and b in has]
        topics.append({
            "topic": topic, "question": readings["questions"][topic], "eligible": len(eligible), "recorded": len(has), "share": round(len(has) / max(1, len(eligible)), 4),
            "recordedByRecordsAlone": len(recorded(bare[topic])), **({"recordedBefore": len(recorded(earlier[topic])), "eligibleBefore": sum(v != "inapplicable" for v in earlier[topic].values())} if earlier and topic in earlier else {}),
            "unknown": len(eligible) - len(has), "inapplicable": len(state) - len(eligible),
            "conflicting": sum(bool(disputed.get(s, set()) & PARTS.get(topic, set())) for s in eligible), "awaitingReview": sum(s in waiting for s in eligible),
            "separates": separated_share(has.values()), "lookAlikesCompared": len(look), "lookAlikesSeparated": sum(not has[a] & has[b] for a, b in look),
            "groups": {g: {"eligible": n, "recorded": k} for g, (n, k) in sorted(by_group.items(), key=lambda x: -x[1][0])},
            "evaluation": {k: used[topic][k] for k in ("asked", "answered", "movedUp", "movedDown")},
        })
    return topics


def markdown(report):
    has_before = any("recordedBefore" in t for t in report["topics"])
    out = ["# What the follow-up questions can read", "", f"For each of the {len(report['topics'])} questions and each of the {report['species']:,} species, what the app's own code finds. Made by",
           "`Tools/Identification/topic_coverage.py`; don't edit it by hand. Figures for programs: [TopicCoverage.json](TopicCoverage.json).", "",
           "**Unknown means not recorded, never \"no\".** Questions about stripes count only species with recorded stripes, and spots likewise.",
           "Nothing here was reviewed by a person.", "", "## Coverage", "",
           "| Question | Applies to | Records alone |" + (" Before this pass |" if has_before else "") + " Now | Share | Unknown | Doesn't apply | Sources disagree |", "|---|---:|---:|" + ("---:|" if has_before else "") + "---:|---:|---:|---:|---:|"]
    for t in report["topics"]:
        earlier = f" {t['recordedBefore']:,} |" if "recordedBefore" in t else " – |" if has_before else ""
        out.append(f"| {t['question']} | {t['eligible']:,} | {t['recordedByRecordsAlone']:,} |{earlier} {t['recorded']:,} | {t['share']:.0%} | {t['unknown']:,} | {t['inapplicable']:,} | {t['conflicting']:,} |")
    waiting = max(t["awaitingReview"] for t in report["topics"])
    out += ["", f"Species with a research file nobody has listed for use yet: {waiting}.", "", "## Use", "", "- **Divides**: of all pairs of species with a value, the share that could not give the same answer.",
            f"- **Look-alikes told apart**: pairs from the {report['lookAlikePairs']:,} in `Distinctions.jsonl` where both have a value, and how many of those differ.",
            f"- **Asked, moved up, moved down**: in the {report['scenarios']} synthetic conversations. Up means the described species rose after the answer.", "",
            "| Question | Divides | Look-alikes told apart | Asked | Answered | Moved up | Moved down |", "|---|---:|---:|---:|---:|---:|---:|"]
    for t in sorted(report["topics"], key=lambda t: -t["evaluation"]["asked"]):
        e = t["evaluation"]
        out.append(f"| {t['question']} | {t['separates']:.0%} | {t['lookAlikesSeparated']:,} of {t['lookAlikesCompared']:,} | {e['asked']} | {e['answered']} | {e['movedUp']} | {e['movedDown']} |")
    out += ["", "## Where each question is weakest", "", "Groups of ten or more species it applies to, least recorded first.", "", "| Question | Groups |", "|---|---|"]
    for t in report["topics"]:
        weak = sorted(((g, v) for g, v in t["groups"].items() if v["eligible"] >= 10 and v["recorded"] / v["eligible"] < 0.9), key=lambda x: x[1]["recorded"] / x[1]["eligible"])[:4]
        if weak:
            out.append(f"| {t['question']} | " + ", ".join(f"{g} {v['recorded']} of {v['eligible']:,}" for g, v in weak) + " |")
    return "\n".join(out) + "\n"


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("readings", type=Path)
    parser.add_argument("--records", type=Path, required=True, help="the same with DIVEID_TOPIC_EVIDENCE=none")
    parser.add_argument("--before", type=Path, help="the same with an earlier evidence file")
    options = parser.parse_args(arguments)
    load = lambda path: json.loads(path.read_text(encoding="utf-8")) if path else None
    records, guided = enrich.catalogue(), load(GUIDED)
    readings = load(options.readings)
    if set(readings["species"]) != {r["id"] for r in records}:
        raise SystemExit("The readings are of another catalogue. Run the Swift test again.")
    pairs = [tuple(row["ids"]) for row in enrich.read_lines(enrich.DISTINCTIONS)]
    topics = cover(readings, load(options.records), load(options.before), guided, records, enrich.read_lines(enrich.REGISTER), pairs)
    report = {"schemaVersion": 1, "note": "Unknown means not recorded, never no.", "species": len(records), "lookAlikePairs": len(pairs), "scenarios": len(guided["scenarios"]), "topics": topics}
    OUT.write_text(json.dumps(report, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    OUT_MD.write_text(markdown(report), encoding="utf-8")
    print(f"{len(topics)} questions, {len(records)} species")


if __name__ == "__main__":
    main()
