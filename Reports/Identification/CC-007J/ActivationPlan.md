# Letting set 2 in

**Nothing is active.** 40 nudibranchs and 25 mantis shrimps wait in [Data/GlobalMarine/Expansion2](../../../Data/GlobalMarine/Expansion2), outside the app.

## What the trial showed

The whole import ran in a separate copy of the project with the real tools, and was undone again. Result: [Trial.json](../../../Data/GlobalMarine/Expansion2/Trial.json).

| | |
|---|---|
| Species now | 4,963 |
| Added | 65 |
| Species after | **5,028** |
| Existing IDs, records and search evidence, set 1's too | All unchanged |
| Duplicates among the added | 0 |
| Species Release would show | **4,798**: the new ones are drafts |
| Pictures added | 0 |
| Illustrations needing a new review | 0 |
| After taking set 2 out again | Set 1 stays active. Same catalogue and search evidence. Only the export's own stamp differs |

## Before you decide

1. **Test the current app on your Mac and phone first.** A fault found then has fewer possible causes.
2. Read the [roster](ExpansionRoster.csv). Leave out any species you don't want.
3. Look at the 22 marked "Requires owner review" and the 12 marked "Requires further scientific verification" in the [illustration list](IllustrationHandover.csv). For most, two sources give different sizes.

## Letting it in

An agent does this on its own branch, once your decision is in [DECISIONS.md](../../../coordination/DECISIONS.md):

```bash
python3 Tools/Expansion/expansion.py --set 2 activate --authorized-by "Bryce" --decision "Your words, and the D-CC number"
```

Add `--exclude` with the IDs you don't want. Then, in this order:

```bash
python3 Tools/FishBaseIntake/publish_global.py
```

```bash
python3 Tools/FishBaseIntake/derive_regions.py
```

```bash
python3 Tools/PhotoIndex/restamp.py
```

```bash
python3 Tools/Identification/enrich.py build
```

```bash
python3 Tools/SpeciesExport/export_species.py
```

```bash
python3 Tools/PilotIllustrations/import_pilot.py --sync
```

In the same change:

- **No Swift change is needed.** The builder and the questions follow the species in the build.
- Update the tests that count 4,963 species, and say which in the handover.
- Add `ucmp.berkeley.edu`, `seaslugsofhawaii.com` and `doris.ffessm.fr` to the sites a draft may cite (`draftHosts` in `CatalogueAttributionTests.swift`).
- Write the coverage reports again (`color_coverage.py`, `audit_traits.py`).
- Run every check in the README and compare with [BenchmarkResults.md](BenchmarkResults.md).

## Approving them for Release

They would be review batch 23. Until you approve it, the species show in Debug and Internal only, marked as drafts.

```bash
python3 Tools/CatalogReview/global_batches.py prepare --batch 23
```

## Taking it out

```bash
python3 Tools/Expansion/expansion.py --set 2 deactivate
```

Then the same six commands, or revert the merge. Set 1 isn't touched. A sighting saved with one of these species keeps its own copy of the name.

## The next sets

The same path takes them: a folder `Data/GlobalMarine/Expansion3`, an entry in `SETS` in `Tools/Expansion/expansion.py`, then the same commands with `--set 3`. The [22 species kept for later](RejectedCandidates.csv) are a start.
