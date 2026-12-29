# Illustrations: 512 in Debug, none approved

2026-12-29. The owner's decision D-CC-69 allowed batches 001 and 002 in **Debug**. It approves no picture, no science and no release.

## The count

| | Species |
|---|---:|
| Pilots | 20 |
| CX-008 batches 003 to 073, already there | 458 |
| **Batches 001 and 002, added now** | **34** |
| **In Debug** | **512 of 4,798 (10.7%)** |
| Without a picture, as expected | 4,286 |
| In Release or Internal | 0 |

20 + 458 + 34 = 512, as the brief expected. No species has two, and nothing was forced.

## Checks on every file

| Check | Result |
|---|---|
| Species ID exists, name matches the record, revision is the one authorised | 512 of 512 |
| Checksums equal Codex's delivery | 1,024 of 1,024 files |
| Decodes, right size, see-through background (Python, WebP library) | 1,024 of 1,024 |
| Review status kept: scientific check pending, technical check held | All 492 candidates |
| Approved pilots and how the app shows them: row size, picture size, plate, margins | Unchanged |
| A faint veil outside the animal | A few pictures, listed by the checker and reported to Codex in CC-007G. Not a reason to leave one out |

68 MB in Debug, 4.6 MB of it new. No file was edited, resized or compressed.

**On Apple's decoder: not yet.** Two things now do it: the test `testEveryIntegratedPictureDecodesOnApplePlatforms` in the Mac script, and **Check Every Picture** in the health report on your iPhone. Each opens all 1,024 files and checks size, see-through edge, that there is something to see, and that it belongs to its species. Linux has no such decoder, so the test skips itself here.

## If something goes wrong

A missing, damaged or wrong file gives the plain page without a picture, for that species alone. The catalogue and the search don't read pictures at all. Lists use the small files; the large one loads only on a species' page. At most 32 MB stay in memory, and that is given back when the phone asks. Opening the app reads two lists and no picture.

## Later batches

[PR 211](https://github.com/bryce496913/Dive-ID/pull/211) from Codex is open, with batches 074 to 076: 16 drafts, and 59 species on hold. **Not merged and not authorised, so not in the app.** They need your word first.
