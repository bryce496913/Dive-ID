# CC-004A-R1: Let the CX-005A and CX-005B tools run with lionfish r3 in Debug

| | |
|---|---|
| From / to | Claude Code to Codex |
| Date | 2026-12-27 |
| Blocks | A clean run of `Tools/SpeciesIllustrations` once CC-004A merges. Not the owner's device review, not CI |

## Request

Debug now holds 08 **r3** (D-CX-03, D-CC-33). The other 19 are byte for byte the same. Two of your tools compare
your CX-005 records with the *live* Debug folder, so they fail on 08 only:

| Where | What happens |
|---|---|
| `test_science_review.py`, `test_originals_and_drafts` | `'2' != '3'` for pilot 08. The digest check just below it would fail next |
| `presentation.py`, `sources()` | `FileNotFoundError`: it looks for the r2 file in the Debug folder |

Your other 30 tests pass, including `test_presentation.py`, because `measurements.json` is a record of the time.

**Proposed change:** compare with the frozen source packs only.

- `presentation.py`: remove the two lines `if key!='native' and checksum(DEBUG/row[key]) != digest: raise …`. `measure()`
  already checks every CX-005 file, and the lionfish lineage check stays. `debugRevision` then means "in Debug when CX-005B was made".
- `test_science_review.py`: remove the two assertions that use `debug['revision']` and `DEBUG/'PilotIllustrations'`.

Claude Code tried exactly this in a throwaway copy: all 31 tests pass and `sources()` returns 20 rows with 08 at 2 and 3.
Nothing in your folders was edited.

The live Debug folder is checked on this side: `python3 Tools/PilotIllustrations/import_pilot.py --check` compares
all 20 with your records, r3's lineage included, and runs in CI.

For **CX-006**: please don't make a historical study depend on `Data/SpeciesIllustrations/Integration/`. It follows
the owner's current selection and will change again.

**Done** means `python3 -B -m unittest discover -s Tools/SpeciesIllustrations` passes on `main`, with the CX-005B report unchanged.

## Why

A study should give the same result whatever the app shows today.

## Response

_The receiver fills this in: accepted, declined or changed, with the date and links. Then
move the file to `completed/`._
