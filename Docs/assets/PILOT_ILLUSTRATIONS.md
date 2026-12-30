# Unapproved illustrations in Debug builds

Written in CC-004 (2026-12-26), rewritten in CC-007G. **Debug builds only**, so the owner can judge the art
in the real app. **None is approved.** Every scientific, technical and accessibility hold stands, and nothing here
changes a review record.

| Set | Pictures | Allowed by | Folder in the build |
|---|---|---|---|
| Pilots, CX-005 and lionfish r3 | 20 | [D-CC-29, D-CX-03, D-CX-05](../../coordination/DECISIONS.md) | `PilotIllustrations/` |
| CX-008 candidates, batches 001–082 | 531 | [D-CC-68, D-CC-69 and D-CC-79](../../coordination/DECISIONS.md) | `PilotIllustrations/Candidates/` |
| **Species with a picture** | **551 of 4,963** | | |

The whole path from Codex to the phone: [ILLUSTRATION_INTEGRATION.md](ILLUSTRATION_INTEGRATION.md).
To review them: [PILOT_REVIEW.md](PILOT_REVIEW.md) and [phase O of the iPhone tests](../DEVICE_TESTING.md#phase-o-the-new-illustrations).

## How it works

| Step | Where |
|---|---|
| 1. What the owner allowed, by species ID, revision and checksum | `Tools/PilotIllustrations/selection.json` (pilots), `authorised.json` (CX-008) |
| 2. The importer checks each against Codex's records and copies the files unchanged | `Tools/PilotIllustrations/import_pilot.py` |
| 3. The prepared folder and an inventory of each set | `Data/SpeciesIllustrations/Integration/PilotIllustrations/`, `pilot-inventory.csv`, `candidate-inventory.csv` |
| 4. Xcode copies the folder into Debug builds | `PilotIllustrations` in the project's resources |
| 5. The ordinary loader reads the sets in order | `DiveIDApp.makeIllustrationStore()` |

The prepared folder is committed, so a clean checkout builds with every picture and needs no preparation.
Git stores a file with the same bytes once, so the copies add nothing to the repository.

## Commands

| Command, after `python3 Tools/PilotIllustrations/import_pilot.py` | Does |
|---|---|
| (nothing) | Updates the folder and lists what Codex has made that isn't allowed yet. Twice changes nothing |
| `--check` | Changes nothing. Fails if the folder isn't what the sources say. In GitHub CI |
| `--check --decode` | Also decodes every picture (needs Pillow) |
| `--authorise 074-080 --decision D-CC-70` | Allows the pictures now in those batches, then updates |
| `--report FOLDER` | Writes the inventory, coverage and storage reports |

One that fails a check is left out and listed as `BLOCKED` with its reason, and the command fails. The species then has the ordinary stand-in.

## A pilot newer than its collection

Red Lionfish (08) is revision 3, which the owner chose in
[D-CX-03](../../coordination/DECISIONS.md#d-cx-03). CX-005's own records still say r2, so its line in
`selection.json` also names the revision's own `record` and the `decision`, and the importer requires both to agree.
Pilots 02, 07 and 18 are r2, the rest r1.

## Manifest

Contract 1.0's fields, with two differences that stop it passing for a production manifest:
`purpose` is `pilot`, and each entry has a `pilot` block with its set, batch, number and Codex's review statuses.
`productionEligible` is false throughout. The contract, its schema and its validator are unchanged.

## Turning them on and off

On by default in Debug. Home > Pilot Illustrations (Debug) > **Show unapproved illustrations in the app**, then
close and reopen the app. For one run from Xcode, add the launch argument `-pilotIllustrations NO`.

## Which picture is shown

1. An approved production illustration.
2. An owner-chosen pilot of the same species and variant.
3. A CX-008 candidate.
4. Another size of the same picture ([rules](ILLUSTRATION_LOADER.md#which-picture)).
5. The neutral stand-in, for the 4,286 species without one.

The sets are cached apart, so an approved picture never shows a candidate's pixels.

## Why Release can't contain them

| Barrier | Checked by |
|---|---|
| Release and Internal exclude the folder (`EXCLUDED_SOURCE_FILE_NAMES`) | `Tools/CI/static_xcode_settings.py`, in GitHub CI |
| The project refers to no other illustration folder, and has no build script that could copy one | The same |
| Nothing from it is under `DiveID/`, which every build bundles | `Tools/PilotIllustrations` tests, in GitHub CI |
| The sets, gallery and switch are compiled only with `DEBUG` | Release has no way to read a `pilot` manifest |
| The production loader refuses a `pilot` manifest and any entry that isn't eligible | `PilotIllustrationTests` |
| A built app is searched by file name, manifest and content | `check_build.py`, run by `Tools/CI/local_xcode_checks.sh` and `validate_device_release.py` |

**No agent has seen a real Xcode build**, so the first barrier is confirmed only by reading the project file.
`local_xcode_checks.sh` on the Mac proves it.

## Extra diagnostics

Same log as [the loader](ILLUSTRATION_LOADER.md#diagnostics).

| Code | Meaning |
|---|---|
| `pilotMissing` | A Debug build without the folder |
| `checksumMismatch` | A file isn't the one that was allowed. Unapproved sets only |
| `revisionMismatch` | An entry names another revision's file |

## Limits

- One adult picture per species; no juveniles or females.
- Alternative text is generated from the species name and view. The contract wants reviewed text.
- Size: 73 MB in Debug, nothing in Release. [Storage](../../Reports/Identification/CC-007G/IllustrationStorage.md).
