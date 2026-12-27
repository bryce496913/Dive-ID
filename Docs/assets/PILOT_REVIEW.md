# Review the pilots on an iPhone

Written in CC-004A (2026-12-27). Debug builds only. You try sizes, pictures and backgrounds in the
app, note what you see and share the result. **A good note is not an approval**, and no setting
here changes the rest of the app.

**The owner has accepted all 20 pictures and the app's own size, picture, background and positioning
(2026-12-27, D-CC-37),** so this review is optional now. The trial settings below stay for later art. To test the whole app, with numbered steps to tick off, use
[the iPhone testing guide](../DEVICE_TESTING.md).

## Steps

1. **Build.** On the Mac, open `DiveID.xcodeproj`, choose the scheme **DiveID** and your iPhone, and
   press Run. The build configuration must be Debug, which is the default. *Expected: the app opens
   with your dive log unchanged.*
2. **Open the gallery.** Home > scroll down > **Pilot Illustrations (Debug)**. *Expected: 20 candidates;
   08 Red Lionfish says r3.* Controls stay at the top; swipe that line sideways to see all of them.
3. **Compare row sizes.** Tap **Row size** and try each. *Expected: the list changes at once and the names
   stay.* The line below the controls gives the picture frame's size. Turn on **Details** to see each
   row's own height as well.
4. **Compare renditions.** Tap **Picture** and try A, B and C, best at 96 or 108 pt. *Expected with Details on:
   "Got 256", "Got 512" or "Got 1024" pixels on the long side.* If one can't load, the row shows a wave
   symbol and says why. It never shows another size instead.
5. **Compare backgrounds.** Tap **Background**. *Expected: only what is behind the animal changes.*
   **App screen** also removes the row's card, so you see the app's real background.
   **Reset** brings back the app's own presentation.
6. **Full screen.** Tap a row, then **Full screen**. Pinch to zoom up to 8 times, drag to move, double-tap to
   zoom or go back. Previous and Next start unzoomed. Always the 1,024 px file. **Done** returns to the preview.
7. **Record what you see.** In the preview, under **Your notes**, choose everything that applies, add text if you like,
   and tap **Save note**. Set the size, picture and background you are judging first: the note keeps them.
   *Expected: the note appears below, and is still there after you close and reopen the app.*
8. **Export.** At the bottom of the gallery, tap **Load every picture**, then **Prepare export**, then **Share review**.
   Save the two files or send them to yourself. The readable one can be pasted into a chat with either agent.

## Look at these first

| # | Animal | Look for |
|---|---|---|
| 02 | Palette surgeonfish | Black fin edges against the background |
| 03 | Moorish idol | The long fin's tip in small rows |
| 05 | Mandarinfish | Sits off-centre: more space on its left |
| 07 | Yellow boxfish | Fills only about two thirds of the height |
| 08 | Red Lionfish | r3: 13 separate spines, brighter red bands |
| 11 | Giant moray | Thin in a row, because it is long |
| 12 | Blacktip reef shark | Black fin tips |
| 14 | Ribbontail stingray | The tail's end |
| 15 | Spotted seahorse | Tall and off-centre |
| 18 | Green tiger prawn | The antennae |
| 19 | Elephant trunkfish | Fills only about two thirds of the height |

No animal has a rule of its own in the code. A problem on one should lead to a better general rule,
or to new art from Codex.

## The choices

| Control | Choices |
|---|---|
| Row size | App default (64 pt, larger with larger text, at most 108), or exactly 64, 72, 96 or 108 pt. This is the height of the picture's 4:3 frame, as in Codex's CX-005B. The row is taller: text and padding |
| Picture | App default (chosen by size), **A** the 256 px thumbnail, **B** the display file decoded at 512 px, **C** the display file at 1,024 px. B is made in memory; there is no 512 px file |
| Background | App plate (`#5A4870` to `#4A3A60`, the default), app screen, black, light grey, white |

The settings last until you leave the gallery. They reach the gallery and its previews only.

## Details

The gallery's **Details** switch, and **Details** at the end of each preview, show the IDs, revision, file sizes, review
status and settings, what was asked for and what was drawn, the time to read and decode, whether it came
from memory, and its size in memory.

- Reading includes the checksum. A picture from memory has no new reading or decoding time.
- **Pictures in memory** is what the app's picture cache holds, not the app's total. For that, use Xcode's memory gauge.
- Nothing is logged for these measurements.

## Notes

- Each note keeps the pilot, species ID, revision, both checksums, the settings, the phone's model, the iOS version and the time.
- A note belongs to those exact files. If the art changes, it is listed as **On earlier revisions, not carried over**.
- "Looks correct" clears the faults, and choosing a fault clears it. Too small and too large replace each other.
- Notes are in `Application Support/PilotReview/notes.json` in the app, apart from your dives and sightings.
  Deleting the app deletes them, so export first.
- **Unfinished notes** wait where you left them when you swipe on, close the preview or leave the app. They aren't in the
  export until you tap **Save note**; the gallery lists the animals that have one. One written on an earlier revision stays in the file,
  unshown.
- If the file is damaged, it is kept beside a new one and the gallery says so. If it can't be read just at that moment, the
  gallery says so, saves nothing over it and tries again at your next save.

## Export

Two files with the same review: `DiveID-pilot-review-<time>.json` and `.md`. Nothing is sent unless you share it.

| In it | Not in it |
|---|---|
| Phone model and iOS version | The phone's name, or yours |
| App version, build and configuration | Photos |
| All 20 pilots with revision, checksums and review status | Dives, sightings, feedback |
| Your notes, and separately any on earlier revisions | Places |
| Loading times, picture memory, failures | Anything about other species |

A note's free text is exported as you typed it. In the `.md` file it is put on one line.

Every field, for whoever reads the JSON: [PILOT_REVIEW_EXPORT.md](PILOT_REVIEW_EXPORT.md).

## In the code

| Part | Where |
|---|---|
| Settings, zoom limits, notes, measurements, export | `Core/Models/PilotReview.swift` |
| Gallery, preview, full screen | `Features/PilotIllustrations/` |
| Drawing | `SpeciesIllustrationView`, the app's own, with the settings passed in by the gallery only |
| Loading | `SpeciesIllustrationStore`, the app's own, with `exact` requests that refuse a stand-in |

All of it except the store and view is compiled only with `DEBUG`.
