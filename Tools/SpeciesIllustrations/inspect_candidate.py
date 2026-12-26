"""Read-only candidate checks against the CC-001 experiment profile."""
import argparse
import hashlib
import json
import math
from pathlib import Path

from PIL import Image

from prompts import DATA, catalogue, draft_profile, load, require


def inspect(path, meta, kind="display", root=DATA / "Candidates", previous=None):
    spec = draft_profile()
    errors, warnings = [], []
    report = dict(errors=errors, warnings=warnings, profile=spec["version"], approval=None)
    try:
        require(meta, "speciesID variant view assetID scientificName")
        sid, variant, view = (meta[k] for k in ("speciesID", "variant", "view"))
        row = catalogue()[sid]
        if row["scientificName"] != meta["scientificName"] or variant not in (
                ["default"] + [v["id"] for v in row["appearanceVariants"]]):
            errors.append("catalogue mismatch")
        if view not in ("lateral", "dorsal", "ventral", "frontal", "oblique", "detail"):
            errors.append("view")
        if meta["assetID"] != f"illus:{sid}:{variant}:{view}":
            errors.append("assetID")
        v = meta["assetVersion"]
        if type(v) is not int or v < 1:
            raise ValueError("version")
        if v == 1:
            if meta.get("parentSHA256") or previous:
                errors.append("unexpected parent")
        elif (not previous or previous["assetVersion"] != v-1 or
              previous["assetID"] != meta["assetID"] or
              not previous["sha256"] or previous["sha256"] != meta["parentSHA256"]):
            errors.append("revision linkage")
        require(meta["provenance"], "generatedBy generatedDate promptSHA256")
        if not isinstance(meta["provenance"]["inputImages"], list):
            errors.append("missing input history")
        if meta["provenance"]["inputImages"]:
            errors.append("image inputs require separate rights review")
        require(meta, "prompt sha256")
        if hashlib.sha256(meta["prompt"].encode()).hexdigest() != meta["provenance"]["promptSHA256"]:
            errors.append("prompt digest")
        if meta.get("approval") is not None:
            errors.append("candidate cannot assert approval")
        suffix = "-thumb" if kind == "thumbnail" else ""
        if path.name != f"{sid}-illus-{variant}-{view}-v{v}{suffix}.png":
            errors.append("filename")
        if not path.resolve().is_relative_to(root.resolve()) or path.is_symlink():
            raise ValueError("outside candidate directory")
        n = path.stat().st_size
        if n > spec["limit"]:
            raise ValueError("byte limit")
        content = path.read_bytes()
        report.update(bytes=n, sha256=hashlib.sha256(content).hexdigest())
        if report["sha256"] != meta["sha256"]:
            errors.append("file digest")
        for other in root.rglob("*"):
            if (other.is_file() and not other.is_symlink() and other.resolve() != path.resolve()
                    and other.stat().st_size == n and content == other.read_bytes()):
                warnings.append("binary duplicate: " + str(other.relative_to(root)))
        with Image.open(path) as im:
            w, h = im.size
            report.update(size=[w, h], format=im.format)
            if max(w, h) > spec["maxSide"]:
                raise ValueError("maximum side")
            x, y = spec[kind]
            if [w, h] != [x, y]:
                errors.append("dimensions")
            if w*y != h*x:
                errors.append("aspect")
            if im.format != spec["format"] or im.n_frames != 1 or content[24:25] != b'\x08':
                errors.append("expected single 8-bit PNG")
            if im.mode != "RGBA":
                raise ValueError("expected RGBA")
            if "srgb" not in im.info:
                warnings.append("confirm sRGB profile")
            alpha = im.getchannel("A")
            box = alpha.getbbox()
            if not box:
                raise ValueError("empty")
            if alpha.getextrema()[0] != 0:
                errors.append("no clear background")
            left, top, right, bottom = box
            report["bounds"] = box
            clearance = min(left/w, top/h, (w-right)/w, (h-bottom)/h)
            if clearance < spec["margin"] - 1e-9:
                errors.append("safe margin")
            if not clearance:
                warnings.append("possible clipping")
            dx, dy = math.ceil(w*spec["margin"]), math.ceil(h*spec["margin"])
            if any(alpha.crop((a, b, a+dx, b+dy)).getbbox()
                   for a in (0, w-dx) for b in (0, h-dy)):
                warnings.append("occupied corner")
            if max((right-left)/w, (bottom-top)/h) < .8:
                warnings.append("small subject")
    except (KeyError, OSError, ValueError, TypeError, AttributeError, Image.DecompressionBombError) as exc:
        errors.append(str(exc))
    report["result"] = "FAIL" if errors else "REVIEW_REQUIRED" if warnings else "PASS"
    return report


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("image", type=Path)
    cli.add_argument("metadata", type=Path)
    cli.add_argument("--previous", type=Path)
    cli.add_argument("--kind", choices=["display", "thumbnail"], default="display")
    args = cli.parse_args()
    try:
        report = inspect(args.image, load(args.metadata), args.kind,
                         previous=load(args.previous) if args.previous else None)
    except (ValueError, OSError) as exc:
        cli.error(str(exc))
    print(json.dumps(report, indent=2))
    raise SystemExit({"PASS": 0, "FAIL": 1, "REVIEW_REQUIRED": 2}[report["result"]])
