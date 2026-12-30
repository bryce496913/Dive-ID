#!/usr/bin/env python3
"""Check the staged names and places against the World Register of Marine Species (WoRMS).

    python3 -I Tools/Expansion/register.py GRID.parquet [--packages DIR] [--set N]

GRID.parquet is one file of the OBIS species grids, about 1.5 GB: every place where OBIS or GBIF
has a species, under the name, number (AphiaID) and family WoRMS accepts. The link is in SOURCE.
Needs pyarrow (--packages names a folder that holds it). Writes the
set's NameRegister.json, which `expansion.py build` reads: names, numbers
and counts of cells only. The big file itself is never kept.

A cell is a hexagon a few kilometres wide. Its FAO area comes from the plain boxes in `fao_area`,
so a count near a border can fall on the wrong side. `expansion.places_from_register` therefore
asks for a clear share of the cells before it believes one.
"""
import argparse
import json
import struct
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "Data/GlobalMarine"
SOURCE = {"name": "OBIS and GBIF species grids", "release": "2026-10-14", "url": "https://github.com/iobis/speciesgrids",
          "file": "https://obis-products.s3.amazonaws.com/speciesgrids/20261014/h3_7/data.parquet", "accessedDate": "2026-12-30"}
# WoRMS writes the subgenus into these names. It is the same animal.
WITH_SUBGENUS = {"Echinaster sepositus": "Echinaster (Echinaster) sepositus", "Echinaster spinulosus": "Echinaster (Othilia) spinulosus", "Porania pulvillus": "Porania (Porania) pulvillus"}


def centre(shape):
    """The middle of a point or a polygon in WKB form: (longitude, latitude)."""
    order = "<" if shape[0] == 1 else ">"
    if struct.unpack(order + "I", shape[1:5])[0] & 0xFF == 1:
        return struct.unpack(order + "2d", shape[5:21])
    count = struct.unpack(order + "I", shape[9:13])[0]
    corners = [struct.unpack(order + "2d", shape[13 + 16 * i:29 + 16 * i]) for i in range(count)]
    return sum(x for x, _ in corners) / count, sum(y for _, y in corners) / count


def fao_area(x, y):
    """The FAO major fishing area of a place, from plain boxes. None in the far south."""
    if y < -60:
        return None
    if -6 < x < 36.5 and 30 < y < 47 or 36 <= x < 42 and 40 < y < 48:
        return 37
    if 20 <= x < 80 and y >= 48:  # the Barents Sea; the boxes know no Arctic area
        return 27
    pacific_side = x < -90 and y < 17.3 or x < -84 and y < 15 or x < -83 and y < 10.2 or x < -77 and y < 9  # of Mexico and Central America
    caribbean = -98 <= x <= -59 and y > 7 and not pacific_side
    if -70 < x < 20 or caribbean:
        if y >= 36 and x > -42:
            return 27
        if y >= 35:
            return 21
        if x < -40 and y >= 5:
            return 31
        if x > -30 and y >= -6:
            return 34
        return 41 if x < -20 else 47
    if 20 <= x < 80:
        return 51
    if 80 <= x < 129 and (y < -8 or x < 100) or 113 <= x < 150 and y < -31:
        return 57
    if x >= 100 and y >= 20:
        return 61
    if (x >= 100 or x < -175) and y >= -25:
        return 71
    if x >= 150 or x < -105 and y < -25:
        return 81
    if x > -120 and y < 5:
        return 87
    return 67 if y >= 40.5 else 77


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("grid", type=Path)
    parser.add_argument("--packages", type=Path, help="a folder that holds pyarrow")
    parser.add_argument("--set", type=int, default=1, help="which staged set (default 1)")
    options = parser.parse_args(argv)
    folder = ROOT / f"Expansion{options.set}"
    if options.packages:
        sys.path.insert(0, str(options.packages))
    import pyarrow.parquet as parquet
    names = [line[2:].split("|")[0].strip() for line in (folder / "Species.txt").read_text().splitlines() if line.startswith("@ ")]
    wanted = {WITH_SUBGENUS.get(n, n): n for n in names}
    rows = parquet.read_table(options.grid, columns=["species", "AphiaID", "family", "order", "geometry"], filters=[("species", "in", list(wanted))]).to_pylist()
    taxa, areas = defaultdict(set), defaultdict(Counter)
    for row in rows:
        name = wanted[row["species"]]
        taxa[name].add((row["AphiaID"], row["family"], row["order"]))
        areas[name][fao_area(*centre(row["geometry"]))] += 1
    out = {}
    for name in names:
        if len(taxa[name]) != 1:
            print(f"{name}: {len(taxa[name])} entries in the register; left out", file=sys.stderr)
            continue
        (number, family, order), = taxa[name]
        out[name] = {"acceptedName": WITH_SUBGENUS.get(name, name), "aphiaID": number, "family": family, **({"order": order} if options.set > 1 else {}), "cells": sum(areas[name].values()),
                     "faoCells": {str(a): n for a, n in sorted(areas[name].items(), key=lambda p: (-p[1], str(p[0]))) if a}}
    text = json.dumps({"note": "Written by Tools/Expansion/register.py. The names, numbers and families WoRMS accepts, and in how many cells of each FAO area each species is recorded.",
                       "source": SOURCE, "species": out}, indent=1, ensure_ascii=False) + "\n"
    (folder / "NameRegister.json").write_text(text)
    print(f"{len(out)} of {len(names)} staged species found in the register")
    return 0 if len(out) == len(names) else 1


if __name__ == "__main__":
    sys.exit(main())
