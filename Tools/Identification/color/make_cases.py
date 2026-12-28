#!/usr/bin/env python3
"""Builds the colour-relation evaluation fixtures from the text files beside this script.

  make_cases.py           writes DiveIDTests/Fixtures/ColorDevelopment.v1.json and ColorCheck.v1.json
  make_cases.py --check   fails when a fixture is not what the text files say, or a frozen file changed

Each case is one sighting twice, in words and as choices in the visual builder, with what must be
read from the words and, where one can say, which animals fit. Data/Evaluation/ColorProtocol.v1.json
says what each set is for and freezes them.
"""
import hashlib, importlib.util, json, pathlib, sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[2]
FIXTURES = ROOT / "DiveIDTests" / "Fixtures"
PROTOCOL = ROOT / "Data" / "Evaluation" / "ColorProtocol.v1.json"
PACK = ROOT / "DiveID" / "Resources" / "IdentificationPacks" / "Global" / "Creatures.json"
sys.path.insert(0, str(HERE.parent / "guided"))
spec = importlib.util.spec_from_file_location("visual_cases", HERE.parent / "visual" / "make_cases.py")
visual_cases = importlib.util.module_from_spec(spec)
spec.loader.exec_module(visual_cases)
PROVENANCE = ("Written by an agent for CC-007D on 2026-12-28, before any data, mapping or ranking of that pass changed. No diver "
              "wrote these. The animals that fit come from general field-guide knowledge, not from the app's records, so a record "
              "can disagree. Not reviewed by a person. Never use as evidence about a species.")


def suite(path, prefix, suite_id, species):
    cases = []
    for number, line in enumerate(path.read_text().splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        where = f"{path.name}:{number}"
        cells = [cell.strip() for cell in line.split("|")]
        if len(cells) != 6:
            raise SystemExit(f"{where}: {len(cells)} columns, not 6")
        text, chosen, fits, lower, readings, tags = cells
        names = lambda cell: [name.strip() for name in cell.split(",") if name.strip()]
        missing = [name for name in names(fits) + names(lower) if name not in species]
        if missing:
            raise SystemExit(f"{where}: not in the pack: {missing}")
        cases.append({"id": f"{prefix}{len(cases) + 1:03d}", "tags": tags.split(), "text": text, "visual": visual_cases.choices(chosen, where),
                      "species": names(fits), "lower": names(lower), "readings": readings.split()})
    return json.dumps({"schemaVersion": 1, "suiteID": suite_id, "provenance": PROVENANCE, "cases": cases}, indent=1, ensure_ascii=False) + "\n"


def main():
    species = {item["scientificName"] for item in json.loads(PACK.read_text())}
    outputs = {FIXTURES / "ColorDevelopment.v1.json": suite(HERE / "development.txt", "c", "colour-development.v1", species),
               FIXTURES / "ColorCheck.v1.json": suite(HERE / "check.txt", "k", "colour-check.v1", species)}
    if "--check" not in sys.argv:
        for path, text in outputs.items():
            path.write_text(text)
            print(path.relative_to(ROOT), hashlib.sha256(text.encode()).hexdigest(), len(json.loads(text)["cases"]))
        return
    bad = [str(path.relative_to(ROOT)) for path, text in outputs.items() if not path.exists() or path.read_text() != text]
    frozen = json.loads(PROTOCOL.read_text())["fixtureSHA256"]
    bad += [f"{name} (frozen)" for name, digest in frozen.items() if hashlib.sha256((FIXTURES / name).read_bytes()).hexdigest() != digest]
    if bad:
        raise SystemExit("Out of date: " + ", ".join(bad))
    print("Colour evaluation fixtures match their text files and the protocol.")


if __name__ == "__main__":
    main()
