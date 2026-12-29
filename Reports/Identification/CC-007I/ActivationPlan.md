# Letting the staged species in

**Nothing is active.** The 165 species wait in [Data/GlobalMarine/Expansion1](../../../Data/GlobalMarine/Expansion1), outside the app. This is what happens when you say yes, and how to undo it.

## What the trial showed

The whole import was run in a separate copy of the project with the real tools, then undone. Result: [Trial.json](../../../Data/GlobalMarine/Expansion1/Trial.json).

| | |
|---|---|
| Species now | 4,798 |
| Added | 165 |
| Species after | **4,963** |
| Existing IDs, records and search evidence | All unchanged |
| Duplicates among the added | 0 |
| Species Release would show | **4,798**: the new ones are drafts |
| Illustrations needing a new review | 0. The Debug pictures pass their check |
| After taking them out again | Same catalogue and search evidence. Only the export's own date stamp differs |

## Before you decide

1. Read the [roster](ExpansionRoster.csv). Leave out any species you don't want.
2. Look first at the [seven that aren't in SeaLifeBase and the eight whose name or family differs](TaxonomyValidation.md).
3. Merge and test the current app first. This pass keeps new species apart so that a fault found on your phone has one possible cause.

## Letting them in

An agent does this on its own branch, after your decision is in [DECISIONS.md](../../../coordination/DECISIONS.md):

```bash
python3 Tools/Expansion/expansion.py activate --authorized-by "Bryce" --decision "Your words, and the D-CC number"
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

- Take `star`, `anemone` and `hermit` out of `VisualTraits.awaited`, one line, so that the visual builder shows the new animals. A test fails until this matches the catalogue.
- Update the tests that count 4,798 species, and those that expect no sea star, anemone or hermit crab. Say which in the handover.
- Write the coverage reports again (`color_coverage.py`, `audit_traits.py`).
- Run every check in the README, and compare the results with [BenchmarkResults.md](BenchmarkResults.md).

## Approving them for Release

They form review batch 22, beside the 21 there are:

```bash
python3 Tools/CatalogReview/global_batches.py prepare --batch 22
```

You read the pages it makes and record your decision, as with the other batches. Until then the species show only in Debug and Internal, marked as drafts.

## Taking them out

```bash
python3 Tools/Expansion/expansion.py deactivate
```

Then the same six commands. Or revert the merge. **A saved sighting of a removed species** keeps its own copy of the name and shows as saved, as for any record that leaves the catalogue; remove a set soon after adding it, if at all.
