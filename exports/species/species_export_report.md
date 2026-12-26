# Species export report

Written by `python3 Tools/SpeciesExport/export_species.py`. Don't edit it by hand.

Exported 2026-12-26 from commit `b09a11e00c7cb12fc991998e3e1add1214af2951`; catalogue files unmodified.

## Catalogue

**4,798 species**, each with one ID and one record. 10,325 catalogue entries, because a region lists species that are also in Global.

| Catalogue | Entries | Version | Source |
|---|---:|---:|---:|
| Global | 4,798 | 26 | species file |
| Indo-Pacific Regions | 3,592 | 1 | drawn from global |
| Mediterranean | 330 | 1 | drawn from global |
| Pacific Coast Regions | 566 | 1 | drawn from global |
| Tropical Atlantic Regions | 1,039 | 1 | drawn from global |

32 species are in Global and no region.

| Category | Species |
|---|---:|
| fish | 3,989 |
| eel | 311 |
| crustacean | 133 |
| mollusk | 93 |
| shark | 88 |
| ray | 66 |
| sea cucumber | 37 |
| seahorse | 27 |
| squid | 17 |
| octopus | 10 |
| sea urchin | 7 |
| turtle | 7 |
| worm | 6 |
| jellyfish | 5 |
| horseshoe crab | 1 |
| sea squirt | 1 |

Every species the app lists. Not included: retired Caribbean and Tropical Pacific packs and other test fixtures, import candidates never added, and names the import could not resolve.

## Description quality

Every description is present and unchanged: 4,798 of 4,798, 54–256 characters, median 166.
Most are short factual summaries (habitat, family, range, size, depth). What the animal looks like is mainly in the trait fields and `distinguishingFeatures`.

| Field | Recorded | Not recorded |
|---|---:|---:|
| Description | 4,798 | 0 |
| Distinguishing features | 4,798 | 0 |
| Colours | 2,610 | 2,188 |
| Patterns | 2,606 | 2,192 |
| Body shape | 4,414 | 384 |
| Tail shape | 1,966 | 2,832 |
| Mouth and head | 1,683 | 3,115 |
| Fins and spines | 3,092 | 1,706 |
| Maximum size | 4,622 | 176 |
| Depth | 3,797 | 1,001 |
| Habitat types | 4,329 | 469 |
| Alternative names | 3,202 | 1,596 |
| Similar species | 349 | 4,449 |
| Life stages | 490 | 4,308 |
| Differences between sexes | 282 | 4,516 |

The catalogue doesn't say which colour is main, and records no colour phases.

## Image cleanup

- Species with an image: **0** of 4,798. Before CC-002A: 3,926, with 872 without.
- Archived: 3,926 photos, 102,308,202 bytes, in `archive/legacy-species-images/`, with credits, licences and checksums.

## Readiness

| Readiness | Species | Meaning |
|---|---:|---|
| `READY_FOR_RESEARCH` | 2,995 | Named, and at least one colour or marking is recorded. Still needs research before drawing. |
| `DESCRIPTION_REVIEW_REQUIRED` | 1,803 | Named, but the catalogue records neither a colour nor a marking. Find them in a reliable source first. |
| `IDENTITY_REVIEW_REQUIRED` | 0 | The name, taxonomy or a possible duplicate must be settled first. |
| `BLOCKED` | 0 | No usable name or ID. |

Readiness is an automatic first sort, not a review. It verifies no species and approves nothing.

## Issues

9,069 rows in `species_data_issues.csv`. *Recorded* is a fact about the catalogue, *intake flag* was raised by the import, and *heuristic* is this tool's guess. None is a confirmed error.

| Issue | Species | Basis |
|---|---:|---:|
| `placeholder_order` | 1,968 | recorded |
| `missing_colour_and_markings` | 1,803 | recorded |
| `limited_description` | 1,212 | heuristic |
| `low_confidence_transcription` | 931 | intake flag |
| `recorded_variation` | 711 | recorded |
| `missing_common_name` | 448 | recorded |
| `updated_scientific_name` | 445 | recorded |
| `missing_markings` | 389 | recorded |
| `missing_colours` | 385 | recorded |
| `missing_size` | 176 | recorded |
| `same_text_as_another_species` | 64 | heuristic |
| `depth_outlier` | 16 | intake flag |
| `incomplete_taxonomy` | 8 | recorded |
| `missing_distribution` | 3 | recorded |
| `unclear_text` | 1 | heuristic |
| `invalid_identity` | 0 | heuristic |
| `missing_description` | 0 | recorded |
| `potential_duplicate` | 0 | heuristic |
