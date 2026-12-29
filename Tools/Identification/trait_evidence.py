#!/usr/bin/env python3
"""Check researched trait evidence before anyone relies on it.

    python3 Tools/Identification/trait_evidence.py FILE_OR_FOLDER...

One file per species, in the format of trait-evidence.schema.json. This only checks: nothing
here changes the catalogue, and nothing in the app reads these files. It exits 1 on any error.
"""
import json
import re
import sys
from pathlib import Path
from urllib.parse import unquote

HERE = Path(__file__).resolve().parent
SCHEMA = json.loads((HERE / "trait-evidence.schema.json").read_text())
CATALOGUE = HERE.parents[1] / "DiveID/Resources/IdentificationPacks/Global/Creatures.json"
AGENTS = re.compile(r"\b(codex|claude|chatgpt|gpt|openai|anthropic|agent|bot|ai)\b", re.I)
# Older files call some excerpts "high"; what became of each is in ExcerptVerification.jsonl.
EXCERPTS_COUNT_FOR_NOTHING_SINCE = "2026-12-29"
TYPES = {"object": dict, "array": list, "string": str, "null": type(None)}


def shape_errors(value, schema, at="file"):
    """The parts of JSON Schema that trait-evidence.schema.json uses; no extra package needed."""
    if "$ref" in schema:
        schema = SCHEMA["$defs"][schema["$ref"].rsplit("/", 1)[1]]
    if "const" in schema and value != schema["const"]:
        return [f"{at}: must be {schema['const']!r}"]
    if "enum" in schema and value not in schema["enum"]:
        return [f"{at}: {value!r} is not one of {', '.join(map(str, schema['enum']))}"]
    kinds = schema.get("type")
    if kinds:
        kinds = [kinds] if isinstance(kinds, str) else kinds
        if not isinstance(value, tuple(TYPES[k] for k in kinds)):
            return [f"{at}: must be {' or '.join(kinds)}"]
    found = []
    if isinstance(value, str):
        if len(value.strip()) < schema.get("minLength", 0):
            found.append(f"{at}: too short")
        if "pattern" in schema and not re.search(schema["pattern"], value):
            found.append(f"{at}: {value!r} is not in the expected form")
    elif isinstance(value, list):
        if len(value) < schema.get("minItems", 0):
            found.append(f"{at}: needs at least {schema['minItems']}")
        for n, item in enumerate(value):
            found += shape_errors(item, schema.get("items", {}), f"{at}[{n}]")
    elif isinstance(value, dict):
        known = schema.get("properties", {})
        found += [f"{at}: {name} is missing" for name in schema.get("required", []) if name not in value]
        if schema.get("additionalProperties") is False:
            found += [f"{at}: {name} is not a field" for name in value if name not in known]
        for name, item in value.items():
            if name in known:
                found += shape_errors(item, known[name], f"{at}.{name}" if at != "file" else name)
    return found


def is_excerpt(source):
    return "excerpt" in (source["citation"] + " " + (source.get("statement") or "")).lower()


def other_species(url, name, names):
    """The other catalogue species an address is about, or None."""
    words = re.findall(r"[A-Za-z]+", unquote(url or "").split("//")[-1])
    lower = {n.lower(): n for n in names}
    found = {lower[pair] for pair in (" ".join(p).lower() for p in zip(words, words[1:])) if pair in lower}
    return sorted(found)[0] if found and name not in found else None


def errors(evidence, names):
    """`names` maps species IDs to scientific names."""
    found = shape_errors(evidence, SCHEMA)
    if found:
        return found
    name = names.get(evidence["speciesID"])
    if name is None:
        found.append(f"speciesID: {evidence['speciesID']} is not in the catalogue")
    elif name != evidence["scientificName"]:
        found.append(f"scientificName: the catalogue calls {evidence['speciesID']} {name}")
    seen = set()
    for n, trait in enumerate(evidence["traits"]):
        at, review = f"traits[{n}]", trait["review"]
        key = (trait["trait"], trait["location"], trait["variant"], trait["value"])
        if key in seen:
            found.append(f"{at}: the same trait twice")
        seen.add(key)
        addresses = [s["url"] or s["citation"].strip().lower() for s in trait["sources"]]
        if len(set(addresses)) < len(addresses):
            found.append(f"{at}.sources: the same source twice is one source")
        for n_source, source in enumerate(trait["sources"]):
            other = other_species(source["url"], evidence["scientificName"], names.values())
            if other:
                found.append(f"{at}.sources[{n_source}]: its address is about {other}")
            if source["url"] is None and trait["value"] and not re.search(r"\d|^EXAMPLE", source["citation"]):
                found.append(f"{at}.sources[{n_source}]: no address, year or page: nobody can find it")
        leads = [s for s in trait["sources"] if is_excerpt(s)]
        if trait["confidence"] != "low" and len(leads) == len(trait["sources"]) and max(s["accessedDate"] for s in leads) >= EXCERPTS_COUNT_FOR_NOTHING_SINCE:
            found.append(f"{at}.confidence: seen only in a search excerpt, which is a lead: low until its page is read")
        if trait["confidence"] == "high" and len({s["citation"].strip().lower() for s in trait["sources"]}) < 2:
            found.append(f"{at}.confidence: high needs two independent sources")
        if review["status"] == "unreviewed" and (review["reviewer"] or review["date"]):
            found.append(f"{at}.review: unreviewed, yet it names a reviewer or a date")
        if review["status"] != "unreviewed":
            if not review["reviewer"] or not review["date"]:
                found.append(f"{at}.review: a decision needs its reviewer and date")
            elif AGENTS.search(review["reviewer"]):
                found.append(f"{at}.review.reviewer: only a named human decides, not {review['reviewer']}")
            if review["status"] == "accepted" and trait["value"] is None:
                found.append(f"{at}.review: there is no value to accept")
    return found


def main(arguments):
    if not arguments:
        sys.exit(__doc__)
    files = [f for a in map(Path, arguments) for f in (sorted(a.glob("*.json")) if a.is_dir() else [a])]
    names = {r["id"]: r["scientificName"] for r in json.loads(CATALOGUE.read_text())}
    failed = 0
    for file in files:
        try:
            found = errors(json.loads(file.read_text()), names)
        except (OSError, ValueError) as error:
            found = [f"can't be read: {error}"]
        failed += bool(found)
        for line in found:
            print(f"{file}: {line}")
    print(f"{len(files)} files, {failed} with errors")
    sys.exit(1 if failed or not files else 0)


if __name__ == "__main__":
    main(sys.argv[1:])
