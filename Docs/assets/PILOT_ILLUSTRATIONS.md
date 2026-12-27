# Pilot illustrations in Debug builds

Written in CC-004 (2026-12-26), updated in CC-004A. Twenty candidates, 19 from CX-005 and lionfish r3
from CX-005A, appear in **Debug builds only**, so
the owner can judge them in the real app. **None is approved.** Their anatomical and technical
holds stand, and nothing here changes a review record. To test on an iPhone, follow
[the iPhone testing guide](../DEVICE_TESTING.md); to compare sizes and take notes, [the review steps](PILOT_REVIEW.md).

## How it works

| Step | Where |
|---|---|
| 1. The exact candidates: pilot number, species ID, revision | `Tools/PilotIllustrations/selection.json` |
| 2. The importer checks them against Codex's records and copies the files unchanged | `Tools/PilotIllustrations/import_pilot.py` |
| 3. Prepared folder: 20 display images, 20 thumbnails, a manifest. Beside it, the inventory | `Data/SpeciesIllustrations/Integration/PilotIllustrations/`, `pilot-inventory.csv` |
| 4. Xcode copies the folder into Debug builds | `PilotIllustrations` in the project's resources |
| 5. The ordinary loader reads it after the approved set | `DiveIDApp.makeIllustrationStore()` |

The prepared folder is committed, so a build needs no preparation. Git stores a file with the
same bytes once, so the copies add nothing to the repository. The importer only reads the sources:
`Reports/IllustrationReview/CX-005/` and `CX-005A/08/r3/`.

## Changing the selection

```bash
python3 Tools/PilotIllustrations/import_pilot.py
```

```bash
python3 Tools/PilotIllustrations/import_pilot.py --check
```

The first prepares the folder; running it again changes nothing. The second only checks. New
candidates never arrive by themselves: edit `selection.json`. If Codex issues a new revision of
a selected candidate, the check fails until someone looks at it and updates the number.

Each candidate must match on species ID, catalogue names, revision, file names, checksums,
format, dimensions and shape. One that doesn't is left out, listed as `BLOCKED` in the
inventory with the reason, and the command fails. One whose `humanDecision` becomes `REVISE`,
`REGENERATE` or `REJECT` is left out too.

## A revision newer than its collection

Red Lionfish (08) is revision 3, which the owner chose in
[D-CX-03](../../coordination/DECISIONS.md#d-cx-03). CX-005's own records still say r2, so its line in
`selection.json` also names two things, and the importer requires both:

- `record`: the revision's own record. It must be the same species, variant and view, follow directly
  from the reviewed revision with matching checksums for all three old files, and match the new files.
- `decision`: an owner decision that exists in `DECISIONS.md`.

This is a visual choice for testing. r3 keeps its scientific, technical and accessibility holds, and
its page says it isn't approved. r2 stays in Codex's folder. The app holds one revision of each.

## Revisions in the app

| Revision | Pilots |
|---|---|
| r1 | 01, 03, 04, 05, 06, 09, 10, 11, 12, 13, 14, 15, 16, 17, 19, 20 |
| r2 | 02, 07, 18 |
| r3 | 08 |

Checksums, sizes, sources and statuses: [pilot-inventory.csv](../../Data/SpeciesIllustrations/Integration/pilot-inventory.csv).

## Manifest

Contract 1.0's fields, with two differences that stop it passing for a production manifest:
`purpose` is `pilot`, and each entry has a `pilot` block with Codex's review statuses.
`productionEligible` is false throughout. The contract, its schema and its validator are unchanged.

## Turning pilots on and off

On by default in Debug. Home > Pilot Illustrations (Debug) > **Show pilots in the app**, then
close and reopen the app. For one run from Xcode, add the launch argument `-pilotIllustrations NO`.
To remove them from the project, take `PilotIllustrations` out of the app target's resources.

## Which picture is shown

1. An approved production illustration.
2. A pilot of the same species and variant.
3. Another size of the same picture ([rules](ILLUSTRATION_LOADER.md#which-picture)).
4. The neutral stand-in.

The two sets are cached apart, so an approved picture never shows a pilot's pixels.

## Why Release can't contain them

| Barrier | Checked by |
|---|---|
| Release and Internal exclude the folder (`EXCLUDED_SOURCE_FILE_NAMES`) | `Tools/CI/static_xcode_settings.py`, in GitHub CI |
| Nothing from it is under `DiveID/`, which every build bundles | `Tools/PilotIllustrations` tests, in GitHub CI |
| The pilot source, gallery and switch are compiled only with `DEBUG` | Release has no way to read a `pilot` manifest |
| The production loader refuses a `pilot` manifest and any entry that isn't eligible | `PilotIllustrationTests` |
| A built app is searched by file name, manifest and content | `check_build.py`, run by `Tools/CI/local_xcode_checks.sh` and `validate_device_release.py` |

The first barrier is an Xcode setting that **has not yet been seen working in a real build**,
because this pass had no Mac. `local_xcode_checks.sh` proves it.

## Gallery

Home > **Pilot Illustrations (Debug)**. All 20 in Codex's order with names, revision and
number of notes. Controls change the row size, picture size and background. Tap one for a large
preview, full screen, notes and its open issues; swipe or use the arrows. **Open species page** goes to
the ordinary page. **Load every picture** loads all 40 files, and the 512 px size, names any that
fail, and shows how long it took. Your notes stay on the phone and change no review record.
Everything is explained in [PILOT_REVIEW.md](PILOT_REVIEW.md).

## Extra diagnostics

Same log as [the loader](ILLUSTRATION_LOADER.md#diagnostics).

| Code | Meaning |
|---|---|
| `pilotMissing` | A Debug build without the pilot folder |
| `checksumMismatch` | A pilot file isn't the one that was reviewed. Pilots only |
| `revisionMismatch` | An entry names another revision's file |

## Limits

- One adult picture per species; no juveniles or females.
- Alternative text is generated from the species name and view. The contract wants reviewed text.
- The pilot is not a model for release: approved art comes through CC-008's tool.
