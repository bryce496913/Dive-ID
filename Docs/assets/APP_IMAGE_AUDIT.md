# How the app uses species images

Audited from the code in CC-002 (2026-12-26). Nothing was run on a device. Line numbers
are left out because they drift; names are searchable.

**Superseded in part by CC-003 (2026-12-26).** The next section is current. Everything after
it is the audit as it stood before, kept because it explains why the loader works as it does.

## Now: one service and one view

`SpeciesIllustrationStore` loads and `SpeciesIllustrationView` draws, everywhere.
[ILLUSTRATION_LOADER.md](ILLUSTRATION_LOADER.md) describes both. `SpeciesArtwork`,
`BundleSpeciesImageLoader`, `SpeciesThumbnailCache`, the "Has photo" filters and the photo
credit on species pages are gone. No screen reads `bundledImage`.

| Surface | Before | Now, with an illustration | Now, without |
|---|---|---|---|
| Description results | Cropped; full image per card, not cached | Fitted, 4:3, 72 or 96 pt high, 256 or 512 px, cached | Stand-in; no image column at all while no species has one |
| Photo-identification results (Debug, Internal) | Same card | Same card. The diver's photo, crop, confidence and warnings are unchanged | Same |
| Search all species | Cropped, 64 pt; photo filter | Fitted, 64 pt | Same rule |
| Field guide groups | Photographed member, else gradient | An illustrated member of the group | Same rule |
| Field guide species | Cropped, 56 pt; "photo" or "no picture" read aloud | Fitted, 64 pt; "illustrated" read aloud | Same rule; nothing about pictures read aloud |
| Species page | At least 280 pt, name over the image | Fitted, as high as the animal needs, name below, caption "AI-generated illustration" | Starts with the name |
| Dive sightings, saved identifications | Photo named in the saved copy | Looked up by species ID, so old sightings gain one too | Same rule |
| Dive rows | First sighting with a photo, else a wave symbol | First sighting with an illustration | Wave symbol, unchanged |
| Credits | Photo credits | Adds a note that illustrations are AI-generated | No note |
| Diver's photo and crop, backups, exports, variants | – | Not changed | Not changed |
| Similar species on a species page (CC-004) | Text only | That species' picture beside each comparison | Text only |
| Home (CC-004, Debug only) | – | Link to the [pilot gallery](PILOT_ILLUSTRATIONS.md) | – |

Findings 1 to 8 [below](#assumptions-that-would-break-illustrations) are fixed.

# The audit before CC-003

After CC-002A no species had an image, so every surface showed the placeholder.

## Shared machinery

| Part | What it does |
|---|---|
| `SpeciesArtwork` (`Components.swift`) | The only view that draws a species image: photo, else a gradient with a fish or turtle symbol. Photo fills the frame and is cropped, 14 pt corners, over `appSurface` |
| `BundleSpeciesImageLoader` | Finds the file by `bundledImage.fileName` in the pack folder; a derived region reads Global's. Keeps the last 12 files' bytes |
| `SpeciesThumbnailCache` | Decodes at row size with ImageIO, off the main thread. Holds up to 400 decoded images, with no memory-size limit |
| `BundledSpeciesImage.isPhoto` | True for any `.jpg`, `.jpeg` or `.png` |

Common to every row below: source is `bundledImage`, a JPEG up to 400 px, average 26 KB.
Lookup is by the file name in the species record. Transparency isn't needed or used.
A missing image shows the placeholder. The theme is always dark: black, `appSurface`
`#1F0A33`, `appSurfaceElevated` `#2E1445`.

## Surfaces

All frames are square unless stated, and most grow with text size.

| Surface | Status | Size (pt; px at 3x) | Loading | Background | Illustrations need |
|---|---|---|---|---|---|
| Description results (`SpeciesResultCard`) | Implemented | 72; top match 96 (216; 288) | **Full image decoded per card, not cached** | Card gradient | Fit; thumbnail; cached decoding |
| Photo-identification results | Implemented, Debug and Internal only | Same card | Same | Same | Keep the matched reference photo: it is the evidence |
| Search all species (`SpeciesCatalogueView`) | Implemented | 64, fixed (192) | Row-size, cached | `appSurface` | Fit; thumbnail |
| Field guide groups | Implemented | 64 (192) | Row-size, cached | `appSurface` | Fit. The group's picture is chosen only from species with a photo |
| Field guide species | Implemented | 56 (168) | Row-size, cached | `appSurface` | Fit; thumbnail |
| Species page | Implemented | About 361–408 wide, 280 high or more (up to about 1,224 × 840) | Full image, not cached | Gradient to black over the lower half, with the name on it | Fit, padding, name moved off the animal |
| Similar species | Text only | – | – | Card | New comparison images are roadmap work |
| Appearance variants | Text only | – | – | Card | Labelled variant images are roadmap work |
| Saved identifications and dive sightings (`SightingRow`) | Implemented | 58, or 44 in one list (174; 132) | Row-size, cached | `appSurface` | Fit; thumbnail; look up by species ID |
| Dive rows | Implemented | 58 (174) | First sighting with a photo, else a wave symbol | `appSurfaceElevated` | Choice should also accept an illustration |
| Diver's photo and crop (`PhotoCropEditor`) | Implemented, Debug and Internal only | Fitted to width | In memory | – | Nothing. Never touched by illustrations |
| Favourites or collections | Not implemented; saved identifications are the nearest thing | – | – | – | – |
| Offline packs | Built in; no images of their own. Regions are lists of Global IDs | – | – | – | One file serves every region |
| Downloadable packs | Roadmap only | – | – | – | See [OFFLINE_STORAGE.md](OFFLINE_STORAGE.md) |
| Export and backup | Implemented; JSON keeps the photo's **file name and credit**, no pixels | – | – | – | Nothing: don't add illustrations to saved files |
| Home | Symbols only | – | – | – | – |

**Expected quality:** rows must be recognisable at 44–96 pt; the species page must be sharp
at 3x. Today's 400 px photos are enlarged about three times there, so a 1,024 px
illustration is already a clear improvement.

**Performance:** lists scroll through up to 3,989 rows, so rows need a small file, decoded
off the main thread and cached. No image work happens when the catalogue loads, except
validation reading each photo's header.

## Assumptions that would break illustrations

| # | Assumption | Effect | Fix, in CC-003 unless stated |
|---|---|---|---|
| 1 | Any raster `bundledImage` is a photograph | Wrong credit, wrong filter, and it enters the photo index | Separate manifest; never use `bundledImage` |
| 2 | Catalogue validation throws if one declared image is missing, empty, over 5,000,000 bytes or 4,096 px, or badly credited | **One bad picture stops all 4,798 species from loading** | Load illustrations outside `validate`. Keep `validate` strict for photos |
| 3 | Images fill their frame and are cropped | Cuts off snouts, tails and tentacles | Aspect fit for illustrations only |
| 4 | The species page draws the name over the lower half | Hides fins and markings | Move the name for illustrations |
| 5 | Result cards decode the full image each time | A 1,024 px image takes up to 4.2 MB decoded instead of about 0.5 MB | Use the thumbnail path |
| 6 | The thumbnail cache limits count, not bytes | 400 images at 288 px could hold 133 MB | Add a byte limit |
| 7 | "Has photo", group pictures and dive rows test `hasPhoto` | An illustrated species without a photo is passed over | Keep the filter about photos; let pictures accept either |
| 8 | Alternative text and credits say "photo" | Would misdescribe an illustration | Separate wording |
| 9 | `catalogue_validation.py` reads only JPEG and PNG sizes | Can't check WebP | Done: `Tools/AssetContract` reads WebP |

A species with no `bundledImage` is already valid and searchable, and 872 are. So optional
illustrations need no change to validation. `testCatalogRejectsMissingDeclaredArtworkFile`
pins the strict behaviour for declared images and should stay.

Sightings store a copy of the species, photo reference included. If a photo is later
renamed, an old sighting shows the placeholder. Illustrations avoid this by being looked up
by ID.
