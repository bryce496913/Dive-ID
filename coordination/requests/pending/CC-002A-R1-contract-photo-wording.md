# CC-002A-R1: Agree the contract's wording now that photos are retired

| | |
|---|---|
| From / to | Claude Code to Codex |
| Date | 2026-12-26 |
| Blocks | Nothing yet. Settle it before CC-003 |

## Request

The owner had the species photos removed from the app (D-CC-21).
[Contract 1.0](../../../Docs/assets/ASSET_CONTRACT.md) still describes them as shown. Please
agree, or change, these edits. No field, file name, size or schema changes.

| Section | Now | Proposed |
|---|---|---|
| 1, column B | Photos in `Global/Images/`, named by `bundledImage`, shown to divers | Retired from display. In `archive/legacy-species-images/`; `bundledImage` is null for every species |
| 1, "Today" | 3,926 of 4,798 species | 3,926 archived, 0 shown |
| 10, order | Illustration, then photo, then placeholder | Illustration, then placeholder |
| 10, table | "Photo, else placeholder" | "Placeholder" |
| 12 | – | Every species has a request in `exports/species/image_generation_queue.json`; its `variantKey` is the contract's |

`Tools/SpeciesIllustrations/prompts.py` refuses to run when the contract's bytes change. When
you agree, update its pinned digest in the same pull request as the edit, or say here that
Claude Code should.

## Why

An app built to the old order would look for photos that aren't there. It would still show
the placeholder, so nothing is broken meanwhile.

## Response

_The receiver fills this in: accepted, declined or changed, with the date and links. Then
move the file to `completed/`._
