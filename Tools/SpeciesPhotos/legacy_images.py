#!/usr/bin/env python3
"""The retired species photos: their frozen manifest, and the photos themselves.

CC-002A (2026-12-26) removed every photo from the species records. The photos moved, with
their Git history, to archive/legacy-species-images/Images/, outside the app. The manifest
beside them keeps each species' former image record, credit, licence, approval and checksum
as they were that day. It is history: don't regenerate or edit it.

They are no longer species images. They are still the reference photos the photo index was
built from (Tools/PhotoIndex), and evaluation photos must still avoid them (holdout.py), so
those tools read them from here.

    python3 Tools/SpeciesPhotos/legacy_images.py   # verify that every photo is present and unchanged
"""
import hashlib
import json
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
ARCHIVE = REPO / "archive/legacy-species-images"
MANIFEST = ARCHIVE / "legacy_image_manifest.json"


def load(path=MANIFEST):
    return json.loads(Path(path).read_text())


def as_records(manifest=None):
    """[{id, bundledImage}], the shape the photo tools read from species records before."""
    return [{"id": e["speciesID"], "bundledImage": e["formerRecord"]} for e in (manifest or load())["images"]]


def problems(manifest=None, root=REPO):
    """Every archived photo that is missing, changed or unlisted."""
    manifest, root = manifest or load(), Path(root)
    found, names = [], set()
    for entry in manifest["images"]:
        path = root / entry["archivedPath"]
        names.add(path)
        if not path.is_file(): found.append(f"missing {path.name}")
        elif hashlib.sha256(path.read_bytes()).hexdigest() != entry["sha256"]: found.append(f"changed {path.name}")
    folders = {path.parent for path in names}
    return found + [f"not in the manifest: {p.name}" for folder in sorted(folders) for p in sorted(folder.glob("*")) if p not in names]


if __name__ == "__main__":
    found = problems()
    print("\n".join(found) or f"All {load()['count']} archived photos are present and unchanged.")
    sys.exit(1 if found else 0)
