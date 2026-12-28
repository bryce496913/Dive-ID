#!/usr/bin/env python3
"""Fetch the Wikipedia articles about the catalogue's species, as a second source beside FishBase.

    python3 Tools/Identification/wikipedia.py [--language de] [--cache FOLDER] [--workers N]

Reads a published snapshot of Wikipedia (TensorFlow Datasets, 1 June 2023), 21 GB in 256
files for English and 5 to 10 GB for each other language of wikipedia-languages.json, one file at a time in memory, and keeps only articles whose first sentence is about a
species of the catalogue: about 10 MB. Every file is checked against the checksum in
its snapshot file. A stopped run continues where it was. The articles stay in the
cache, which Git ignores: the repository gets observations and a link, never the text.
Articles are CC BY-SA; each observation names its article.
"""
import argparse
import base64
import hashlib
import json
import re
import struct
import sys
import urllib.request
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
SNAPSHOT = HERE / "wikipedia-snapshot.json"
LANGUAGES = HERE / "wikipedia-languages.json"
CACHE = REPO / "Data/Identification/cache"
BINOMIAL = re.compile(r"\b([A-Z][a-z]+) ([a-z][a-z-]{2,})\b")
# "Heniochus acuminatus is", and not "a parasite of Heniochus acuminatus" or "a genus of".
CAPITALIZED = re.compile(r"[A-Z][a-z]+")
VERB = re.compile(r"\b(?:is|are|was|were|may|can|refers?|has|have)\b")
# The same two in German, French, Spanish and Italian.
FOREIGN_VERB = re.compile(r"\b(?:ist|sind|war|wird|gehört|lebt|kann|est|sont|était|es|son|era|pertenece|è|sono|appartiene)\b")
FOREIGN_ANOTHER = re.compile(r"\b(?:ist|sind|est|es|è) (?:eine?|une?|una?|il|la|le) (?:\w+ )?(?:Gattung|Familie|Ordnung|Unterfamilie|Parasit\w*|genre|famille|ordre|género|familia|orden|genere|famiglia|ordine|parasit\w+)\b", re.I)
ANOTHER = re.compile(r"\b(?:is|are) (?:a|an|the) (?:\w+ )?(?:genus|family|parasit\w+|order|subfamily|list|disease|copepod|nematode|monogenean|trematode|tapeworm)\b", re.I)


def varint(data, i):
    value = shift = 0
    while True:
        byte = data[i]; i += 1
        value |= (byte & 127) << shift; shift += 7
        if byte < 128:
            return value, i


def fields(data):
    """The length-delimited fields of a protocol buffer message: all a tf.train.Example of strings has."""
    i = 0
    while i < len(data):
        key, i = varint(data, i)
        if key & 7 != 2:
            raise ValueError("not a string feature")
        size, i = varint(data, i)
        yield key >> 3, data[i:i + size]
        i += size


def example(data):
    found = {}
    for _, features in fields(data):
        for _, entry in fields(features):
            pair = dict(fields(entry))
            values = dict(fields(dict(fields(pair[2])).get(1, b"")))
            found[pair[1].decode()] = values.get(1, b"").decode("utf-8", "replace")
    return found


def tf_records(data):
    """The records of a TFRecord file: length, its checksum, the record, its checksum."""
    i = 0
    while i < len(data):
        size = struct.unpack("<Q", data[i:i + 8])[0]
        yield data[i + 12:i + 12 + size]
        i += 16 + size


def subject(title, text, names, foreign=False):
    """The catalogue species an article is about, or None. `names` maps binomials to IDs."""
    opening = re.split(r"(?<=[a-z)])\.\s", text[:900], maxsplit=1)[0]
    if (FOREIGN_ANOTHER if foreign else ANOTHER).search(opening):
        return None
    if re.fullmatch(BINOMIAL.pattern, title) and title not in names and title.split()[1] not in ("fish", "shark", "ray", "eel"):
        latin = {m.group(0) for m in BINOMIAL.finditer(opening)} & set(names)
        own = re.search(re.escape(title) + r",? \(([A-Z][a-z]+ [a-z-]+)", opening)  # "Moorish idol (Zanclus cornutus)": a common name of two words
        if title in opening and latin and not (own and own.group(1) in names):
            return None  # an article about another species that names one of ours
    # "The pennant coralfish (Heniochus acuminatus) is": before the verb, the name is the subject's.
    # "A bacterium that infects", "may refer to" and lists have it after.
    verb = (FOREIGN_VERB if foreign else VERB).search(opening)
    found = next((name for m in BINOMIAL.finditer(opening[:verb.start()] if verb else "") if (name := f"{m.group(1)} {m.group(2)}") in names), None)
    return found or (title if title in names else None)


def synonyms(names, tables):
    """Older names that belong to one catalogue species only, from FishBase's own list."""
    sys.path.insert(0, str(HERE.parent / "FishBaseIntake"))
    import fetch
    owners = {}
    codes = {(s["stableSourceID"].split(":")[0], int(s["stableSourceID"].rsplit(":", 1)[1])): r["id"] for r in names.values() for s in r["dataSources"] if ":SpecCode:" in s["stableSourceID"]}
    for server, source in (("fb", "FishBase"), ("slb", "SeaLifeBase")):
        for row in fetch.read_table(fetch.load_manifest(), tables, server, "synonyms", ["SynGenus", "SynSpecies", "SpecCode", "Status"], offline=True):
            if not re.search("misapplied|ambiguous", str(row["Status"])):
                owners.setdefault(f"{row['SynGenus']} {row['SynSpecies']}", set()).add(codes.get((source, row["SpecCode"])))
    return {name: next(iter(ids)) for name, ids in owners.items() if name not in names and len(ids) == 1 and None not in ids}


def read_file(job):
    base, name, checksum, names, foreign = job
    error = None
    for _ in range(4):
        try:
            with urllib.request.urlopen(f"{base}/{name}", timeout=120) as response:
                data = response.read()
            break
        except OSError as problem:
            error = problem
    else:
        return name, f"can't be fetched: {error}", []
    if base64.b64encode(hashlib.md5(data).digest()).decode() != checksum:
        return name, "its checksum is wrong", []
    kept, genera = [], {n.split()[0] for n in names}
    for record in tf_records(data):
        article = example(record)
        # `subject` needs one of the names in the opening or the title: most articles have no genus of ours there.
        if article["title"] not in names and genera.isdisjoint(CAPITALIZED.findall(article["text"][:900])):
            continue
        about = subject(article["title"], article["text"], names, foreign)
        if about:
            kept.append({"id": names[about], "name": about, "title": article["title"], "text": article["text"]})
    return name, None, kept


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--cache", type=Path, default=CACHE)
    parser.add_argument("--language", default="en", help="en, or a language of wikipedia-languages.json")
    parser.add_argument("--tables", type=Path, help="fetch.py's folder, to find articles under older names too (needs pyarrow)")
    parser.add_argument("--workers", type=int, default=4)
    options = parser.parse_args()
    foreign = options.language != "en"
    snapshot = json.loads(LANGUAGES.read_text())[options.language] if foreign else json.loads(SNAPSHOT.read_text())
    catalogue = json.loads((REPO / "DiveID/Resources/IdentificationPacks/Global/Creatures.json").read_text())
    records_by_name = {r["scientificName"]: r for r in catalogue}
    names = {name: r["id"] for name, r in records_by_name.items()}
    if options.tables:
        names |= synonyms(records_by_name, options.tables)
    parts = options.cache / (f"wikipedia-{options.language}" if foreign else "wikipedia")
    parts.mkdir(parents=True, exist_ok=True)
    jobs = [(snapshot["base"], name, checksum, names, foreign) for name, checksum in snapshot["files"].items() if not (parts / f"{name}.jsonl").exists()]
    failed = 0
    with ProcessPoolExecutor(options.workers) as pool:
        for name, error, kept in pool.map(read_file, jobs):
            if error:
                failed += 1
                print(f"{name}: {error}", file=sys.stderr)
                continue
            (parts / f"{name}.jsonl").write_text("".join(json.dumps(a, ensure_ascii=False) + "\n" for a in kept), encoding="utf-8")
    articles = [json.loads(line) for part in sorted(parts.glob("*.jsonl")) for line in part.read_text(encoding="utf-8").splitlines()]
    print(f"{len(articles)} articles about {len({a['id'] for a in articles})} species")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
