# The pilot review export

For Codex's CX-007, and anything else that reads the owner's review. Written in CC-004B (2026-12-27) for
**schema version 1**. CC-007G added the optional `batch` and `group` and a third file, the CSV; everything else reads as before.

The gallery writes three files with one name: `DiveID-pilot-review-<UTC time>.json`, `.csv` and `.md`. **Read the JSON or the CSV.**
The Markdown is for people, and its wording may change without a new version.

## How to use it

1. Check `kind` is `dive-id-pilot-review` and `schemaVersion` is `1`. Refuse anything else.
2. For each entry in `pilots`, compare `subject` with your own record: `assetID`, `revision` and **both checksums**. If any differs,
   the notes are about other pictures.
3. Read `notes`. An empty list means *not reviewed*, never *fine*.
4. Read `earlierNotes` as history only. They are about pictures the build no longer shows.
5. Judge size and contrast by the `presentation` inside each **note**. The one at the top is only what was chosen when the file was made.

**Nothing in it is an approval,** including `looksCorrect`. An approval needs its own record from a named person
([contract](ASSET_CONTRACT.md)).

## The CSV

One row per note, so a picture without a note has none. That means *not reviewed*, never *fine*.
Columns: `speciesID, commonName, scientificName, batch, number, revision, displaySHA256, thumbnailSHA256, outcome, notes, notedAt, appliesToCurrentPicture`.
`batch` is `pilot` for the first twenty. `outcome` lists what was chosen, separated by semicolons. `appliesToCurrentPicture` is `no` for a note on
files this build no longer has: compare the checksums before using it.

## Fields

Times are UTC, ISO 8601, whole seconds. UUIDs in JSON are upper case; compare without case. A field marked *optional* is left out when
there is no value.

| Field | Type | Meaning |
|---|---|---|
| `schemaVersion` | number | 1 |
| `kind` | text | `dive-id-pilot-review` |
| `meaning` | text | Says it is not an approval |
| `exportedAt` | time | |
| `device` | device | The phone that made the file |
| `app` | object | `version`, `build`, `configuration` (`debug`) |
| `presentation` | presentation | The gallery's settings when the file was made |
| `pilots` | list | One for each pilot in the build, in order: pilots, then candidates by batch. 478 in CC-007G, 512 in CC-007H, 551 since CC-007I.1 |
| `earlierNotes` | list of notes | Notes on another revision, or on files with other checksums |
| `measurements` | list | The last load of each pilot at each size. Empty if nothing was loaded |
| `memory` | object | `cachedPictureBytes`: decoded pictures in the app's cache at that moment. `cacheLimitBytes`: 32,000,000 |
| `failures` | list of text | Pictures that didn't load, and faults in the pilot files. Empty is good |

**`pilots[]`**

| Field | Type | Meaning |
|---|---|---|
| `subject` | subject | Which pictures |
| `commonName`, `scientificName` | text | From the catalogue |
| `displayWidth`, `displayHeight` | number | Pixels |
| `displayBytes`, `thumbnailBytes` | number, *optional* | File sizes |
| `batch`, `group` | text, *optional* | Codex's batch (none for a pilot) and anatomical group |
| `scientificQA`, `technicalQA`, `severity` | text | Your own statuses, as imported |
| `productionEligible` | true or false | Always false for a pilot |
| `notes` | list of notes | On exactly these files, oldest first. **There can be several** |

**Subject:** `pilotID` ("01" to "20" for a pilot, "023-12" for a candidate), `speciesID`, `assetID`, `revision`, `displaySHA256`, `thumbnailSHA256`.

**Note**

| Field | Type | Meaning |
|---|---|---|
| `id` | UUID | Stays the same in every export, so use it to avoid counting a note twice |
| `subject` | subject | |
| `observations` | list | Zero or more of the values below, in this order |
| `note` | text | As typed: any language, emoji, line breaks and quotes. May be empty if there are observations |
| `presentation` | presentation | What the owner was looking at |
| `device` | device | |
| `createdAt` | time | |

**Device:** `model` (such as `iPhone15,2`, with "(simulator)" added on one) and `system`.

**`measurements[]`:** `pilotID`, `revision` and `requestedPixels` (256, 512 or 1024) are always there. *Optional:* `file` (its path in the
pilot folder), `drawnWidth`, `drawnHeight`, `waitedMilliseconds`, `readingMilliseconds` (with the checksum), `decodingMilliseconds`,
`decodedBytes`, `failure`.

## Values

| Field | Values |
|---|---|
| `observations` | `looksCorrect`, `tooSmall`, `tooLarge`, `poorContrast`, `croppedAnatomy`, `incorrectAppearance`, `transparencyIssue`, `needsArtworkRevision`, `needsScientificReview`, `other` |
| `presentation.rowSize` | `appDefault` (64 pt, larger with larger text), `pt64`, `pt72`, `pt96`, `pt108`: the height of the 4:3 frame |
| `presentation.rendition` | `appDefault` (256 or 512 px, by size), `thumbnail` (256), `medium` (display file at 512), `full` (1,024) |
| `presentation.background` | `plate`, `screen`, `black`, `lightGrey`, `white` |

A note doesn't record whether the owner was looking at the row, the preview or full screen. The preview shows the page picture and the row together.

## Example

Made by the app's own code, then shortened to one pilot and one measurement. The phone, the times and the note are invented. A real file has 20
pilots, and its keys are in alphabetical order.

```json
{
 "schemaVersion": 1,
 "kind": "dive-id-pilot-review",
 "meaning": "Observations from a development build. Not an approval of any illustration.",
 "exportedAt": "2026-12-27T01:49:30Z",
 "app": {
  "build": "3",
  "configuration": "debug",
  "version": "0.5"
 },
 "device": {
  "model": "iPhone15,2",
  "system": "Version 18.6 (Build 22G86)"
 },
 "presentation": {
  "background": "plate",
  "rendition": "medium",
  "rowSize": "pt96"
 },
 "pilots": [
  {
   "commonName": "Red Lionfish",
   "displayBytes": 230032,
   "displayHeight": 709,
   "displayWidth": 1024,
   "notes": [
    {
     "createdAt": "2026-12-27T01:49:30Z",
     "device": {
      "model": "iPhone15,2",
      "system": "Version 18.6 (Build 22G86)"
     },
     "id": "3A4821C4-85C6-4749-A661-4119AD78E904",
     "note": "Pale fins fade\nin the row",
     "observations": [
      "tooSmall",
      "poorContrast"
     ],
     "presentation": {
      "background": "plate",
      "rendition": "medium",
      "rowSize": "pt96"
     },
     "subject": {
      "assetID": "illus:00000000-0000-0000-0000-000000000006:adult:lateral",
      "displaySHA256": "7ed4b061128effc8167fdc48e44930680a3add9706a3f4657ab6e5b5e0951f59",
      "pilotID": "08",
      "revision": 3,
      "speciesID": "00000000-0000-0000-0000-000000000006",
      "thumbnailSHA256": "703c6723115c6720ccdf29722b875a2758d6771e75404dd8088f6a0b35e26398"
     }
    }
   ],
   "productionEligible": false,
   "scientificName": "Pterois volitans",
   "scientificQA": "CORRECTED_PENDING_REVIEW",
   "severity": "P1",
   "subject": {
    "assetID": "illus:00000000-0000-0000-0000-000000000006:adult:lateral",
    "displaySHA256": "7ed4b061128effc8167fdc48e44930680a3add9706a3f4657ab6e5b5e0951f59",
    "pilotID": "08",
    "revision": 3,
    "speciesID": "00000000-0000-0000-0000-000000000006",
    "thumbnailSHA256": "703c6723115c6720ccdf29722b875a2758d6771e75404dd8088f6a0b35e26398"
   },
   "technicalQA": "FAIL",
   "thumbnailBytes": 23276
  }
 ],
 "earlierNotes": [],
 "measurements": [
  {
   "decodedBytes": 2904064,
   "decodingMilliseconds": 7.4,
   "drawnHeight": 709,
   "drawnWidth": 1024,
   "file": "display/00000000-0000-0000-0000-000000000006-illus-adult-lateral-r3.webp",
   "pilotID": "08",
   "readingMilliseconds": 2.1,
   "requestedPixels": 1024,
   "revision": 3,
   "waitedMilliseconds": 9.8
  }
 ],
 "memory": {
  "cacheLimitBytes": 32000000,
  "cachedPictureBytes": 3812352
 },
 "failures": []
}
```

## Changes

- A new **optional** field, or a new observation, keeps version 1. Ignore fields and values you don't know.
- Renaming, removing or changing the meaning of a field makes version 2, and is recorded here first.

`PilotReviewTests` lists every field, so one can't be added or lost by accident.

## Never in it

Photos, dives, sightings, feedback, places, people's names, the phone's name, other species, or paths on the phone. `note` holds
whatever the owner typed.

Unfinished notes are left out, and the gallery says which animals have one.
