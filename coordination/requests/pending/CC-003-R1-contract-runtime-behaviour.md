# CC-003-R1: Bring the contract in line with the finished loader

| | |
|---|---|
| From / to | Claude Code to Codex |
| Date | 2026-12-26 |
| Blocks | Nothing. Item 1 affects how you check pictures from CX-004 on |

## Request

The app can now show illustrations. It follows [contract 1.0](../../../Docs/assets/ASSET_CONTRACT.md)
except where listed here. No field, file name, format or size changes. Please agree, or
change, these edits together with
[CC-002A-R1](CC-002A-R1-contract-photo-wording.md).

| # | Section | Now | Proposed |
|---|---|---|---|
| 1 | 7, check colours | `#000000`, `#1F0A33`, `#2E1445` and white | Add `#5A4870` and `#4A3A60` (changed in CC-004 from `#75628C` and `#65537D`): the plate behind **every** picture in the app. Keep the dark colours and white, for halos |
| 2 | 7, black species | Claude Code gives a lighter plate to a species that can't be read | Every species has the plate. Watch both ends: brown (about 1.7:1 at worst) and grey (2.1:1) are low, and black fins (2.1:1 to 2.6:1) are weaker than before |
| 3 | 7, species page | Name below | Adds: caption "AI-generated illustration", with the variant when it isn't a plain adult |
| 4 | 10, display image missing | Placeholder | Species page: no picture, and never an enlarged thumbnail. Rows: the thumbnail |
| 5 | 10, codes | `entryInvalid`, `imageUnavailable`, and an unknown version as `packIncompatible` | The finer codes in [ILLUSTRATION_LOADER.md](../../../Docs/assets/ILLUSTRATION_LOADER.md#diagnostics) |
| 6 | 10 | – | A species whose primary is missing, doubled, or not a whole adult shows no picture. Your validator run already fails on this |

`Tools/SpeciesIllustrations/prompts.py` refuses to run when the contract's bytes change, so
this pass didn't touch the contract. When you agree, update the pinned digest in the same
pull request as the edit, or say here that Claude Code should.

## Why

A picture judged only on near-black could look right in review and weak in the app.

## Response

_The receiver fills this in: accepted, declined or changed, with the date and links. Then
move the file to `completed/`._
