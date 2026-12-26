# Retired species photos

The 3,926 photos the app showed as species images until 2026-12-26 (CC-002A). The owner had
them removed so that a new illustration collection can replace them. They are not in the
app, and no species record names them.

| | |
|---|---|
| `Images/` | The photos, byte for byte. Each is a 400-pixel copy made for the app; `originalURL` is the full-size original |
| `legacy_image_manifest.json` | For each: species, former path, original and page URLs, photographer, licence, approval, packs, checksum, and the record as it was (`formerRecord`) |

```sh
python3 Tools/SpeciesPhotos/legacy_images.py   # verify that every photo is present and unchanged
```

**They are still used** as the reference photos photo identification was built from, and to
keep evaluation photos separate from them. Don't delete or edit them.

**Don't put them back** in species records or under `DiveID/`: publishing and CI refuse it.

**Licences still apply.** Each photo is CC0, CC BY or CC BY-NC, and needs the credit in its
manifest entry wherever it is shown. An illustrator may look at them, but they may not be
given to an image generator (decision D-CC-09).

872 species never had a photo. The wider search behind these, including photos that were
never used, is in `Data/SpeciesPhotos/`.
