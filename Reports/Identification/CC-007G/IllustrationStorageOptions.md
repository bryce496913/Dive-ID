# Fitting every illustration on a phone

Written in CC-007G (2026-12-29). **Recommendations only: nothing here is built.** The figures come from [what was measured](IllustrationStorage.md).

**There is no hurry.** Debug holds 64 MB, Release holds none. At today's sizes about 1,800 species fit in the 250 MB the project set for
packs (D-CC-11). The full catalogue, about 642 MB (414 to 828), doesn't. Decide before some 1,500 pictures are approved for release.

## Recommended

1. **Up to 250 MB: all in the app.** Nothing to download, nothing to fail, and it works at sea.
2. **Beyond that: every thumbnail in the app, page pictures in regional packs.** All 4,798 thumbnails take about 58 MB with today's mean, so every
   list and every match always has its picture. Only the large one on a species page needs a pack. Without the pack the page
   shows the text as it does now, and one line that offers the pack.
3. **The diver downloads a pack on purpose, before the trip.** Never by itself in the background, never needed for identification.

| Pack | Species | Page pictures, estimated | With thumbnails |
|---|---:|---:|---:|
| Indo-Pacific | 3,592 | 431 MB | 481 MB |
| Tropical Atlantic | 1,036 | 124 MB | 139 MB |
| Pacific coast | 563 | 68 MB | 75 MB |
| Mediterranean | 327 | 39 MB | 44 MB |

552 species live in two or more regions, so the packs overlap: a species' files should be stored once whichever packs ask for them. 32 species have no region. The Indo-Pacific pack is still
large, and would want splitting (reef fish first, or by sea).

## The options compared

| Option | For | Against |
|---|---|---|
| All in the app | Simplest. Offline from the first minute | 0.4 to 0.8 GB, which many won't install, and every update weighs more |
| **Regional packs** | Matches how divers travel. The store already takes several folders in order of preference | Someone must host them, and a pack must match the catalogue version |
| Apple's on-demand resources | No server of your own | iOS may delete them when space is short, perhaps at sea. Apple now points to newer ways of hosting assets: check what is current before choosing |
| Fetched one by one when viewed | Smallest | Useless on a boat. **Not recommended** |
| Quality 80 | Smaller files at the same size | Only after someone compares pictures side by side. Quality 90 stays the standard |
| A 512 px middle size | Less decoding for the large first match | A third file per species, so more storage. Experimental, and not needed on the evidence so far |

## Versions

- A pack says which catalogue version it was made for, and the app refuses another. The manifest already does this.
- File names hold the species ID and the revision, so a new revision is a new file: an update can fetch only what changed.
- Every file has a checksum in the manifest. A downloaded one must be checked before use, as Debug candidates are now.
- Download to a separate folder, check it whole, then switch. An interrupted download must leave the old pack working.
- A pack holds approved pictures only, the same rule as the app.

## What it would take

| Exists already | Would be new |
|---|---|
| Several folders in order of preference, a manifest per folder, version check, checksums, an ordinary stand-in when a picture is missing | Hosting, a download screen, a network permission the app doesn't use today, pack building per region, removal of a pack. **An owner decision**: today nothing in the app needs a network |
