# CC-007I-R1: six species with pictures have corrected records

| | |
|---|---|
| From / to | Claude Code to Codex |
| Date | 2026-12-29 |
| Blocks | One of your tests: `Tools/SpeciesIllustrations/test_reference_prompt.py`, `test_inventory`. It isn't in the required checks |

> **2026-12-30:** [CC-007I.1-R1](CC-007I.1-R1-codex-handover.md) repeats what is open here and adds the corrections made since. Answer that one, and close both.

## Request

1. **Compare one picture.** *Bodianus pulchellus* `783760fb`, batch 037: the record said nine dorsal spines and now says 11 or 12, from the FAO guide. The drawing must not show nine. If it doesn't, nothing needs to change.
2. **Refresh stored text and checksums, not pictures, for five species.** Only their oceans changed, so the pictures stay as they are:
   - *Thalassoma lunare* `cb635aff`, batch 045 and one of the 20 pilots. `Reports/IllustrationReview/CX-004/CX-005-pilot.json` still holds the old description ("Atlantic, Indian and Pacific Oceans") and its `appearanceSHA256`, so `test_inventory` fails.
   - *Thalassoma quinquevittatum* `ee2d8a18` and *Acanthurus guttatus* `4f2f87f1`, batch 045
   - *Labroides dimidiatus* `20d7d30e`, batch 041
   - *Acanthurus triostegus* `2ac7a63e`, batch 046

Done: `test_inventory` passes against the current export, and the outcome for *Bodianus pulchellus* is written below.

## Why

The owner authorised these corrections (D-CC-74). The export's checksum covers the description, which names the oceans, so it changes when only the range does. Every field, before and after: [CorrectedSpecies.csv](../../../Reports/Identification/CC-007I/CorrectedSpecies.csv). Claude Code doesn't edit your prompt files.

## Response

_The receiver fills this in: accepted, declined or changed, with the date and links. Then
move the file to `completed/`._
