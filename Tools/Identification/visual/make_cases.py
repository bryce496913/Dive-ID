#!/usr/bin/env python3
"""Builds the visual-builder evaluation fixtures from the text files beside this script.

  make_cases.py           writes DiveIDTests/Fixtures/VisualDevelopment.v1.json and VisualCheck.v1.json, and
                          VisualOthers.v1.json and VisualOthersCheck.v1.json (CC-007E: sharks, rays, invertebrates)
  make_cases.py --check   fails when a fixture is not what the text files say, or a frozen file changed

Docs/VISUAL_IDENTIFICATION.md#measure-it explains the two sets;
Data/Evaluation/VisualProtocol.v1.json freezes them, and OthersProtocol.v1.json the CC-007E pair.
"""
import hashlib, json, pathlib, re, sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[2]
FIXTURES = ROOT / "DiveIDTests" / "Fixtures"
PROTOCOLS = [ROOT / "Data" / "Evaluation" / name for name in ("VisualProtocol.v1.json", "OthersProtocol.v1.json")]
PACK = ROOT / "DiveID" / "Resources" / "IdentificationPacks" / "Global" / "Creatures.json"
sys.path.insert(0, str(HERE.parent / "guided"))
from make_sessions import CHOICES, values  # the follow-up questions' choices

PARTS = "body tail fins head legs".split()
LISTS = {"animal": "animals", "feat": "features", "place": "habitats", "do": "behaviors"}
SINGLE = {"shape": "shape", "size": "size", "depth": "depthBand"}
OTHERS = "CC-007E on 2026-12-28, before the choices it needs were added and before any run"
PROVENANCE = ("Written by an agent for CC-007C on 2026-12-28, before the builder was run. No diver chose these. "
              "Expected animals and answers come from general field-guide knowledge, not from the app's records, so a "
              "record can disagree. Not reviewed by a person. Never use as evidence about a species.")


def choices(text, where):
    visual = {}
    for word in text.split():
        section, _, value = word.partition(":")
        if section == "mark":
            match = re.fullmatch(r"(\w+)(?:\(([^)]*)\))?", value)
            if not match:
                raise SystemExit(f"{where}: can't read {word}")
            pattern, detail = match.groups()
            if pattern == "plain":
                visual["isPlain"] = True
                continue
            colors, place, count = ((detail or "").split(";") + ["", ""])[:3]
            marking = {"pattern": pattern, "colors": [c for c in colors.split("+") if c]}
            marking |= {k: v for k, v in (("place", place), ("count", count)) if v}
            visual.setdefault("markings", []).append(marking)
        elif section in PARTS:
            either = "/" in value
            visual.setdefault("colors", {})[section] = {"colors": re.split(r"[+/]", value), "isEither": either}
        elif section in LISTS:
            visual.setdefault(LISTS[section], []).extend(value.split("+"))
        elif section in SINGLE:
            visual[SINGLE[section]] = value
        elif section == "unsure":
            visual.setdefault("unsure", []).append(value)
        else:
            raise SystemExit(f"{where}: no section {section}")
    return visual


def suite(path, suite_id, species):
    cases = []
    for number, line in enumerate(path.read_text().splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        where = f"{path.name}:{number}"
        case_id, tags, expected, chosen, *known = [cell.strip() for cell in line.split("|")]
        case = {"id": case_id, "tags": tags.split(), "species": [], "visual": choices(chosen, where), "truth": {}}
        if expected.startswith("="):
            case["species"] = [name.strip() for name in expected[1:].split(",")]
            missing = [name for name in case["species"] if name not in species]
            if missing:
                raise SystemExit(f"{where}: not in the pack: {missing}")
        elif expected.startswith("~"):
            case["group"] = expected[1:]
        elif expected != "?":
            raise SystemExit(f"{where}: can't read {expected}")
        for pair in (known[0] if known else "").split():
            topic, _, text = pair.partition("=")
            if topic not in CHOICES:
                raise SystemExit(f"{where}: no question {topic}")
            case["truth"][topic] = values(topic, text, where)
        cases.append(case)
    return json.dumps({"schemaVersion": 1, "suiteID": suite_id, "provenance": PROVENANCE.replace("CC-007C on 2026-12-28, before the builder was run", OTHERS) if "others" in suite_id else PROVENANCE, "cases": cases}, indent=1, ensure_ascii=False) + "\n"


def main():
    species = {item["scientificName"] for item in json.loads(PACK.read_text())}
    outputs = {FIXTURES / "VisualDevelopment.v1.json": suite(HERE / "cases-development.txt", "visual-development.v1", species),
               FIXTURES / "VisualCheck.v1.json": suite(HERE / "cases-check.txt", "visual-check.v1", species),
               FIXTURES / "VisualOthers.v1.json": suite(HERE / "cases-others.txt", "visual-others.v1", species),
               FIXTURES / "VisualOthersCheck.v1.json": suite(HERE / "cases-otherscheck.txt", "visual-others-check.v1", species)}
    if "--check" not in sys.argv:
        for path, text in outputs.items():
            path.write_text(text)
            print(path.relative_to(ROOT), hashlib.sha256(text.encode()).hexdigest(), len(json.loads(text)["cases"]))
        return
    bad = [str(path.relative_to(ROOT)) for path, text in outputs.items() if not path.exists() or path.read_text() != text]
    frozen = {name: digest for path in PROTOCOLS for name, digest in json.loads(path.read_text())["fixtureSHA256"].items()}
    bad += [f"{name} (frozen)" for name, digest in frozen.items() if hashlib.sha256((FIXTURES / name).read_bytes()).hexdigest() != digest]
    if bad:
        raise SystemExit("Out of date: " + ", ".join(bad))
    print("Visual evaluation fixtures match their text files and the protocol.")


if __name__ == "__main__":
    main()
