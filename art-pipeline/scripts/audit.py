"""Read-only Global photo inventory. Run with Python 3 and Pillow."""
import hashlib
import json
from collections import Counter
from pathlib import Path

from PIL import Image

root = Path(__file__).resolve().parents[2]
pack = root / "DiveID/Resources/IdentificationPacks/Global"
photos = root / "Data/SpeciesPhotos"
records = json.loads((pack / "Creatures.json").read_text())
manifest = json.loads((photos / "PhotoManifest.json").read_text())["photos"]
thumbs = json.loads((photos / "Thumbnails/Thumbnails.json").read_text())
index = json.loads((root / "Data/PhotoIndex/Global.json").read_text())["entries"]
lookup = {(p["speciesID"], p["photoID"]): p for p in manifest}
images = [r for r in records if r["bundledImage"]]
print("records, IDs, names, bundled, missing, alternate asset names", len(records),
      len({r["id"] for r in records}), len({r["scientificName"] for r in records}),
      len(images), len(records)-len(images), sum(bool(r["imageAssetName"]) for r in records))
print("manifest rows, species, distinct photos, thumbnails", len(manifest),
      len({p["speciesID"] for p in manifest}), len({p["photoID"] for p in manifest}), len(thumbs))
print(Counter(p["review"]["status"] for p in manifest))
print(Counter((r["bundledImage"]["sourceName"], r["bundledImage"]["licenseName"]) for r in images))
files = list((pack / "Images").glob("*"))
names = {f.name for f in files}
refs = [r["bundledImage"]["fileName"] for r in images]
print("missing, orphan, reused", len(set(refs)-names), len(names-set(refs)), len(refs)-len(set(refs)))
hashes = {}
sizes = Counter()
for f in files:
    hashes[f.name] = hashlib.sha256(f.read_bytes()).hexdigest()
    with Image.open(f) as im:
        im.load()
        sizes[im.size] += 1
        if im.format != "JPEG":
            print("unexpected format", f)
print("files, bytes, duplicate excess", len(files), sum(f.stat().st_size for f in files),
      len(files)-len(set(hashes.values())))
print("dimensions", len(sizes), sizes.most_common(5), "ranges", [min(d) for d in zip(*sizes)],
      [max(d) for d in zip(*sizes)], Counter(max(s) for s in sizes.elements()).most_common(5))
errors = Counter()
for r in images:
    b = r["bundledImage"]
    p = lookup.get((r["id"], b["photoID"]), {})
    for key in ("creatorName", "licenseName", "licenseURL", "observationID", "photoURL", "sourceName"):
        if not b.get(key) or b[key] != p.get(key):
            errors[key] += 1
    if p.get("scientificName") != r["scientificName"]:
        errors["name"] += 1
    if b["fileName"] != r["id"]+"-inat-"+b["photoID"].split(":")[-1]+".jpg":
        errors["filename"] += 1
print("mapping discrepancies", errors)
expected = {(r["id"], r["bundledImage"]["fileName"], hashes.get(r["bundledImage"]["fileName"])) for r in images}
actual = {(e["speciesID"].lower(), e["fileName"], e["sha256"]) for e in index}
print("index entries, symmetric difference", len(index), len(expected ^ actual))
local = list((photos / "Thumbnails").glob("*.jpg"))
print("review JPEGs, bytes, identical to bundle", len(local), sum(f.stat().st_size for f in local),
      sum(hashlib.sha256(f.read_bytes()).hexdigest() == hashes.get(f.name) for f in local))
print("thumbnail rows absent from review dir, absent from both by name",
      sum(not (photos / "Thumbnails" / t["fileName"]).exists() for t in thumbs.values()),
      sum(t["fileName"] not in names and not (photos / "Thumbnails" / t["fileName"]).exists() for t in thumbs.values()))
