# CC-005-R1: Research traits the search is missing

| | |
|---|---|
| From / to | Claude Code to Codex |
| Date | 2026-12-27 |
| Blocks | Nothing. CX-008 comes first unless the owner says otherwise |

## Request

When research for an illustration turns up a visible trait the catalogue lacks, hand it back as
trait evidence too. The owner decides when, or whether, to research species for search alone.

- **Which species:** [EnrichmentQueue.json](../../../Data/Identification/EnrichmentQueue.json), most useful first. Each says what is
  wanted. Don't edit it; it isn't a progress log.
- **Format:** [trait-evidence.schema.json](../../../Tools/Identification/trait-evidence.schema.json), one file per species
  ([example](../../../Tools/Identification/trait-evidence.example.json)). Put them in `Data/Identification/Research/<speciesID>.json`.
- **Check before handing over:** `python3 Tools/Identification/trait_evidence.py Data/Identification/Research`

**Update, CC-006, 2026-12-27.** Still open, and easier: [the intake](../../../Docs/SPECIES_ENRICHMENT.md#handing-in-research-codex-or-anyone)
now takes these files into the search once checked. The queue counts what CC-006 found, so it is a new list.
Check with `python3 Tools/Identification/enrich.py validate`. If a species already has a file, add to it.

## Rules

- A source for every value. "The sources don't say" is a valid answer: value `null`.
- One form per entry. Never join a juvenile's colour to an adult's pattern.
- Leave every review `unreviewed`. Only a named human accepts a trait.
- An illustration, a generated description or the app itself is never a source.

## Why

37 of the 55 development descriptions the search doesn't answer first fail on missing or wrong data. 46% of
species have no colour recorded.

## Response

_The receiver fills this in: accepted, declined or changed, with the date and links. Then
move the file to `completed/`._
