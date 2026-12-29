#!/usr/bin/env python3
"""Whether a built app carries the unapproved illustrations: Debug must, Release and Internal must not.

    python3 Tools/PilotIllustrations/check_build.py --expect present|absent path/to/DiveID.app
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

PILOT = Path(__file__).resolve().parents[2] / "Data/SpeciesIllustrations/Integration/PilotIllustrations"


def pilot_files_in(app):
    """Pilot and candidate files anywhere in an app, whatever folder they ended up in: by name, by a manifest's purpose, or by content."""
    assets = [asset for path in PILOT.rglob("IllustrationManifest.json") for asset in json.loads(path.read_text())["assets"]]
    names = {Path(a[kind]["path"]).name for a in assets for kind in ("display", "thumbnail")}
    digests = {a[kind]["sha256"] for a in assets for kind in ("display", "thumbnail")}
    found = []
    for path in sorted(p for p in Path(app).rglob("*") if p.is_file()):
        relative = path.relative_to(app)
        if "PilotIllustrations" in relative.parts or path.name in names: found.append(str(relative))
        elif path.name == "IllustrationManifest.json" and b'"pilot"' in path.read_bytes(): found.append(str(relative))
        elif path.suffix == ".webp" and hashlib.sha256(path.read_bytes()).hexdigest() in digests: found.append(str(relative))
    return found


def check(app, expect):
    """A problem, or None."""
    if not Path(app).is_dir(): return f"no app at {app}"
    found = pilot_files_in(app)
    if expect == "absent": return f"{len(found)} pilot files are in {app}: {', '.join(found[:5])}" if found else None
    wanted = {str(p.relative_to(PILOT)): p.read_bytes() for p in PILOT.rglob("*") if p.is_file() and p.name != ".DS_Store"}
    folder = Path(app) / PILOT.name
    wrong = [name for name, data in wanted.items() if not (folder / name).is_file() or (folder / name).read_bytes() != data]
    return f"{len(wrong)} of {len(wanted)} pilot files are missing or different in {app}: {', '.join(wrong[:5])}" if wrong else None


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--expect", choices=("present", "absent"), required=True)
    parser.add_argument("app", type=Path)
    options = parser.parse_args()
    problem = check(options.app, options.expect)
    print(problem or f"Pilot illustrations {options.expect} in {options.app}, as expected.")
    sys.exit(1 if problem else 0)
