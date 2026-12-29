#!/usr/bin/env python3
"""What became of every fact that was found in a search excerpt.

    python3 Tools/Identification/verification.py check      # every excerpt fact has a valid record
    python3 Tools/Identification/verification.py status     # outcomes, and what the app may use
    python3 Tools/Identification/verification.py queue      # what still has to be read, by website

An excerpt is a lead: it says where to look. Such a fact stays in its research file as it was
written; `Data/Identification/Verification/ExcerptVerification.jsonl` says what reading the source
showed, and `enrich.py build` follows that. Nothing is lost when an outcome changes: build again.

An agent's check is not a human review, and no record here may say it is.
"""
import argparse
import hashlib
import json
import re
from collections import Counter, defaultdict
from pathlib import Path
from urllib.parse import urlparse

import trait_evidence

REPO = Path(__file__).resolve().parents[2]
RESEARCH = REPO / "Data/Identification/Research"
FOLDER = REPO / "Data/Identification/Verification"
REGISTER = FOLDER / "ExcerptVerification.jsonl"
POLICY = FOLDER / "Policy.json"

CONFIRMED = {"SOURCE_CONFIRMED", "INDEPENDENTLY_CORROBORATED"}
WRONG = {"INCORRECT_EXTRACTION", "WRONG_SPECIES", "WRONG_VARIANT", "CONFLICTING_EVIDENCE"}
OPEN = {"PARTIALLY_SUPPORTED", "SOURCE_UNAVAILABLE", "INSUFFICIENT_EVIDENCE", "PENDING_HUMAN_REVIEW"}
OUTCOMES = CONFIRMED | WRONG | OPEN
# What the app may do with a fact nobody could check. "supporting": it helps to rank, and the engine never
# counts it towards a good or strong match. "excluded": the app doesn't have it.
POLICIES = {"supporting", "excluded"}
AGENTS = trait_evidence.AGENTS
FIELDS = ("id", "speciesID", "name", "file", "variant", "fact", "sources", "extraction", "outcome", "checked")


def is_lead(trait):
    """It rests on a search excerpt somewhere. """
    return any(trait_evidence.is_excerpt(s) for s in trait["sources"])


def fact_id(species, trait):
    """Made from the fact and its sources, so an edited fact is a new one that nobody has checked."""
    text = "|".join([trait["trait"], str(trait["value"]), str(trait["location"]), trait["variant"], *sorted(s.get("url") or s["citation"] for s in trait["sources"])])
    return f"{species}#{hashlib.sha256(text.encode()).hexdigest()[:10]}"


def register(path=None):
    path = path or REGISTER
    return {row["id"]: row for row in map(json.loads, path.read_text(encoding="utf-8").splitlines())} if path.exists() else {}


def policy(path=None):
    path = path or POLICY
    value = json.loads(path.read_text(encoding="utf-8"))["unresolved"] if path.exists() else "excluded"
    if value not in POLICIES:
        raise SystemExit(f"{path.name}: unresolved must be one of {', '.join(sorted(POLICIES))}, not {value!r}")
    return value


def eligibility(row):
    """What the app may do with a checked fact: use it, use its correction, leave it out, or follow the policy."""
    if row is None:
        return "withheld"  # an excerpt nobody has looked into is only a lead
    if row["outcome"] in CONFIRMED:
        return "eligible"
    if row.get("corrected"):
        return "corrected"
    return "withheld" if row["outcome"] in WRONG else "unresolved"


def for_runtime(species, trait, rows, unresolved):
    """(the trait the app may use or None, whether it is unconfirmed)."""
    if not is_lead(trait):
        return trait, False
    if trait["review"]["status"] == "accepted":
        return trait, False  # a named person read it
    row = rows.get(fact_id(species, trait))
    state = eligibility(row)
    if state == "eligible":
        return trait, False
    if state == "corrected":
        return {**trait, **row["corrected"]}, False
    # Facts CC-007E already kept back as doubtful stay back: only a reading brings one in.
    if state == "unresolved" and unresolved == "supporting" and trait["confidence"] != "low":
        return trait, True
    return None, False


def traits():
    for path in sorted(RESEARCH.glob("*.json")):
        evidence = json.loads(path.read_text(encoding="utf-8"))
        for n, trait in enumerate(evidence["traits"]):
            yield path, evidence, n, trait


def errors(rows, facts):
    """`facts` are (file name, evidence, trait) of the excerpt facts there are now."""
    found, current = [], {}
    for name, evidence, trait in facts:
        key = fact_id(evidence["speciesID"], trait)
        if key in current:
            found.append(f"{name}: the same excerpt fact twice: {trait['trait']} {trait['value']}")
        current[key] = (name, evidence, trait)
        if key not in rows:
            found.append(f"{name}: nobody has looked into the excerpt fact {trait['trait']} {trait['value']!r}; add it to {REGISTER.name}")
    for key, row in rows.items():
        at = f"{REGISTER.name}: {row.get('name')} {key}"
        lacking = [f for f in FIELDS if f not in row]
        if lacking:
            found.append(f"{at}: {', '.join(lacking)} missing"); continue
        if row["outcome"] not in OUTCOMES:
            found.append(f"{at}: outcome {row['outcome']!r} is unknown")
        if key not in current and not row.get("closed"):
            found.append(f"{at}: no research file has this fact any more")
        if key in current:
            _, evidence, trait = current[key]
            if (row["speciesID"], row["name"]) != (evidence["speciesID"], evidence["scientificName"]):
                found.append(f"{at}: the fact is about {evidence['scientificName']}")
            if row["variant"] != trait["variant"]:
                found.append(f"{at}: the fact is about another form ({trait['variant']})")
        source = row.get("verifiedWith")
        needs = row["outcome"] in CONFIRMED | WRONG | {"PARTIALLY_SUPPORTED"}
        if needs and not (source and source.get("source") and source.get("url") and row.get("method")):
            found.append(f"{at}: {row['outcome']} without saying what was read and how")
        if row["outcome"] in WRONG | {"PARTIALLY_SUPPORTED"} and not row.get("note"):
            found.append(f"{at}: {row['outcome']} without saying what is wrong")
        if row["outcome"] == "INDEPENDENTLY_CORROBORATED" and source and source.get("url") in {s.get("url") for s in row["sources"]}:
            found.append(f"{at}: its own source can't corroborate it independently")
        if row["outcome"] in CONFIRMED and re.search(r"excerpt", json.dumps([source, row.get("method")]), re.I):
            found.append(f"{at}: an excerpt can't confirm an excerpt")
        if row["outcome"] in CONFIRMED and row.get("corrected"):
            found.append(f"{at}: confirmed as written, yet corrected")
        review = row.get("humanReview")
        if review and (not review.get("reviewer") or not review.get("date") or AGENTS.search(review["reviewer"])):
            found.append(f"{at}: only a named person reviews; an agent's check goes in checkedBy")
    return found


def leads():
    return [(path.name, evidence, trait) for path, evidence, _, trait in traits() if is_lead(trait)]


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("command", choices=("check", "status", "queue"))
    options = parser.parse_args(arguments)
    rows, facts = register(), leads()
    if options.command == "check":
        found = errors(rows, facts)
        print("\n".join(found) if found else f"{len(facts)} excerpt facts, each with its record. Unresolved facts are {policy()}.")
        raise SystemExit(1 if found else 0)
    current = [(evidence, trait, rows.get(fact_id(evidence["speciesID"], trait))) for _, evidence, trait in facts]
    if options.command == "status":
        for title, chosen in (("used before CC-007F", [c for c in current if c[1]["confidence"] != "low"]), ("withheld before CC-007F", [c for c in current if c[1]["confidence"] == "low"])):
            print(f"{len(chosen)} {title}")
            for name, count in Counter(row["outcome"] if row else "not looked into" for _, _, row in chosen).most_common():
                print(f"  {count:4} {name}")
            print("  " + ", ".join(f"{name} {count}" for name, count in Counter(eligibility(row) for _, _, row in chosen).most_common()))
        print(f"Unresolved facts are {policy()}.")
        return
    sites = defaultdict(list)
    for evidence, trait, row in current:
        if eligibility(row) in ("unresolved",) or row is None:
            for source in trait["sources"]:
                sites[urlparse(source.get("url") or "").netloc or "no address"].append((evidence["scientificName"], trait["trait"], trait["value"], source.get("url")))
    for site, items in sorted(sites.items(), key=lambda s: -len(s[1])):
        print(f"{site}: {len(items)} facts, {len({i[0] for i in items})} species")
        for item in sorted(set(items), key=str):
            print("  " + " | ".join(str(i) for i in item))


if __name__ == "__main__":
    main()
