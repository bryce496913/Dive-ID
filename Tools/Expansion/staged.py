"""Staged species sets the owner has let into the catalogue. The catalogue tools read them here.

A set is a folder Data/GlobalMarine/Expansion<n>/. It counts only while its Activation.json
names the hash of its Records.json: change a staged record and the publish stops until the
owner's decision covers the new text. With no Activation.json there is nothing here, and every
tool gives exactly what it gave before.
"""
import hashlib
import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
ROOT = REPO / "Data/GlobalMarine"
ACTIVATION = "Activation.json"


class ActivationError(ValueError):
    pass


def activated(root=ROOT):
    """[{folder, decision, records}] of the sets in the catalogue, oldest first."""
    out = []
    for path in sorted(Path(root).glob(f"Expansion*/{ACTIVATION}")):
        decision = json.loads(path.read_text(encoding="utf-8"))
        data = (path.parent / "Records.json").read_bytes()
        if hashlib.sha256(data).hexdigest() != decision["recordsSHA256"]:
            raise ActivationError(f"{path.parent.name}: the staged records changed after {decision['authorizedBy']} authorised them")
        left_out = set(decision.get("exclude", []))
        kept = [r for r in json.loads(data) if r["id"] not in left_out]
        for record in kept:
            record["similarSpecies"] = [s for s in record["similarSpecies"] if s["speciesID"] not in left_out]
        out.append({"folder": path.parent, "decision": decision, "records": kept})
    return out


def risk(root=ROOT):
    """Risk report rows of the activated records, in a review batch of their own."""
    sets = activated(root)
    if not sets:
        return {}
    import catalogue_validation
    rows = {}
    for item in sets:
        for record in item["records"]:
            flags = catalogue_validation.risk_flags(record)
            rows[record["id"]] = {"batch": item["decision"]["batch"], "flags": flags, "score": catalogue_validation.risk_score(flags), "ownerAddition": True}
    return rows


def distribution(root=ROOT):
    """{server:code: staged distribution} of the activated records."""
    return {key: row["distribution"] for item in activated(root) for key, row in json.loads((item["folder"] / "SourceFacts.json").read_text(encoding="utf-8"))["species"].items()}


def observations(root=ROOT):
    """{species ID: evidence row} of the activated records."""
    rows = {}
    for item in activated(root):
        wanted = {r["id"] for r in item["records"]}
        for line in (item["folder"] / "Observations.jsonl").read_text(encoding="utf-8").splitlines():
            row = json.loads(line)
            if row["id"] in wanted:
                rows[row["id"]] = row
    return rows
