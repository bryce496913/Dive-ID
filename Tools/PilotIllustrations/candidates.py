"""Codex's catalogue batches: what has been made, what the owner has allowed, and what the app gets.

Discovery and authorisation are separate. `discover` finds every candidate under
Reports/IllustrationReview/CX-*/<batch>/ by itself. Only the revisions listed in
authorised.json, each with the checksums of its two files, are taken. A new batch, or a new
revision of a species already shown, waits there until the owner allows it.

An authorisation lets the app show a candidate, in every build (D-CC-86). It is not an approval, and nothing
here writes to Codex's folders.
"""
import collections
import csv
import functools
import hashlib
import json
import re
from pathlib import Path

from checks import MANIFEST, PRESENTATION, ROOT, WITHDRAWN, Blocked, contract, catalogued, derivative, manifest, manifest_entry, need, species_records, table, variant_of

HERE = Path(__file__).resolve().parent
AUTHORISED, REVIEWS = HERE / "authorised.json", "Reports/IllustrationReview"
REGISTER = "Data/SpeciesIllustrations/Progress/primary.csv"
FOLDER, INVENTORY = "Candidates", "candidate-inventory.csv"
COLUMNS = ["number", "collection", "batch", "speciesID", "commonName", "scientificName", "group", "variant", "view", "revision", "decision",
           "displayWidth", "displayHeight", "displayBytes", "displaySHA256", "thumbnailWidth", "thumbnailHeight", "thumbnailBytes", "thumbnailSHA256",
           "scientificQA", "technicalQA", "visualQA", "technicalIssues", "issue", "source", "integration", "problem"]


class Candidate:
    """One revision of one species, as Codex's checkpoint records it."""

    def __init__(self, path, root):
        relative = path.relative_to(root / REVIEWS).parts
        self.path, self.source = path, "/".join(relative)
        self.collection, self.batch, self.species = relative[:3]
        self.folder_revision = int(relative[3][1:]) if len(relative) == 5 else 1
        self.data = json.loads(path.read_text())
        self.about = self.data["inspection"]["source"]
        self.revision = self.about["revision"]
        self.outputs = {output["key"]: output for output in self.data["outputs"]}

    @property
    def key(self): return self.species, self.revision

    @property
    def number(self):
        """`003-07`: the batch, and the species' place in it."""
        order = json.loads((self.path.parents[len(Path(self.source).parts) - 3] / "order.json").read_text())
        prefix = "" if self.collection == "CX-008" else self.collection + "/"
        return f"{prefix}{self.batch}-{order.index(self.species) + 1:02}"

    def digest(self, kind): return self.outputs[kind]["sha256"]


def batches(root=ROOT):
    return sorted(p for p in (root / REVIEWS).glob("CX-*/*") if p.is_dir() and re.fullmatch(r"\d{3}", p.name) and (p / "order.json").is_file())


def discover(root=ROOT):
    """({(species, revision): Candidate}, [problem]): every candidate with a finished pair of files, whoever has or hasn't allowed it."""
    found, problems = {}, []
    for batch in batches(root):
        for path in sorted([*batch.glob("*/checkpoint.json"), *batch.glob("*/r*/checkpoint.json")]):
            try: candidate = Candidate(path, root)
            except (KeyError, ValueError, TypeError) as error:
                problems.append(f"{path.relative_to(root)}: unreadable record: {error!r}"); continue
            if candidate.key in found: problems.append(f"{candidate.source}: also in {found[candidate.key].source}")
            else: found[candidate.key] = candidate
    return found, problems


def authorised():
    """{(species, revision): (pin, decision)} from authorised.json."""
    pins = {}
    for group in json.loads(AUTHORISED.read_text())["authorisations"]:
        for pin in group["candidates"]:
            if any(species == pin["speciesID"] for species, _ in pins): raise SystemExit(f"authorised.json lists {pin['speciesID']} twice")
            pins[pin["speciesID"], pin["revision"]] = pin, group["decision"]
    return pins


@functools.lru_cache(maxsize=None)
def recorded(decision):
    """Whether the decision log has the entry, as a heading or a row that isn't still a question."""
    text = (ROOT / "coordination/DECISIONS.md").read_text()
    return bool(re.search(rf"^\| {re.escape(decision)} \|", text[:text.index("## Waiting for the owner")], re.M) or re.search(rf"^## {re.escape(decision)}\b", text, re.M))


@functools.lru_cache(maxsize=4)
def register(root=ROOT):
    path = root / REGISTER
    with path.open(newline="") as handle: return {row["speciesId"]: row for row in csv.DictReader(handle)}


def check(candidate, records, root=ROOT, accepted=""):
    """(manifest entry, {relative path: bytes}), or `Blocked` with the first thing that is wrong."""
    about, data = candidate.about, candidate.data
    need(data["id"] == about["speciesId"] == candidate.species and data["batch"] == candidate.batch, "the record names another species or batch than its folder")
    need(candidate.revision == candidate.folder_revision, f"the record says r{candidate.revision} in the folder for r{candidate.folder_revision}")
    need(not data["errors"], f"Codex's checks failed: {'; '.join(map(str, data['errors']))}")
    need(data["productionEligible"] is False, "a candidate can't be production eligible")
    human = register(root).get(candidate.species, {}).get("human", "")
    for decision in (data["humanReview"], human): need(decision.strip().upper() not in WITHDRAWN, f"the owner's decision is {decision}")
    species = catalogued(about, records)
    master = root / about["master"]
    need(master.is_file() and hashlib.sha256(master.read_bytes()).hexdigest() == about["nativeSHA256"], "the master it was made from is missing or different")
    need(about["assetID"] == contract.asset_id(candidate.species, variant_of(about["variant"]), about["view"]), "the asset ID doesn't follow from the species, variant and view")
    need(set(candidate.outputs) == {"display", "thumbnail"}, "it needs one display and one thumbnail file")
    paths = contract.file_paths(candidate.species, variant_of(about["variant"]), about["view"], candidate.revision)
    images, files = {}, {}
    for kind, output in candidate.outputs.items():
        need(output["path"].endswith("/" + paths[kind]), f"the {kind} file isn't named for this species, variant, view and revision")
        images[kind], files[paths[kind]] = derivative(root / output["path"], kind, paths[kind], [output["sha256"]])
        need([images[kind]["width"], images[kind]["height"], images[kind]["bytes"]] == [*output["size"], output["bytes"]], f"the {kind} file's size isn't the one recorded")
    entry = manifest_entry(species, about, candidate.revision, candidate.outputs["display"]["presentationGroup"], images, accepted)
    holds = [f"{kind} {issue}" for kind in ("display", "thumbnail") for issue in candidate.outputs[kind]["issues"]] + data["inspection"]["holds"]
    entry["pilot"] = {"number": candidate.number, "collection": candidate.collection, "batch": candidate.batch, "group": about["group"], "source": candidate.source,
                      "scientificQA": "PENDING", "technicalQA": "HELD" if holds else "PENDING", "visualQA": "AI_INSPECTED",
                      "issue": data["scientificReview"], "technicalIssues": ", ".join(holds)}
    return entry, files


def fault(candidate, records, root=ROOT):
    """The first check it fails, or nothing."""
    try: check(candidate, records, root)
    except Blocked as error: return str(error)
    return ""


def build(pins, pilots, root=ROOT):
    """({path in the prepared folder: bytes}, inventory CSV, [problem]) for the authorised candidates.

    A species that already has a pilot keeps it: the owner chose that revision by name."""
    found, records = discover(root)[0], species_records()
    entries, files, rows, problems = [], {}, [], []
    for key, (pin, decision) in sorted(pins.items(), key=lambda item: (item[1][0]["batch"], item[0])):
        species, revision = key
        line, problem = {"batch": pin["batch"], "speciesID": species, "revision": revision, "decision": decision}, ""
        try:
            need(recorded(decision), f"{decision} isn't recorded in DECISIONS.md")
            candidate = found.get(key)
            need(candidate is not None, "the authorised revision isn't there any more")
            need([candidate.digest(kind) for kind in ("display", "thumbnail")] == [pin["display"], pin["thumbnail"]], "the files aren't the ones that were authorised")
            accepted = pin.get("accepts", "")
            entry, new = check(candidate, records, root, accepted)
            if accepted: need(fault(candidate, records, root), "it passes every check now: take what it accepts out of authorised.json")
            need(species not in pilots, "the owner's pilot of this species stays")
            entries.append(entry)
            files |= {f"{FOLDER}/{name}": data for name, data in new.items()}
            line |= {k: entry["pilot"][k] for k in ("number", "collection", "group", "source", "scientificQA", "technicalQA", "visualQA", "technicalIssues", "issue")}
            line |= {"commonName": candidate.about["commonName"], "scientificName": entry["scientificName"], "variant": candidate.about["variant"], "view": entry["view"]}
            for kind in ("display", "thumbnail"):
                line |= {f"{kind}{name}": entry[kind][name.lower() if name != "SHA256" else "sha256"] for name in ("Width", "Height", "Bytes", "SHA256")}
        except (Blocked, OSError, KeyError, ValueError) as error:
            problem = str(error) if isinstance(error, Blocked) else f"unreadable record: {error!r}"
            problems.append(f"{species} r{revision} (batch {pin['batch']}): {problem}")
        rows.append(line | {"integration": "BLOCKED" if problem else "IN_APP", "problem": problem or pin.get("accepts", "")})
    body = manifest(entries, entries[0]["styleVersion"] if entries else "none-1.0", pack="candidates")
    assets = ",\n".join(json.dumps(asset, ensure_ascii=False, separators=(",", ":")) for asset in body.pop("assets"))
    # One asset a line: small to read on the phone, and a change shows as one line.
    files[f"{FOLDER}/{MANIFEST}"] = (json.dumps(body, ensure_ascii=False, separators=(",", ":"))[:-1] + ',"assets":[\n' + assets + "\n]}\n").encode()
    return files, table(rows, COLUMNS), problems


# MARK: What is new, and allowing it

def waiting(root=ROOT):
    """[(Candidate, why)]: the latest revision of each species that the owner hasn't allowed. Older ones are superseded."""
    found, pins = discover(root)[0], authorised()
    latest = {}
    for species, revision in found: latest[species] = max(revision, latest.get(species, 0))
    return [(found[species, revision], "new revision" if any(s == species for s, _ in pins) else "new species")
            for species, revision in sorted(latest.items(), key=lambda item: (found[item].batch, item[0])) if (species, revision) not in pins]


def news(root=ROOT):
    """Lines for the owner: what Codex has made that the app doesn't show."""
    lines = list(discover(root)[1])
    groups = collections.Counter((candidate.collection, candidate.batch, why) for candidate, why in waiting(root))
    for (collection, batch, why), count in sorted(groups.items()): lines.append(f"waiting for the owner: {count} {why}{'' if count == 1 or why == 'new species' else 's'} in {collection} batch {batch}")
    for (species, revision), (pin, _) in sorted(authorised().items()):
        if "accepts" in pin: lines.append(f"shown although {pin['accepts']}: {species} r{revision} in batch {pin['batch']}")
    if groups: lines.append("To show them in the app, record the owner's decision, then run this with --authorise BATCHES --decision D-…")
    return lines


def authorise(wanted, decision, revisions=False, root=ROOT, path=AUTHORISED):
    """Lists the candidates now in the named batches as allowed. Returns what it did."""
    first, _, last = wanted.partition("-")
    if not re.fullmatch(r"\d{3}(-\d{3})?", wanted): raise SystemExit("name batches as 074 or 074-080")
    if not decision or not recorded(decision):
        raise SystemExit("--decision must name the owner's decision, recorded in coordination/DECISIONS.md")
    chosen = [(c, why) for c, why in waiting(root) if first <= c.batch <= (last or first) and (why == "new species" or revisions)]
    document = json.loads(path.read_text())
    replaced = {c.species for c, why in chosen if why == "new revision"}
    for group in document["authorisations"]: group["candidates"] = [pin for pin in group["candidates"] if pin["speciesID"] not in replaced]
    group = next((g for g in document["authorisations"] if g["decision"] == decision), None)
    if group is None: document["authorisations"].append(group := {"decision": decision, "candidates": []})
    group["candidates"] += [{"batch": c.batch, "speciesID": c.species, "revision": c.revision, "display": c.digest("display"), "thumbnail": c.digest("thumbnail")} for c, _ in chosen]
    group["candidates"].sort(key=lambda pin: (pin["batch"], pin["speciesID"]))
    path.write_text(dump(document))
    return [f"authorised by {decision}: {len(chosen)} candidates, {len(replaced)} of them a new revision"]


def dump(document):
    groups = []
    for group in document["authorisations"]:
        lines = ",\n".join("   " + json.dumps(pin) for pin in group["candidates"])
        groups.append(f'  {{"decision": {json.dumps(group["decision"])}, "candidates": [\n{lines}\n  ]}}')
    return f'{{\n "note": {json.dumps(document["note"])},\n "authorisations": [\n' + ",\n".join(groups) + "\n ]\n}\n"


def undecodable(files):
    """Every picture decoded in full, for a slower check than the header's. Needs Pillow."""
    import io
    from PIL import Image
    problems = []
    for name, data in sorted(files.items()):
        if not name.endswith(".webp"): continue
        try:
            with Image.open(io.BytesIO(data)) as image:
                image.load()
                if image.format != "WEBP" or image.mode != "RGBA" or image.getchannel("A").getextrema()[0] != 0 or image.getchannel("A").getextrema()[1] == 0:
                    problems.append(f"{name}: no transparent background, or nothing on it")
        except Exception as error: problems.append(f"{name}: can't be decoded: {error}")
    return problems


def hazy(files):
    """Pictures with a faint veil left around the animal, seen in the thumbnail. Someone should look; nothing is refused for it."""
    import io
    from PIL import Image, ImageFilter
    found = []
    for name, data in sorted(files.items()):
        if not name.endswith("-thumb.webp"): continue
        with Image.open(io.BytesIO(data)) as image: alpha = image.convert("RGBA").getchannel("A")
        away = alpha.point(lambda value: 255 if value > 60 else 0).filter(ImageFilter.MaxFilter(9)).point(lambda value: 255 - value)
        share = sum(alpha.histogram(mask=away)[3:]) / (alpha.width * alpha.height)
        if share > 0.01: found.append((name, share))
    return found
