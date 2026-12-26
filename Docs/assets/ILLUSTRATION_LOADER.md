# How the app loads illustrations

Written in CC-003 (2026-12-26). The [asset contract](ASSET_CONTRACT.md) says what an
illustration is; this says what the app does with one. The app ships none yet.

| Part | File | Job |
|---|---|---|
| `SpeciesIllustrationLibrary` | `Core/Models/SpeciesIllustration.swift` | Reads the manifest, rejects bad entries, picks an illustration. No files, no pixels |
| `SpeciesIllustrationStore` | `Core/Services/SpeciesIllustrationStore.swift` | Finds, checks, decodes and caches files. An actor, so none of it is on the main thread |
| `SpeciesIllustrationView` | `Core/Components/SpeciesIllustrationView.swift` | Draws one, or the neutral stand-in |

They look for `IdentificationPacks/Global/Illustrations/IllustrationManifest.json`. The store
takes a folder and doesn't care where it came from, so an optional pack could be added
later. Nothing uses the network. Catalogue loading, search, identification and photo
recognition don't know illustrations exist, and can't be affected by one failing.

## Which picture

1. The variant asked for, by key or by the record's `appearanceVariants` ID.
2. The primary, if the screen allows it, **labelled with what it shows**.
3. Nothing.

With no variant asked for, only the primary. Never another species, and never one
variant passed off as another. A species with no valid primary counts as having none.

| Asked for | First file | If missing or damaged |
|---|---|---|
| Up to 256 px: most rows | Thumbnail | Display image, scaled to 256 px |
| Up to 512 px: top result, large text | Display image, scaled to 512 px | Thumbnail |
| Species page | Display image | No picture. A thumbnail enlarged four times is worse than none |

An entry is used only if its asset ID and both file names match its own species, variant,
view and revision. So a wrongly wired entry is dropped rather than showing the wrong animal.
Each file's header is checked before decoding, because a decoder may draw half of a cut-off
file. SHA-256 isn't checked in the app: the build check does that, and iOS verifies the
app's signature.

## What the diver sees

| State | Lists | Species page |
|---|---|---|
| Loading | Plain plate, no spinner | Same |
| Loaded | Whole animal, 3 pt padding | Whole animal, 16 pt padding, caption |
| No illustration, damaged, missing, unsupported | Neutral wave symbol, the same for all species | Page starts with the name |
| No species has one (today) | No image column | Page starts with the name |

No error text, ever. A species with none starts no load, because the app reads the list of
illustrated species once at launch.

**Plate.** Every illustration sits on a plum gradient, `#75628C` to `#65537D`. The app is
almost black, where a black fish would vanish. Black has about 3.1:1 contrast or better on it
and white about 5.4:1 or better. Mid-tone animals are the risk: orange has
about 2:1 and mid-grey, such as many sharks, about 1.4:1, so they rely on their own outline
and shading. **Judge it again on the first approved
pictures.** It is one colour in `AppTheme.swift` and part of no file.

**Accessibility.** On the page, VoiceOver reads the approved alternative text. In lists it
skips the picture and adds "illustrated" to field guide rows. A missing picture is not
announced. Frames grow with text size. Increase Contrast strengthens the border.

## Memory

- At most 32 MB of decoded images, least recently used dropped first, all dropped on a
  memory warning. That is about 160 thumbnails at 4:3, or 10 full images.
- Three sizes only (256, 512, 1,024 px), so screens share images and changing text size
  doesn't decode everything again. Rows never use the largest.
- Requests for the same picture share one load. A load nobody waits for is cancelled.
- A damaged file is tried once per launch. A read that failed in passing is tried again.
- The cache key includes asset ID, revision and size, so a new revision can't show the old picture.

**Assumed, for CC-006 to measure on an iPhone:** decoding a thumbnail takes a few
milliseconds; 32 MB is enough to scroll back without reloading; reading the manifest is
unnoticeable at 1,000 entries. None has been measured.

## Diagnostics

In the system log of Debug and Internal builds: subsystem `com.brycecameron.DiveID`,
category `illustrations`. Each problem once, at most 200. They hold asset and species IDs
and never anything about a diver's photo.

| Code | Meaning |
|---|---|
| `manifestMissing` | No manifest: normal today, debug level |
| `manifestInvalid`, `manifestVersionUnsupported`, `packIncompatible` | The whole set is ignored |
| `entryMalformed`, `invalidMapping`, `invalidVariant`, `entryNotEligible` | That entry is ignored |
| `unknownSpecies` | An illustration of a species the catalogue lacks. Checked when the field guide opens |
| `thumbnailUnavailable` | With the reason. The display image is used |
| `resourceMissing`, `resourceUnreadable`, `resourceCorrupt`, `unsupportedFormat`, `decodeFailed` | A file problem |

No illustration, and a variant not drawn, are normal and report nothing.

## Test shapes

`DiveIDTests/Fixtures/Illustrations` holds eight plain ellipses under real species IDs, drawn
by `Tools/AssetContract/make_loader_fixtures.py`. They are marked `example` and not
production eligible, and the app refuses such a manifest. They are not artwork and nobody
approved them.

To see them, run a **Debug** build in the simulator with the environment variable
`DIVEID_TEST_ILLUSTRATIONS` set to that folder's full path. Release and Internal ignore it.
`IllustrationUITests` does this and keeps screenshots.
