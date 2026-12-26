"""Inspect a local draft PNG against proposed limits. Never grants approval."""
import argparse
from pathlib import Path

from PIL import Image

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("path", type=Path)
parser.add_argument("--thumbnail", action="store_true")
args = parser.parse_args()
edge, budget = (320, 80) if args.thumbnail else (1280, 600)
with Image.open(args.path) as image:
    if image.format != "PNG" or image.mode != "RGBA" or image.n_frames != 1:
        parser.error("expected a single RGBA PNG")
    w, h = image.size
    if max(w, h) != edge or args.path.stat().st_size > budget * 1024:
        parser.error("long edge or byte budget out of range")
    bounds = image.getchannel("A").getbbox()
    if not bounds:
        parser.error("empty alpha")
    x, y, right, bottom = bounds
    if min(x/w, y/h, 1-right/w, 1-bottom/h) < 0.059:
        parser.error("less than 6% clearance allowing for rounding")
    if max((right-x)/w, (bottom-y)/h) < 0.795:
        parser.error("subject too small")
    print("Draft geometry and file checks passed. Manual review required.")
