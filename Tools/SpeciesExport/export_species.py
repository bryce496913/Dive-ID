#!/usr/bin/env python3
"""Export every species in the app's catalogue for illustration work.

    python3 Tools/SpeciesExport/export_species.py                   # write exports/species/
    python3 Tools/SpeciesExport/export_species.py --check           # compare the files with the catalogue; write nothing
    python3 Tools/SpeciesExport/export_species.py --compare OLD.json  # also list what changed since an older master export

It writes five files: species_master_export.json and .csv, image_generation_queue.json,
species_data_issues.csv and species_export_report.md. It needs only Python 3, works offline,
reads the catalogue and never changes it, and never writes in Data/SpeciesIllustrations/,
where Codex keeps its progress. The queue is a list of requests, not a progress log.

The same catalogue always gives the same files: when nothing changed, the date and revision
already in them are kept. Values are copied from the catalogue. What it lacks is null or
empty here, never filled in.
"""
import argparse
import csv
import datetime
import hashlib
import io
import json
import re
import subprocess
import sys
from collections import Counter, defaultdict
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(REPO / "Tools/Expansion"), str(REPO / "Tools/CatalogReview")]
import staged  # noqa: E402
PACKS = REPO / "DiveID/Resources/IdentificationPacks"
RISK = REPO / "Data/GlobalMarine/FishBase/RiskReport.json"
LEGACY = REPO / "archive/legacy-species-images/legacy_image_manifest.json"
RECORDS = REPO / "Data/SpeciesIllustrations/Records"
OUT = REPO / "exports/species"
SCHEMA_VERSION = 1

READY, DESCRIPTION, IDENTITY, BLOCKED = "READY_FOR_RESEARCH", "DESCRIPTION_REVIEW_REQUIRED", "IDENTITY_REVIEW_REQUIRED", "BLOCKED"
READINESS = [READY, DESCRIPTION, IDENTITY, BLOCKED]
READINESS_MEANING = {
    READY: "Named, and at least one colour or marking is recorded. Still needs research before drawing.",
    DESCRIPTION: "Named, but the catalogue records neither a colour nor a marking. Find them in a reliable source first.",
    IDENTITY: "The name, taxonomy or a possible duplicate must be settled first.",
    BLOCKED: "No usable name or ID.",
}
# Catalogue life stages → the asset contract's variant attributes and key.
VARIANTS = {"juvenile": ("juvenile", None, "juvenile"), "male": ("adult", "male", "adult_male"), "female": ("adult", "female", "adult_female")}
# Fields of a catalogue record that say what the animal looks like.
APPEARANCE = ["summary", "distinguishingFeatures", "colors", "markings", "bodyShapes", "tailShape", "mouthAndHeadShape",
              "finAndSpineClues", "appearanceVariants", "minimumSizeCentimeters", "maximumSizeCentimeters", "measurements"]
IDENTITY_FIELDS = ["commonName", "scientificName", "aliases", "categories", "taxonomy"]
IMAGE_FIELDS = ["bundledImage", "imageAssetName"]
FIELD_NOTES = {
    "description": "The record's `summary`, unchanged.",
    "identificationFeatures": "Recorded body, tail, mouth, head, fin and spine traits together, unchanged. Each is also in its own field.",
    "distinguishingFeatures": "Unchanged. The app's own list; it repeats colours, markings and shapes in words and adds features found nowhere else.",
    "colours": "`colors`, unchanged. The catalogue lists colours alphabetically and does not say which is main.",
    "primaryColours": "Always null: the catalogue does not rank colours.",
    "secondaryColours": "Always null: the catalogue does not rank colours.",
    "patterns": "`markings`, unchanged.",
    "bodyShape": "`bodyShapes`, unchanged.",
    "finCharacteristics": "`finAndSpineClues`, unchanged. See also `tailShape`.",
    "size.typicalMinimumCentimeters": "Recorded for very few species; null elsewhere.",
    "regions": "The app's dive regions that list the species. Empty means it is in Global only.",
    "distribution": "Oceans, FAO areas and the range in words.",
    "similarSpecies": "`speciesId`s are in this file. The text is the catalogue's.",
    "lifeStages, colourPhases, sexualDimorphism": "Sorted from `appearanceVariants`. colourPhases is always empty: the catalogue records no phase. Null dimorphism means not recorded, not absent.",
    "imageStatus": "`unassigned` for every species since CC-002A.",
    "review": "The owner's approval of the text record. It approves no illustration.",
    "contentSHA256": "Of the catalogue record without its image fields. identitySHA256 covers names and taxonomy, appearanceSHA256 what it looks like.",
}


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(",", ":")).encode()).hexdigest()


def pick(record, fields):
    return {f: record.get(f) for f in fields}


# MARK: Catalogue

def load_catalogue(packs=PACKS):
    """(records, Global manifest, [regions]). Every listed pack is Global or drawn from it."""
    packs = Path(packs)
    records = json.loads((packs / "Global/Creatures.json").read_text())
    manifest = json.loads((packs / "Global/PackManifest.json").read_text())
    regions = []
    for path in sorted(packs.glob("*/PackManifest.json")):
        if path.parent.name == "Global": continue
        members = path.parent / "Members.json"
        if not members.is_file():
            raise SystemExit(f"{path.parent.name} has its own species file. Add it to this export before relying on the totals.")
        region = json.loads(path.read_text())
        regions.append({"id": region["id"], "name": region["displayName"], "packVersion": region["packVersion"],
                        "speciesIDs": json.loads(members.read_text())["speciesIDs"]})
    return records, manifest, regions


# MARK: Quality

ACTIONS = {
    "missing_common_name": "Use the scientific name, or send a data correction with a sourced English name.",
    "invalid_identity": "Settle the identity in the catalogue before drawing.",
    "potential_duplicate": "Decide whether these are one species before drawing either.",
    "missing_description": "Add a sourced description to the catalogue.",
    "missing_colour_and_markings": "Research both in a reliable source and list it as evidence. Send what you find as a data correction. Don't guess.",
    "missing_colours": "Research colours in a reliable source before drawing.",
    "missing_markings": "Check a reliable source: the animal may be plain, or its markings may be unrecorded.",
    "limited_description": "Research the species' distinguishing features before drawing.",
    "same_text_as_another_species": "Find what separates these species before drawing either.",
    "unclear_text": "Read the source and send a data correction.",
    "low_confidence_transcription": "Check this field against the source before relying on it.",
    "depth_outlier": "No effect on a drawing. Check the depth against the source.",
    "missing_distribution": "Check that the species belongs in a marine guide.",
    "incomplete_taxonomy": "Use the scientific name. Family and order can be added to the catalogue.",
    "placeholder_order": "No effect on a drawing. The source has no formal order for this family.",
    "updated_scientific_name": "Search older references under the earlier name too.",
    "missing_size": "Research the usual adult size if proportions depend on it.",
    "recorded_variation": "Draw the adult first. These forms may need their own images later.",
}
# "heuristic": this tool's rule. "intake flag": raised by the import tools. "recorded": a fact in the catalogue.
BASIS = {
    "missing_common_name": "recorded", "missing_description": "recorded", "missing_colour_and_markings": "recorded",
    "missing_colours": "recorded", "missing_markings": "recorded", "missing_distribution": "recorded", "missing_size": "recorded",
    "incomplete_taxonomy": "recorded", "updated_scientific_name": "recorded", "recorded_variation": "recorded",
    "placeholder_order": "recorded", "low_confidence_transcription": "intake flag", "depth_outlier": "intake flag",
}
IDENTITY_ISSUES = {"invalid_identity", "potential_duplicate"}
DESCRIPTION_ISSUES = {"missing_description", "missing_colour_and_markings", "unclear_text"}
FLAG_FIELDS = {"colors": "colours", "markings": "patterns", "fins": "finCharacteristics", "head": "mouthAndHeadShape", "tail_shapes": "tailShape",
               "tailShape": "tailShape", "behaviors": "behaviour", "habitats": "habitat", "features": "distinguishingFeatures",
               "negation_scope": "distinguishingFeatures"}


def quality_issues(records, risk):
    """{species ID: [(category, affected field, description)]}. Reads; decides nothing about the facts."""
    records = sorted(records, key=lambda r: r["id"])
    names, sources, text = defaultdict(list), defaultdict(list), defaultdict(list)
    for r in records:
        names[(r["scientificName"] or "").lower()].append(r)
        for s in r["dataSources"]:
            if s.get("stableSourceID"): sources[s["stableSourceID"]].append(r)
        text[(r["summary"], tuple(r["distinguishingFeatures"]))].append(r)
    issues = {}
    for r in records:
        found = issues.setdefault(r["id"], [])
        add = lambda category, field, message: found.append((category, field, message))
        name, taxonomy = r["scientificName"] or "", r["taxonomy"] or {}
        if not r["commonName"]: add("missing_common_name", "commonName", "No common name.")
        elif r["commonName"] == name: add("missing_common_name", "commonName", "No English common name is recorded; the scientific name stands in for it.")
        if not re.fullmatch(r"[A-Z][a-z]+(-[a-z]+)? [a-z-]+( [a-z-]+)?", name):
            add("invalid_identity", "scientificName", f"“{name}” is not a genus and species.")
        if taxonomy.get("acceptedScientificName") not in (None, name):
            add("invalid_identity", "scientificName", f"The accepted name is recorded as {taxonomy['acceptedScientificName']}.")
        if taxonomy.get("genus") not in (None, name.split(" ")[0]):
            add("invalid_identity", "taxonomy.genus", f"The genus is recorded as {taxonomy['genus']}.")
        twins = {o["id"]: o for o in names[name.lower()]}
        for s in r["dataSources"]:
            twins.update({o["id"]: o for o in sources.get(s.get("stableSourceID"), [])})
        for other in twins.values():
            if other["id"] != r["id"]: add("potential_duplicate", "scientificName", f"Shares a name or source record with {other['scientificName']} ({other['id']}).")
        if not (r["summary"] or "").strip(): add("missing_description", "description", "No description.")
        if not r["colors"] and not r["markings"]: add("missing_colour_and_markings", "colours, patterns", "Neither a colour nor a marking is recorded.")
        elif not r["colors"]: add("missing_colours", "colours", "No colour is recorded.")
        elif not r["markings"]: add("missing_markings", "patterns", "No marking is recorded.")
        if len(r["distinguishingFeatures"]) < 2:
            add("limited_description", "distinguishingFeatures", "Only one distinguishing feature: " + " ".join(r["distinguishingFeatures"])
                if r["distinguishingFeatures"] else "No distinguishing feature.")
        for other in text[(r["summary"], tuple(r["distinguishingFeatures"]))]:
            if other["id"] != r["id"]:
                add("same_text_as_another_species", "distinguishingFeatures", f"Description and features are the same as {other['scientificName']} ({other['id']}).")
        everything = [r["summary"] or ""] + r["distinguishingFeatures"]
        if any("\ufffd" in t or re.search(r"Ã.|â€", t) for t in everything): add("unclear_text", "description", "The text contains damaged characters.")
        if "Mimics the species." in r["distinguishingFeatures"]: add("unclear_text", "distinguishingFeatures", "“Mimics the species.” does not say which species.")
        for flag in risk.get(r["id"], {}).get("flags", []):
            kind, _, detail = flag.partition(":")
            if kind == "trait_ambiguous":
                fields = ", ".join(dict.fromkeys(FLAG_FIELDS.get(d, d) for d in detail.split("/")))
                add("low_confidence_transcription", fields, f"The import could not read every source statement about: {detail.replace('/', ', ')}. Some may be missing here.")
            elif kind == "depth_outlier": add("depth_outlier", "depth", "The import flagged an unusual depth.")
            elif kind == "near_verbatim": add("low_confidence_transcription", "distribution", "The import flagged the range as close to the source's wording.")
        if not r["regions"] and not r["subregions"]: add("missing_distribution", "distribution", "No ocean or FAO area is recorded.")
        lacking = [f for f in ("family", "order", "taxonomicClass") if not taxonomy.get(f)]
        if lacking: add("incomplete_taxonomy", "taxonomy", "Not recorded: " + ", ".join(lacking) + ".")
        elif "/" in taxonomy["order"]: add("placeholder_order", "taxonomy.order", f"The order is recorded as {taxonomy['order']}.")
        if taxonomy.get("sourceScientificName") not in (None, name):
            add("updated_scientific_name", "scientificName", f"First listed as {taxonomy['sourceScientificName']}.")
        if r["maximumSizeCentimeters"] is None: add("missing_size", "size", "No maximum size is recorded.")
        if r["appearanceVariants"]:
            add("recorded_variation", "lifeStages, sexualDimorphism", "Recorded forms: " + " ".join(v["description"] for v in r["appearanceVariants"]))
    return issues


def readiness(record, issues):
    kinds = {i[0] for i in issues}
    if not record.get("id") or not (record.get("scientificName") or record.get("commonName")): return BLOCKED
    if kinds & IDENTITY_ISSUES: return IDENTITY
    return DESCRIPTION if kinds & DESCRIPTION_ISSUES else READY


# MARK: Documents

def variant(v):
    stage, sex, key = VARIANTS[v["lifeStage"]]
    return {"catalogueVariantId": v["id"], "variantKey": key, "lifeStage": stage, "sex": sex, "description": v["description"],
            "colours": v["colors"], "patterns": v["markings"], "bodyShape": v["bodyShapes"], "distinguishingFeatures": v["distinguishingFeatures"],
            "minimumSizeCentimeters": v["minimumSizeCentimeters"], "maximumSizeCentimeters": v["maximumSizeCentimeters"]}


def master_record(r, regions, names, issues):
    if any(r.get(f) is not None for f in IMAGE_FIELDS):
        raise SystemExit(f"{r['id']} has an image assigned. Species images were retired in CC-002A.")
    taxonomy, sizes = r["taxonomy"] or {}, r["measurements"] or {}
    variants = [variant(v) for v in r["appearanceVariants"]]
    sexes = [v for v in variants if v["sex"]]
    clean = {k: v for k, v in r.items() if k not in IMAGE_FIELDS}
    return {
        "speciesId": r["id"], "scientificName": r["scientificName"], "commonName": r["commonName"],
        "commonNameIsScientificName": r["commonName"] == r["scientificName"], "alternativeNames": r["aliases"],
        "category": r["categories"][0] if r["categories"] else None, "categories": r["categories"],
        "family": taxonomy.get("family"), "genus": taxonomy.get("genus"), "taxonomy": r["taxonomy"],
        "description": r["summary"],
        "identificationFeatures": r["bodyShapes"] + ([r["tailShape"]] if r["tailShape"] else []) + r["mouthAndHeadShape"] + r["finAndSpineClues"],
        "distinguishingFeatures": r["distinguishingFeatures"],
        "colours": r["colors"], "primaryColours": None, "secondaryColours": None, "patterns": r["markings"],
        "bodyShape": r["bodyShapes"], "tailShape": r["tailShape"], "mouthAndHeadShape": r["mouthAndHeadShape"], "finCharacteristics": r["finAndSpineClues"],
        "size": {"minimumCentimeters": r["minimumSizeCentimeters"], "maximumCentimeters": r["maximumSizeCentimeters"],
                 "typicalMinimumCentimeters": sizes.get("typicalObservedMinimumCentimeters"),
                 "typicalMaximumCentimeters": sizes.get("typicalObservedMaximumCentimeters"),
                 "maximumRecordedCentimeters": sizes.get("maximumRecordedCentimeters"), "measurementType": sizes.get("type"),
                 "measurementRecorded": r["measurements"] is not None},
        "depth": {"minimumMeters": r["minimumDepthMeters"], "maximumMeters": r["maximumDepthMeters"]},
        "habitat": {"types": r["habitats"], "typical": r["typicalHabitat"]},
        "regions": regions,
        "distribution": {"range": r["geographicRange"], "oceans": r["regions"], "areas": r["subregions"],
                         "occurrence": r["regionalOccurrence"], "occurrenceNotes": r["regionalOccurrenceNotes"]},
        "behaviour": r["behaviors"],
        "similarSpecies": [{"speciesId": s["speciesID"], "scientificName": names.get(s["speciesID"], (None, None))[0],
                            "commonName": names.get(s["speciesID"], (None, None))[1], "distinguishingText": s["distinguishingText"]} for s in r["similarSpecies"]],
        "lifeStages": [v for v in variants if not v["sex"]], "colourPhases": [],
        "sexualDimorphism": {"recorded": True, "forms": sexes} if sexes else None,
        "cautions": r["cautions"], "keywords": r["keywords"],
        "sourceReferences": r["dataSources"], "review": r["review"],
        "dataQualityWarnings": [{"category": c, "field": f, "basis": BASIS.get(c, "heuristic"), "description": d} for c, f, d in issues],
        "imageStatus": "unassigned", "generationReadiness": readiness(r, issues),
        "contentSHA256": digest(clean), "identitySHA256": digest(pick(r, IDENTITY_FIELDS)), "appearanceSHA256": digest(pick(r, APPEARANCE)),
    }


def queue_request(m, photos):
    return {
        "requestId": f"request:{m['speciesId']}:primary",
        "speciesId": m["speciesId"], "scientificName": m["scientificName"], "commonName": m["commonName"],
        "category": m["category"], "family": m["family"], "description": m["description"],
        "visualIdentificationFeatures": m["identificationFeatures"], "distinguishingFeatures": m["distinguishingFeatures"],
        "colours": m["colours"], "patterns": m["patterns"], "bodyShape": m["bodyShape"], "tailShape": m["tailShape"],
        "mouthAndHeadShape": m["mouthAndHeadShape"], "finCharacteristics": m["finCharacteristics"],
        "maximumSizeCentimeters": m["size"]["maximumCentimeters"],
        "similarSpecies": m["similarSpecies"], "regions": m["regions"],
        "variant": "primary", "variantKey": "adult",
        "availableVariants": m["lifeStages"] + ((m["sexualDimorphism"] or {}).get("forms") or []),
        "referenceIds": [s["stableSourceID"] for s in m["sourceReferences"] if s.get("stableSourceID")],
        "referencePhotoId": photos.get(m["speciesId"]),
        "anatomicalTemplate": None, "generationStatus": "requested", "generationReadiness": m["generationReadiness"],
        "dataQualityWarnings": [f"{w['category']}: {w['description']}" for w in m["dataQualityWarnings"]],
        "reviewStatus": "not_reviewed", "approvalStatus": "not_approved",
        "assetRevision": 0, "productionAsset": None, "thumbnailAsset": None,
        "identitySHA256": m["identitySHA256"], "appearanceSHA256": m["appearanceSHA256"],
    }


def build(records, manifest, regions, risk, legacy):
    """(master document, queue document, issue rows), without provenance."""
    membership = defaultdict(list)
    for region in regions:
        for i in region["speciesIDs"]: membership[i].append(region["id"])
    unknown = set(membership) - {r["id"] for r in records}
    if unknown: raise SystemExit(f"{len(unknown)} region members are not in Global, first {sorted(unknown)[0]}")
    names = {r["id"]: (r["scientificName"], r["commonName"]) for r in records}
    issues = quality_issues(records, risk)
    ordered = sorted(records, key=lambda r: r["id"])
    species = [master_record(r, membership.get(r["id"], []), names, issues[r["id"]]) for r in ordered]
    catalogues = [{"id": manifest["id"], "name": manifest["displayName"], "packVersion": manifest["packVersion"], "entries": len(records), "source": "species file"}]
    catalogues += [{"id": g["id"], "name": g["name"], "packVersion": g["packVersion"], "entries": len(g["speciesIDs"]), "source": "drawn from global"} for g in regions]
    count = lambda field: dict(sorted(Counter(m[field] for m in species).items(), key=lambda x: (-x[1], x[0])))
    totals = {"uniqueSpecies": len({m["speciesId"] for m in species}), "catalogueEntries": sum(c["entries"] for c in catalogues),
              "inGlobalOnly": sum(not m["regions"] for m in species), "speciesPerCategory": count("category")}
    master = {
        "exportSchemaVersion": SCHEMA_VERSION, "provenance": None,
        "scope": "Every species the app lists. Not included: retired Caribbean and Tropical Pacific packs and other test fixtures, "
                 "import candidates never added, and names the import could not resolve.",
        "catalogues": catalogues, **totals, "fieldNotes": FIELD_NOTES, "species": species,
    }
    photos = {e["speciesID"]: e["imageID"] for e in legacy["images"]}
    queue = {
        "exportSchemaVersion": SCHEMA_VERSION, "provenance": None,
        "purpose": "One primary illustration request per species. Input for Codex, written only by Tools/SpeciesExport/export_species.py. "
                   "Don't record progress here: it belongs in Data/SpeciesIllustrations/Records/, which regenerating this file never touches.",
        "notes": {
            "generationStatus": "Always `requested`: the state each request starts in. Current states are in Codex's records.",
            "assetRevision": "0 means no asset. The first illustration is revision 1 (Docs/assets/ASSET_CONTRACT.md).",
            "variantKey": "The asset contract's key. Its asset ID also needs a view, which Codex chooses.",
            "availableVariants": "Other forms the catalogue records. They are not requested.",
            "referencePhotoId": "The species' retired photo in archive/legacy-species-images/. To look at, not to give to a generator (D-CC-09). Null when there was none.",
            "generationReadiness": READINESS_MEANING,
        },
        "requestCount": len(species), "requests": [queue_request(m, photos) for m in species],
    }
    rows = [{"speciesId": m["speciesId"], "scientificName": m["scientificName"], "commonName": m["commonName"], "issueCategory": w["category"],
             "affectedField": w["field"], "basis": w["basis"], "description": w["description"], "recommendedAction": ACTIONS[w["category"]]}
            for m in species for w in m["dataQualityWarnings"]]
    return master, queue, rows


# MARK: Files

CSV_COLUMNS = ["speciesId", "scientificName", "commonName", "alternativeNames", "category", "family", "genus", "description", "identificationFeatures",
               "distinguishingFeatures", "colours", "primaryColours", "secondaryColours", "patterns", "bodyShape", "tailShape", "mouthAndHeadShape",
               "finCharacteristics", "typicalSizeCentimeters", "maximumSizeCentimeters", "minimumDepthMeters", "maximumDepthMeters", "habitat",
               "typicalHabitat", "regions", "geographicDistribution", "distributionAreas", "behaviour", "similarSpecies", "lifeStageInformation",
               "sexInformation", "cautions", "dataQualityWarnings", "imageStatus", "generationReadiness"]


def csv_row(m):
    joined = lambda values: " | ".join(values or [])
    typical = [m["size"]["typicalMinimumCentimeters"], m["size"]["typicalMaximumCentimeters"]]
    row = {c: m.get(c) for c in CSV_COLUMNS}
    row.update({
        "typicalSizeCentimeters": "–".join(str(t) for t in typical if t is not None), "maximumSizeCentimeters": m["size"]["maximumCentimeters"],
        "minimumDepthMeters": m["depth"]["minimumMeters"], "maximumDepthMeters": m["depth"]["maximumMeters"],
        "habitat": m["habitat"]["types"], "typicalHabitat": m["habitat"]["typical"], "geographicDistribution": m["distribution"]["range"],
        "distributionAreas": m["distribution"]["areas"],
        "similarSpecies": [f"{s['scientificName']} ({s['speciesId']}): {s['distinguishingText']}" for s in m["similarSpecies"]],
        "lifeStageInformation": [v["description"] for v in m["lifeStages"]],
        "sexInformation": [v["description"] for v in (m["sexualDimorphism"] or {}).get("forms", [])],
        "dataQualityWarnings": [f"{w['category']}: {w['description']}" for w in m["dataQualityWarnings"]],
    })
    return {k: joined(v) if isinstance(v, list) else ("" if v is None else v) for k, v in row.items()}


def csv_text(columns, rows):
    out = io.StringIO()
    writer = csv.DictWriter(out, columns, lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    return out.getvalue()


def table(rows, header):
    return "\n".join(["| " + " | ".join(header) + " |", "|---" + "|---:" * (len(header) - 1) + "|"]
                     + ["| " + " | ".join(f"{c:,}" if isinstance(c, int) else str(c) for c in row) + " |" for row in rows])


def report_text(master, rows, legacy):
    species, total = master["species"], master["uniqueSpecies"]
    have = lambda test: sum(bool(test(m)) for m in species)
    ready = Counter(m["generationReadiness"] for m in species)
    affected = defaultdict(set)
    for row in rows: affected[row["issueCategory"]].add(row["speciesId"])
    stamp = master["provenance"]
    lengths = sorted(len(m["description"] or "") for m in species)
    fields = [("Description", lambda m: m["description"]), ("Distinguishing features", lambda m: m["distinguishingFeatures"]), ("Colours", lambda m: m["colours"]),
              ("Patterns", lambda m: m["patterns"]), ("Body shape", lambda m: m["bodyShape"]), ("Tail shape", lambda m: m["tailShape"]),
              ("Mouth and head", lambda m: m["mouthAndHeadShape"]), ("Fins and spines", lambda m: m["finCharacteristics"]),
              ("Maximum size", lambda m: m["size"]["maximumCentimeters"] is not None), ("Depth", lambda m: m["depth"]["maximumMeters"] is not None),
              ("Habitat types", lambda m: m["habitat"]["types"]), ("Alternative names", lambda m: m["alternativeNames"]),
              ("Similar species", lambda m: m["similarSpecies"]), ("Life stages", lambda m: m["lifeStages"]), ("Differences between sexes", lambda m: m["sexualDimorphism"])]
    return f"""# Species export report

Written by `python3 Tools/SpeciesExport/export_species.py`. Don't edit it by hand.

Exported {stamp['exportDate']} from commit `{stamp['sourceRevision']}`; catalogue files {stamp['sourceWorkingTree']}.

## Catalogue

**{total:,} species**, each with one ID and one record. {master['catalogueEntries']:,} catalogue entries, because a region lists species that are also in Global.

{table([(c['name'], c['entries'], c['packVersion'], c['source']) for c in master['catalogues']], ['Catalogue', 'Entries', 'Version', 'Source'])}

{master['inGlobalOnly']:,} species are in Global and no region.

{table(list(master['speciesPerCategory'].items()), ['Category', 'Species'])}

{master['scope']}

## Description quality

Every description is present and unchanged: {have(lambda m: m['description']):,} of {total:,}, {lengths[0]}–{lengths[-1]} characters, median {lengths[len(lengths) // 2]}.
Most are short factual summaries (habitat, family, range, size, depth). What the animal looks like is mainly in the trait fields and `distinguishingFeatures`.

{table([(name, have(test), total - have(test)) for name, test in fields], ['Field', 'Recorded', 'Not recorded'])}

The catalogue doesn't say which colour is main, and records no colour phases.

## Image cleanup

- Species with an image: **0** of {total:,}. Before CC-002A: {legacy['count']:,}, with {total - legacy['count']:,} without.
- Archived: {legacy['count']:,} photos, {legacy['bytes']:,} bytes, in `archive/legacy-species-images/`, with credits, licences and checksums.

## Readiness

{table([(f"`{r}`", ready[r], READINESS_MEANING[r]) for r in READINESS], ['Readiness', 'Species', 'Meaning']).replace('|---:|---:|', '|---:|---|')}

Readiness is an automatic first sort, not a review. It verifies no species and approves nothing.

## Issues

{len(rows):,} rows in `species_data_issues.csv`. *Recorded* is a fact about the catalogue, *intake flag* was raised by the import, and *heuristic* is this tool's guess. None is a confirmed error.

{table([(f"`{c}`", len(affected[c]), BASIS.get(c, 'heuristic')) for c in sorted(ACTIONS, key=lambda c: (-len(affected[c]), c))], ['Issue', 'Species', 'Basis'])}
"""


def dumps(document):
    return json.dumps(document, indent=1, ensure_ascii=False) + "\n"


def render(master, queue, rows, legacy, provenance):
    master, queue = dict(master, provenance=provenance), dict(queue, provenance=provenance)
    return {
        "species_master_export.json": dumps(master),
        "species_master_export.csv": csv_text(CSV_COLUMNS, [csv_row(m) for m in master["species"]]),
        "image_generation_queue.json": dumps(queue),
        "species_data_issues.csv": csv_text(["speciesId", "scientificName", "commonName", "issueCategory", "affectedField", "basis", "description", "recommendedAction"], rows),
        "species_export_report.md": report_text(master, rows, legacy),
    }


def git_provenance(date):
    git = lambda *a: subprocess.run(["git", *a], cwd=REPO, capture_output=True, text=True, check=True).stdout.strip()
    sources = [str(p.relative_to(REPO)) for p in (PACKS, RISK, LEGACY)]
    return {"exportDate": date, "sourceRevision": git("rev-parse", "HEAD"), "sourceWorkingTree": "modified" if git("status", "--porcelain", "--", *sources) else "unmodified"}


def differences(files, out):
    return [name for name, text in files.items() if not (Path(out) / name).is_file() or (Path(out) / name).read_bytes() != text.encode()]


# MARK: What changed

def illustration_states(records=RECORDS):
    """{species ID: [asset states]} from Codex's records, read only."""
    states = {}
    for path in sorted(Path(records).glob("*.json")) if Path(records).is_dir() else []:
        document = json.loads(path.read_text())
        states[path.stem] = [rev["history"][-1]["state"] for a in document["assets"] for rev in a["revisions"] if rev["history"]]
    return states


def changes(old, new, states):
    """What an illustrator needs to know when the export is renewed."""
    before, after = ({m["speciesId"]: m for m in d["species"]} for d in (old, new))
    both = sorted(before.keys() & after.keys())
    changed = lambda field: [i for i in both if before[i][field] != after[i][field]]
    touched = set(changed("identitySHA256")) | set(changed("appearanceSHA256"))
    return {
        "newSpecies": sorted(after.keys() - before.keys()), "removedSpecies": sorted(before.keys() - after.keys()),
        "updatedDescriptions": changed("description"), "updatedAppearance": changed("appearanceSHA256"),
        "changedNamesOrTaxonomy": changed("identitySHA256"),
        "withIllustrationRecords": sorted(states), "withApprovedIllustrations": sorted(i for i, s in states.items() if "approved" in s),
        "illustrationsNeedingRenewedReview": sorted(i for i in states if i in touched or i not in after),
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="fail when the exports don't match the catalogue; write nothing")
    parser.add_argument("--compare", type=Path, help="an older species_master_export.json (default: the one being replaced)")
    parser.add_argument("--date", default=datetime.datetime.now(datetime.timezone.utc).date().isoformat(), help="export date, used only when something changed")
    parser.add_argument("--out", type=Path, default=OUT)
    args = parser.parse_args(argv)
    legacy = json.loads(LEGACY.read_text())
    master, queue, rows = build(*load_catalogue(), {**json.loads(RISK.read_text())["records"], **staged.risk()}, legacy)
    current = args.out / "species_master_export.json"
    previous = json.loads(current.read_text()) if current.is_file() else None
    stamp = previous["provenance"] if previous else {"exportDate": "", "sourceRevision": "", "sourceWorkingTree": ""}
    stale = differences(render(master, queue, rows, legacy, stamp), args.out)
    if args.check:
        print("\n".join(f"out of date: {n}" for n in stale) or f"Exports match the catalogue: {master['uniqueSpecies']} species.")
        return 1 if stale else 0
    if stale:
        args.out.mkdir(parents=True, exist_ok=True)
        for name, text in render(master, queue, rows, legacy, git_provenance(args.date)).items():
            (args.out / name).write_text(text, encoding="utf-8", newline="\n")
    print(f"{master['uniqueSpecies']} species, {queue['requestCount']} requests, {len(rows)} issues: " + ("written." if stale else "already current."))
    old = json.loads(args.compare.read_text()) if args.compare else previous
    if old:
        for name, ids in changes(old, master, illustration_states()).items():
            print(f"{name}: {len(ids)}" + (" " + ", ".join(ids[:20]) + (" …" if len(ids) > 20 else "") if ids else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
