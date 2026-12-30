#!/usr/bin/env python3
"""Name the current species file in the photo index without rebuilding its vectors.

    python3 Tools/PhotoIndex/restamp.py

The index header and its sidecar name the species file they were built against, and the app
refuses an index that names another. Building needs a Mac. When the species file changed but
the reference photos and their species did not, the vectors are still right and only that name
is out of date. This rewrites the name in PhotoIndex.bin and Data/PhotoIndex/Global.json, and
nothing else. It refuses when any reference photo changed, moved to another species, was added
or removed, or belongs to a species no longer in the catalogue: then rebuild on a Mac with
`swift run -c release photo-index`.
"""
import hashlib
import json
import struct
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
PACK = REPO / "DiveID/Resources/IdentificationPacks/Global"
SIDECAR = REPO / "Data/PhotoIndex/Global.json"
REFERENCES = REPO / "archive/legacy-species-images/legacy_image_manifest.json"
QUARANTINE = REPO / "Data/PhotoIndex/Quarantine.json"


def fnv1a64_hex(data):
    value = 0xCBF29CE484222325
    for byte in data:
        value = ((value ^ byte) * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
    return f"{value:016x}"


def quarantined(path=QUARANTINE):
    """File names of the photos held back from the next index."""
    return {p["fileName"] for p in json.loads(Path(path).read_text())["photos"]}


def reference_problems(sidecar, references, species_ids, root=REPO, held=frozenset()):
    """Every way the indexed photos differ from the archived reference photos. A photo in `held`
    may be in the index, until it is built again, or out of it."""
    listed = {(e["speciesID"].upper(), Path(e["archivedPath"]).name): e for e in references["images"]}
    indexed = {(e["speciesID"].upper(), e["fileName"]): e for e in sidecar["entries"]}
    found = [f"{name} (species {species}) is a reference photo but not in the index" for species, name in sorted(listed.keys() - indexed.keys()) if name not in held]
    found += [f"{name} (species {species}) is indexed but not a reference photo" for species, name in sorted(indexed.keys() - listed.keys())]
    known = {i.upper() for i in species_ids}
    for key in sorted(listed.keys() & indexed.keys()):
        path = Path(root) / listed[key]["archivedPath"]
        if key[0] not in known: found.append(f"species {key[0]} of {key[1]} is not in the catalogue")
        if not path.is_file(): found.append(f"{key[1]} is missing")
        elif hashlib.sha256(path.read_bytes()).hexdigest() != indexed[key]["sha256"]: found.append(f"photo {key[1]} changed since the index was built")
        if listed[key]["licence"] != indexed[key]["licence"]: found.append(f"{key[1]} licence changed")
    return found


def restamped(index_data, version):
    """The index with another catalogue version: every byte after it is the same."""
    if index_data[:4] != b"DIPX": raise ValueError("not a photo index")
    (length,) = struct.unpack_from("<H", index_data, 20)
    name = version.encode()
    return index_data[:20] + struct.pack("<H", len(name)) + name + index_data[22 + length:]


def main():
    species = (PACK / "Creatures.json").read_bytes()
    sidecar = json.loads(SIDECAR.read_text())
    found = reference_problems(sidecar, json.loads(REFERENCES.read_text()), [r["id"] for r in json.loads(species)], held=quarantined())
    if found:
        print("Rebuild the index on a Mac; it can't be restamped:\n" + "\n".join(found[:20]), file=sys.stderr)
        return 1
    index_data = (PACK / "PhotoIndex.bin").read_bytes()
    if hashlib.sha256(index_data).hexdigest() != sidecar["indexSHA256"]:
        print("PhotoIndex.bin doesn't match its sidecar; rebuild it on a Mac.", file=sys.stderr)
        return 1
    version = "global-" + fnv1a64_hex(species)
    data = restamped(index_data, version)
    text = SIDECAR.read_text()
    for field, new in (("catalogueContentVersion", version), ("speciesFileSHA256", hashlib.sha256(species).hexdigest()),
                       ("indexSHA256", hashlib.sha256(data).hexdigest())):
        text = text.replace(json.dumps(sidecar[field]), json.dumps(new))
    (PACK / "PhotoIndex.bin").write_bytes(data)
    SIDECAR.write_text(text)
    still = sum(e["fileName"] in quarantined() for e in sidecar["entries"])
    if still: print(f"{still} photos in Data/PhotoIndex/Quarantine.json are still in the index; building it again on a Mac takes them out.")
    print(f"PhotoIndex.bin names {version}; {sidecar['count']} vectors unchanged.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
