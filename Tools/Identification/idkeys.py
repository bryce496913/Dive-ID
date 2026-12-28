"""FishBase's identification keys: what each step says about the species it leads to.

A key is a chain of paired choices. "Caudal fin with a black margin … go to 14" is true of every
species reached through couplet 14, so a species is described by the choice that names it and by
each choice on the way there. Both are read with describe.py, like any other description.

A choice further up covers a whole group, so one that hedges ("usually", "except") is used only
where it names the species itself. Keys to larvae, eggs, scales or teeth are not used.
"""
from __future__ import annotations

import re
from collections import defaultdict

import describe

NOT_ADULTS = re.compile(r"larva|juvenil|\beggs?\b|otolith|teeth|\bscales\b|skelet|\bbones?\b", re.I)
HEDGED = re.compile(r"\b(?:usually|generally|often|typically|except|most(?:ly)?|primarily|normally|frequently|commonly|tend)\b", re.I)
# Two looks in one choice, or a range of them: nothing says which is this species'. Then words that
# describe other things: distances counted in spots, and parts inside the animal.
EITHER = re.compile(r"\bpresent or absent\b|\bor (?:absent|not|without|if|else|no)\b|,\s*or\b|\bif\b|\bwhen\b|\bexcept\b|\bpreserv|\balcohol|\b(?:short|small|low|narrow|blunt|round(?:ed)?) to\b|spot diameters|\bhorn-?like\b|pair of horns, 1 on each side|swimbladder|gill arch|\bgill membranes?\b", re.I)
STATEMENT = re.compile(r"[^;]+")
FARTHEST = 12  # choices from the species; beyond it a statement is about a family


def statements(couplets, keys, wanted):
    """{SpecCode: [(key, couplet, steps away, text)]} for the wanted species."""
    by_key = defaultdict(list)
    for row in couplets:
        by_key[row["KeyCode"]].append(row)
    out = defaultdict(list)
    for code, rows in sorted(by_key.items()):
        title = (keys.get(code) or {}).get("Description")
        if title is None or NOT_ADULTS.search(str(title)):
            continue
        leading = defaultdict(list)
        for row in rows:
            if row["NextCouple"]:
                leading[str(row["NextCouple"]).strip()].append(row)
        for row in rows:
            if row["SpecCode"] not in wanted:
                continue
            step, at, seen, distance = row, str(row["CoupleNum"]).strip(), set(), 0
            while step is not None and distance <= FARTHEST:
                if step["Question"]:
                    out[row["SpecCode"]].append((code, f"{str(step['CoupleNum']).strip()}{str(step['CouplePart'] or '').strip()}", distance, step["Question"]))
                if at in seen or len(leading[at]) != 1:  # a couplet reached from two places says nothing certain
                    break
                seen.add(at)
                step = leading[at][0]
                at, distance = str(step["CoupleNum"]).strip(), distance + 1
    return out


def read(steps, references):
    """Observations of one species, as describe.read gives them, with the key and couplet of each."""
    out, skipped = [], {}
    for code, couplet, distance, text in steps:
        for part in STATEMENT.finditer(text):
            words = part.group(0)
            if EITHER.search(words) or distance and HEDGED.search(words):
                skipped["not certain in a key"] = skipped.get("not certain in a key", 0) + 1
                continue
            rows, left = describe.read({"morphdat.key": words})
            for row in rows:
                if row["kind"] in ("habitat", "behaviour"):
                    continue
                row.update(field="key", span=[row["span"][0] + part.start(), row["span"][1] + part.start()], references=[str(references[code])] if references.get(code) else [])
                row["source"] = {"key": code, "couplet": couplet}
                out.append(row)
            for reason, count in left.items():
                skipped[reason] = skipped.get(reason, 0) + count
    return out, skipped
