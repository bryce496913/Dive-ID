"""Offline prompt assembly only. No generation or approval API."""
import argparse
import csv
import hashlib
import json
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "Data/SpeciesIllustrations"
STYLES = DATA / "Styles"
REPORT = ROOT / "Reports/IllustrationReview"
CATALOGUE = ROOT / "DiveID/Resources/IdentificationPacks/Global/Creatures.json"
# Frozen CC-002 replay and the owner-authorized CX-006-R1 amendment only.
CC002 = "80b93b74bd41677ae8096395c41463c71d0c4936342a671e30fc79b6fdbe3d5c"
CX006_R1 = "7ed9e2fc8830a72cd3b581f60b2f33c9020a8958f382982e6e6921bcf1c31028"
CONTRACT_DIGESTS = frozenset((CC002, CX006_R1))
VERSION = "cx002.1"
PROFILE = "6ea9747c3de63e6b6671b41378f0716627496bda8b478e2e095eb919a9b5a357"


def draft_profile():
    path = STYLES / "draft.json"
    source = ROOT / "Docs/assets/ASSET_CONTRACT.md"
    if (hashlib.sha256(path.read_bytes()).hexdigest() != PROFILE or
            hashlib.sha256(source.read_bytes()).hexdigest() not in CONTRACT_DIGESTS):
        raise ValueError("contract changed, reconcile with Claude Code")
    return load(path)



def load(path):
    return json.loads(Path(path).read_text(encoding="utf8"))


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, allow_nan=False).encode()).hexdigest()


@lru_cache
def catalogue():
    return {r["id"]: r for r in load(CATALOGUE)}


def groups(path=STYLES / "groups-v1.csv"):
    with Path(path).open(encoding="utf8") as source:
        rows = list(csv.DictReader(source, delimiter="|"))
    result = {r["id"]: r for r in rows}
    if len(result) != len(rows) or any(not all(r.values()) for r in rows):
        raise ValueError("duplicate or incomplete anatomical template")
    return result


def require(obj, keys):
    if not isinstance(obj, dict):
        raise ValueError("object required")
    for key in keys.split():
        if not isinstance(obj.get(key), str) or not obj[key].strip():
            raise ValueError("missing text: " + key)


def validate(record):
    # The null-valued skeleton is the required field inventory.
    skeleton = load(DATA / "research-template.json")
    for section, fields in skeleton.items():
        if section == "references":
            continue
        values = record[section]
        if not isinstance(values, dict) or set(values) != set(fields):
            raise ValueError("wrong fields: " + section)
        for key, value in values.items():
            if value is not None:
                require(values, key)
    if set(record) != set(skeleton):
        raise ValueError("unknown section")
    identity = record["identity"]
    require(identity, "speciesID acceptedName commonName")
    require(record["presentation"], "group view orientation posture canvas")
    row = catalogue()[identity["speciesID"]]
    if (identity["acceptedName"], identity["commonName"]) != (row["scientificName"], row["commonName"]):
        raise ValueError("catalogue mismatch")
    variant = record["variant"]["id"]
    variants = {v["id"]: v for v in row["appearanceVariants"]}
    if variant != "default" and (variant not in variants or
                                 variants[variant]["lifeStage"] != record["variant"]["stage"]):
        raise ValueError("unknown variant or stage")
    if not isinstance(record["references"], list):
        raise ValueError("expected reference array")
    ids = set()
    for ref in record["references"]:
        require(ref, "id title type reliability usage date scope")
        if set(ref) != set(skeleton["references"][0]) or ref["id"] in ids:
            raise ValueError("invalid reference")
        ids.add(ref["id"])
    return row


def build(record, concept="baseline", mode="experiment", style=None, group=None,
          contract=None, anchors=None, revision=None, variant=None, presentation=None):
    row = validate(record)
    v = record["variant"]
    if variant is not None and variant != v["id"]:
        raise ValueError("variant conflict")
    p = record["presentation"] if presentation is None else presentation
    require(p, "group view orientation posture canvas")
    g = groups()[p["group"]] if group is None else group
    require(g, "id groups view orientation posture canvas silhouette expose risk check exclude exception override")
    if g["id"] != p["group"]:
        raise ValueError("group conflict")
    style = load(STYLES / "marine-naturalist-v1.json") if style is None else style
    require(style, "version status common exclude")
    require(style["renderings"], concept)
    profile = draft_profile()
    contract = profile if contract is None else contract
    if contract != profile:
        raise ValueError("unrecognized contract. Review CC-002 before adapting.")
    anchors = load(STYLES / "anchors.json") if anchors is None else anchors
    if anchors["style"] != style["version"] or not isinstance(anchors["approved"], list):
        raise ValueError("style reference conflict")
    for link in anchors["approved"]:
        require(link, "id digest decision")
    warnings = []
    if mode == "production":
        warnings.append("Historical CC-001 profile only. Use Tools/AssetContract for CC-002 records")
    elif mode != "experiment":
        raise ValueError("unknown mode")
    if p["canvas"] != "4:3":
        warnings.append("Canvas conflict with draft")
    if p["view"] not in {"lateral","dorsal","ventral","frontal","oblique","detail"}:
        raise ValueError("unrecognized view")
    if anchors["approved"]:
        warnings.append("Anchor decision and input rights require independent confirmation")
    if any(p[k] != g[k] for k in ("view", "orientation", "posture")):
        warnings.append("Group and presentation conflict. Resolve with species evidence")
    review = record["review"]
    if record["identity"]["taxonomy"] != "verified" or not v["stage"]:
        warnings.append("Unverified identity or stage")
    if not record["references"] or not any(r["type"] == "visual" for r in record["references"]):
        warnings.append("Missing visual evidence")
    if not any(r["type"] == "visual" and r["stage"] == v["stage"] and v["stage"]
               for r in record["references"]):
        warnings.append("No stage-matched visual evidence")
    if not any(r["type"] in {"catalogue","authority"} for r in record["references"]):
        warnings.append("Missing taxonomic evidence")
    if (row["similarSpecies"] or record["identification"]["similar"]) and not record["identification"]["differences"]:
        warnings.append("Unresolved lookalike comparison")
    for section, keys in (("morphology", "bodyShape structures"),
                          ("coloration", "primary diagnostics"),
                          ("identification", "distinguish avoid")):
        for k in keys.split():
            if not record[section][k]:
                warnings.append("Missing " + section + "." + k)
    if review["status"] != "complete" or review["readiness"] != "cleared" or not review["reviewer"]:
        warnings.append("Independent evidence review incomplete")
    for gap in (review["conflicts"], review["missing"], record["identification"]["uncertainties"]):
        if gap:
            warnings.append(gap)
    unresolved = []
    for section in ("morphology", "coloration"):
        for key, value in record[section].items():
            if not value or value.lower() in ("unknown", "n/a", "unresolved"):
                unresolved.append(key)
    if unresolved:
        warnings.append("Resolve or justify non-applicability: " + ", ".join(unresolved))
    if not p["override"]:
        warnings.append("Resolve " + g["override"])
    asset = f"illus:{row['id']}:{v['id']}:{p['view']}"
    if revision is not None:
        require(revision, "assetID issue severity correction preserve instructions status")
        if revision["assetID"] != asset or revision["next"] <= revision["previous"]:
            raise ValueError("incorrect revision linkage")
        if (revision["status"] != "reviewed" or not revision.get("previousSHA256")
                or not revision.get("evidence")):
            warnings.append("Revision needs review")
    def describe(section):
        return ", ".join(f"{k}={x}" for k, x in section.items() if x)
    sections = {
        "A Style": style["common"] + " " + style["renderings"][concept],
        "B Anatomy": f"{g['groups']}. Expose where supported: {g['expose']}. Review task: {g['check']}. Species evidence overrides the group.",
        "C Identity": row["scientificName"] + " — " + row["commonName"],
        "D Diagnostics": describe(record["morphology"]) + ". " + describe(record["coloration"]) +
                         ". " + (record["identification"]["distinguish"] or "Diagnostic comparison unresolved") + ". " + (record["identification"]["differences"] or ""),
        "E Variant": describe(v),
        "F Composition": describe(p) + ". " + contract["composition"],
        "G Exclusions": style["exclude"] + " Avoid " + g["exclude"] + ". " +
                        (record["identification"]["avoid"] or "") + ". Never infer unknown traits.",
        "H Output": contract["technical"],
        "I Style anchors": ", ".join(a["id"] for a in anchors["approved"]) or "None. No photo inputs.",
        "J Revision": describe(revision) if revision else "Initial exploration."
    }
    prompt = "\n".join(f"{k}: {value.strip()}" for k, value in sections.items())
    return dict(promptVersion=VERSION, styleVersion=style["version"], concept=concept,
                templateVersion="groups-v1/" + g["id"], speciesID=row["id"], variant=v["id"],
                assetID=asset, evidence=[r["id"] for r in record["references"]],
                mode=mode, readiness="BLOCKED" if warnings else "EXPERIMENT_ONLY",
                warnings=warnings, approval=None, prompt=prompt,
                promptSHA256=hashlib.sha256(prompt.encode()).hexdigest(),
                inputsSHA256=digest([record, g, p, style, concept, contract, anchors, revision, mode]))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("research", type=Path)
    parser.add_argument("--dry-run", action="store_true", required=True)
    parser.add_argument("--concept", default="baseline")
    parser.add_argument("--mode", choices=["production", "experiment"], default="experiment")
    parser.add_argument("--variant")
    for key in ("style", "contract", "anchors", "revision", "presentation", "group"):
        parser.add_argument("--" + key, type=Path)
    args = vars(parser.parse_args())
    args.pop("dry_run")
    try:
        result = build(load(args.pop("research")), **{
            k: load(v) if isinstance(v, Path) else v for k, v in args.items()})
    except (KeyError, ValueError, TypeError, OSError) as exc:
        parser.error(str(exc))
    print(json.dumps(result, indent=2, ensure_ascii=False))
    raise SystemExit(1 if result["warnings"] else 0)
