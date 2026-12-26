#!/usr/bin/env python3
"""Draws the app's illustration test fixtures: plain shapes, never animals.

    python3 Tools/AssetContract/make_loader_fixtures.py

Writes DiveIDTests/Fixtures/Illustrations: a contract-valid `example` manifest and its WebP
files. They exist to test loading, layout and failure handling. None is artwork, claims an
approval, or may be copied under DiveID/. Needs Pillow; running the tests doesn't.
"""
import hashlib
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import contract  # noqa: E402

OUT = contract.REPO / "DiveIDTests/Fixtures/Illustrations"
ADULT = {"lifeStage": "adult", "sex": None, "phase": None, "breeding": False, "morph": None, "regionalForm": None,
         "description": None, "catalogueVariantID": None, "regions": []}
# species, variant changes, view, group, width, height, colour, primary, revision
SHAPES = [
    ("00000000-0000-0000-0000-000000000003", {}, "lateral", "landscape", 1024, 640, "#1E5BD6", True, 2),
    ("b21f6b66-e27f-53f5-a189-2b64882a888f", {}, "lateral", "upright", 420, 1024, "#E0B020", True, 1),
    ("00000000-0000-0000-0000-000000000010", {}, "dorsal", "dorsal", 1024, 1024, "#0A0A0A", True, 1),
    ("8ef8c40c-4b53-5a1a-8168-31ba296605a8", {}, "lateral", "elongated", 1024, 256, "#F4F4F4", True, 1),
    ("5cc1021f-8f93-5324-91d2-97e94ced46ae", {}, "lateral", "landscape", 1024, 768, "#2A9D8F", True, 1),
    ("5cc1021f-8f93-5324-91d2-97e94ced46ae", {"lifeStage": "juvenile", "catalogueVariantID": "juvenile"}, "lateral", "landscape", 1024, 768, "#E76F51", False, 1),
    ("00000000-0000-0000-0000-000000000005", {"phase": "initial"}, "lateral", "landscape", 1024, 512, "#B5523B", True, 1),
    ("00000000-0000-0000-0000-000000000005", {"sex": "male", "phase": "terminal"}, "lateral", "landscape", 1024, 512, "#2FA84F", False, 1),
]


def draw(width, height, colour, revision):
    """An ellipse with a half-transparent rim, a line to each corner region, and one dot per revision."""
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    pen, margin = ImageDraw.Draw(image), round(max(width, height) * 0.04)
    box = (margin, margin, width - margin - 1, height - margin - 1)
    rgb = tuple(int(colour[i:i + 2], 16) for i in (1, 3, 5))
    pen.ellipse(box, fill=rgb + (128,))
    inset = round(min(width, height) * 0.06)
    pen.ellipse((box[0] + inset, box[1] + inset, box[2] - inset, box[3] - inset), fill=rgb + (255,))
    for i in range(revision):
        x, r = width // 2 + (i * 2 - revision + 1) * 40, 18
        pen.ellipse((x - r, height // 4 - r, x + r, height // 4 + r), fill=(255, 0, 255, 255))
    return image


def write(image, path):
    file = OUT / path
    file.parent.mkdir(parents=True, exist_ok=True)
    image.save(file, "WEBP", quality=90, method=6)
    data = file.read_bytes()
    width, height, alpha = contract.webp_info(data)
    return {"path": path, "width": width, "height": height, "format": "webp", "bytes": len(data), "hasAlpha": alpha,
            "sha256": hashlib.sha256(data).hexdigest()}


def main():
    names = contract.Catalogue().names
    assets = []
    for species, changes, view, group, width, height, colour, primary, revision in SHAPES:
        variant = ADULT | changes
        paths = contract.file_paths(species, variant, view, revision)
        picture = draw(width, height, colour, revision)
        small = picture.resize((round(width / 4), round(height / 4)), Image.LANCZOS)
        assets.append({
            "assetID": contract.asset_id(species, variant, view), "speciesID": species, "scientificName": names[species], "assetType": "illustration",
            "variant": variant, "primary": primary, "view": view, "presentationGroup": group, "styleVersion": "test-shapes-1.0", "revision": revision,
            "alternativeText": f"Illustration of a test shape, {contract.variant_key(variant).replace('_', ' ')}, {view}.",
            "display": write(picture, paths["display"]), "thumbnail": write(small, paths["thumbnail"]), "productionEligible": False})
    manifest = {"schemaVersion": 1, "purpose": "example", "assetPackID": "test-shapes", "assetPackVersion": 1,
                "catalogue": {"packID": "global", "minimumPackVersion": 1, "maximumPackVersion": None}, "styleVersion": "test-shapes-1.0",
                "assets": sorted(assets, key=lambda a: a["assetID"])}
    (OUT / "IllustrationManifest.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"{len(assets)} test shapes in {OUT}")


if __name__ == "__main__":
    main()
