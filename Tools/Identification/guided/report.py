#!/usr/bin/env python3
"""Compare two ways of choosing and weighing follow-up questions, from the measured sessions.

    python3 Tools/Identification/guided/report.py Reports/Identification/CC-007F/GuidedComparison.json \
        --before CC-007E --after CC-007F --out Reports/Identification/CC-007F

The files of CC-007B, in Reports/Identification itself, and of CC-007D and CC-007E stay as those passes wrote them.

Reads what `GuidedPolicyComparisonTests` wrote and writes `GuidedComparison.md` (every policy on every
suite), `QuestionEffectiveness.md` (each question topic) and `GuidedRegressions.md` (each session that
ended worse, with its cause, and the example sessions). Frozen suites carry totals only, so nothing
about their sessions can appear here. It reads species records and changes nothing.
"""

import argparse
import collections
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
READ = ("known", "development", "fins", "others")
EXAMPLES = ("guided-038", "guided-050", "guided-048", "guided-006", "guided-021", "guided-023", "guided-029",
            "guided-036", "dev-046", "dev-061", "dev-032", "dev-060", "dev-005", "guided-001", "guided-071",
            "dev-055", "dev-133", "dev-092", "fin-004", "fin-009", "fin-011", "oth-006", "oth-026", "oth-029", "oth-034",
            "oth-037", "oth-070", "oth-077", "oth-084")


def policies(report):
    return list(dict.fromkeys(r["policy"] for r in report["results"]))


def find(report, suite, policy):
    return next((r for r in report["results"] if r["suite"] == suite and r["policy"] == policy), None)


def cell(value):
    return str(value).replace("|", "\\|")


def bits(before, after):
    return math.log2(max(1, before)) - math.log2(max(1, after))


def comparison(report, before, after):
    lines = []
    for suite in dict.fromkeys(r["suite"] for r in report["results"]):
        rows = [r for r in report["results"] if r["suite"] == suite]
        first = rows[0]["summary"]
        lines += [f"### {suite}, {first['withASpecies']} sessions with a known species", "",
                  "| | First | First 3 | First 5 | First 10 | Reciprocal rank | Higher / lower | Brought into ten | Wrong, shown good or strong | Questions | Helped / hurt | Not sure |",
                  "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|"]
        starts = [(r["policy"], r["summary"]["initial"], r["summary"]["wrongHighConfidenceInitial"]) for r in rows]
        same = all(s[1:] == starts[0][1:] for s in starts)
        for policy, i, wrong in starts[:1] if same else starts:
            name = "Description only" if same else f"Description only, {policy}"
            lines.append(f"| {name} | {i['top1']} | {i['top3']} | {i['top5']} | {i['top10']} | {i['meanReciprocalRank']:.3f} | – | – | {wrong} | – | – | – |")
        for row in rows:
            s, f = row["summary"], row["summary"]["refined"]
            name = f"**{row['policy']}**" if row["policy"] == after else row["policy"]
            lines.append(f"| {name} | {f['top1']} | {f['top3']} | {f['top5']} | {f['top10']} | {f['meanReciprocalRank']:.3f} | {s['improved']} / {s['worsened']} | {s['recovered']} of {s['startedOutsideTen']} "
                         f"| {s['wrongHighConfidenceRefined']} | {s['questions']:.2f} | {s['helpfulAnswers']:.2f} / {s['harmfulAnswers']:.2f} | {s['notSure']} |")
        lines.append("")
    lines += ["### When the right species was first reached", "",
              "Sessions in which it stood first, in three or in ten after so many questions, for the first time. 0 is the description alone.", "",
              "| Suite | Policy | Reached | 0 | 1 | 2 | 3 | 4 | 5 |", "|---|---|---|---:|---:|---:|---:|---:|---:|"]
    for row in report["results"]:
        if row["policy"] not in (before, after):
            continue
        for key, label in (("first", "First"), ("top3", "First 3"), ("top10", "First 10")):
            lines.append(f"| {row['suite']} | {row['policy']} | {label} | " + " | ".join(str(row["summary"]["reached"].get(f"{key}After{n}", 0)) for n in range(6)) + " |")
    return lines


def effectiveness(report, before, after, topics):
    lines, table = [], {}
    for policy in (before, after):
        found = collections.defaultdict(list)
        for suite in READ:
            for session in find(report, suite, policy)["sessions"]:
                if not session["species"]:
                    continue
                place = session["initial"]["positionAmongAll"]
                for step, question in enumerate(session["questions"]):
                    found[question["topic"]].append((bits(place, question["positionAmongAll"]), question["answer"] == "Not sure", session["known"][step], question["wrong"]))
                    place = question["positionAmongAll"]
        table[policy] = found
    lines += ["| Question | On record | Asked before | now | Known among likely species | Not sure | Helped | Hurt | Places won per answer, before | now |",
              "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|"]
    for topic in sorted(topics, key=lambda t: -len(table[after][t["topic"]])):
        old, new = table[before][topic["topic"]], table[after][topic["topic"]]
        def mean(rows):
            answered = [r[0] for r in rows if not r[1]]
            return f"{sum(answered) / len(answered):+.2f}" if answered else "–"
        lines.append(f"| {topic['question']} | {topic['share']:.0%} | {len(old)} | {len(new)} | "
                     + (f"{sum(r[2] for r in new) / len(new):.0%} | {sum(r[1] for r in new)} | {sum(r[0] > .1 for r in new)} | {sum(r[0] < -.1 for r in new)}" if new else "– | – | – | –")
                     + f" | {mean(old)} | {mean(new)} |")
    return lines


def route(session):
    place, parts = session["initial"]["positionAmongAll"], []
    for q in session["questions"]:
        parts.append(f"{q['topic']}: {q['answer']}{' (wrong)' if q['wrong'] else ''} {place} → {q['positionAmongAll']}")
        place = q["positionAmongAll"]
    return parts


def still_open(session):
    """What the diver is left with, from the measured end of the session."""
    unsure = [q["topic"] for q in session["questions"] if q["answer"] == "Not sure"]
    place, strength = session["final"]["positionAmongAll"], session["final"]["confidence"]
    parts = ["the right species leads" if place == 1 else f"{place - 1} other species still {'stands' if place == 2 else 'stand'} ahead",
             "nothing is shown as more than a possible match" if strength < 0.65 else "the first match is shown as good or strong"]
    if unsure:
        parts.append(f"not sure about {', '.join(unsure)}")
    if session["stop"] == "notRecorded":
        parts.append("the records say too little for another question")
    return "; ".join(parts)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("report", type=Path)
    parser.add_argument("--before", default="CC-007E")
    parser.add_argument("--after", default="CC-007F")
    parser.add_argument("--out", type=Path, required=True)
    options = parser.parse_args()
    report = json.loads(options.report.read_text())
    missing = [p for p in (options.before, options.after) if p not in policies(report)]
    if missing:
        sys.exit(f"not measured: {', '.join(missing)}. Measured: {', '.join(policies(report))}")
    topics = json.loads((ROOT / "Reports/Identification/TopicCoverage.json").read_text())["topics"]
    generated = "<!-- Written by Tools/Identification/guided/report.py. Don't edit by hand. -->"
    note = "Synthetic sessions with a simulated diver: they compare methods, and don't show how real divers will fare."

    (options.out / "GuidedComparison.md").write_text("\n".join(["# Guided questions, compared", "", generated, "", note,
        f"[What each one is](../{options.report.resolve().parent.name}.md). Check suites give totals only.", ""] + comparison(report, options.before, options.after)) + "\n")

    (options.out / "QuestionEffectiveness.md").write_text("\n".join(["# What each question is worth", "", generated, "", note, "",
        f"Sessions `known`, `development`, `fins` and `others`, {options.before} against {options.after}. **On record** is the share of the species it applies to; **known among likely species** "
        "is the share by weight among those that still fit when it was asked. **Places won** is the average of log₂(place before ÷ place after) for the right species over real answers: "
        "+1 halves its place, 0 changes nothing. Few questions of a kind give an unsteady average.", ""] + effectiveness(report, options.before, options.after, topics)) + "\n")

    lines = ["# Sessions before and after", "", generated, "", note, "", "Places are among all species.", ""]
    sessions = {policy: {s["id"]: s for suite in READ for s in find(report, suite, policy)["sessions"]} for policy in (options.before, options.after)}
    lines += ["## Examples", ""]
    for name in EXAMPLES:
        old, new = sessions[options.before][name], sessions[options.after][name]
        lines += [f"### “{new['description']}” ({new['species']}, {name})", "", f"At the start: place {new['initial']['positionAmongAll']}, leading: {', '.join(new['leadersAtTheStart']) or 'none yet'}.", "",
                  "| | Questions and the right species' place | Ends | Leading at the end | Confidence | Stopped |", "|---|---|---:|---|---:|---|"]
        for policy, s in ((options.before, old), (options.after, new)):
            lines.append(f"| {policy} | {cell('<br>'.join(route(s)))} | {s['final']['positionAmongAll']} | {', '.join(s['leadersAtTheEnd']) or 'none'} | {s['final']['confidence']:.2f} | {s['stop']} |")
        lines += ["", f"Still open: {still_open(new)}.", ""]
    lines += ["## Every session that ends lower than it started", "", "By place in the ten shown, as the totals count it.", "",
              f"| Session | Species | Start | {options.before} | {options.after} | Largest fall now |", "|---|---|---:|---:|---:|---|"]
    def fell(s):
        return (s["final"]["rank"] or 11) > (s["initial"]["rank"] or 11)
    for name in sorted(sessions[options.after]):
        old, new = sessions[options.before][name], sessions[options.after][name]
        if not new["species"] or not (fell(old) or fell(new)):
            continue
        place, worst = new["initial"]["positionAmongAll"], (0, "–")
        for q in new["questions"]:
            worst = min(worst, (bits(place, q["positionAmongAll"]), f"{q['topic']}: {q['answer']}{' (wrong)' if q['wrong'] else ''} {place} → {q['positionAmongAll']}"))
            place = q["positionAmongAll"]
        mark = lambda s: f"**{s['final']['positionAmongAll']}**" if fell(s) else str(s["final"]["positionAmongAll"])
        lines.append(f"| “{cell(new['description'])}” | {new['species']} | {new['initial']['positionAmongAll']} | {mark(old)} | {mark(new)} | {worst[1] if fell(new) else 'no longer falls'} |")
    (options.out / "GuidedRegressions.md").write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
