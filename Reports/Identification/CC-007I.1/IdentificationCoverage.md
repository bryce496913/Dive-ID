# What the catalogue covers, and what the expansion adds

Written by `python3 Tools/Expansion/expansion.py reports`. The first part is what Release shows; the second is the set that Debug and Internal have beside it.

## The approved species

- **4,798 species**, 4,798 different scientific names, 310 of them invertebrates.
- **Sea stars, sea anemones and hermit crabs: 0.**

### By animal group

| Group | Species |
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
| turtle | 7 |
| sea urchin | 7 |
| worm | 6 |
| jellyfish | 5 |
| horseshoe crab | 1 |
| sea squirt | 1 |

### By class

| Class | Species |
|---|---:|
| Teleostei | 4,321 |
| Elasmobranchii | 153 |
| Malacostraca | 132 |
| Bivalvia | 45 |
| Gastropoda | 39 |
| Holothuroidea | 37 |
| Cephalopoda | 36 |
| Not recorded | 8 |
| Echinoidea | 7 |
| Not assigned | 6 |
| Polychaeta | 6 |
| Scyphozoa | 5 |
| Merostomata | 1 |
| Ascidiacea | 1 |
| Thecostraca | 1 |

### By FAO area

A species counts in every area it lives in.

| Area | Species |
|---|---:|
| Western Central Pacific | 2,548 |
| Northwest Pacific | 1,942 |
| Eastern Indian Ocean | 1,890 |
| Western Indian Ocean | 1,817 |
| Eastern Central Pacific | 1,700 |
| Southwest Pacific | 707 |
| Western Central Atlantic | 633 |
| Southeast Atlantic | 568 |
| Southwest Atlantic | 512 |
| Southeast Pacific | 509 |
| Eastern Central Atlantic | 497 |
| Mediterranean and Black Sea | 330 |
| Northeast Atlantic | 279 |
| Northwest Atlantic | 276 |
| Northeast Pacific | 48 |
| Arctic Ocean | 20 |
| Bahamas | 7 |
| Antarctic Atlantic | 6 |
| Belize | 6 |
| Bonaire | 6 |
| Cayman Islands | 6 |
| Florida Keys | 6 |
| Puerto Rico | 6 |
| Antarctic Indian Ocean | 3 |

### By habitat

| Habitat | Species |
|---|---:|
| reef | 3,294 |
| shallow | 3,064 |
| sand | 1,305 |
| lagoon | 825 |
| rubble | 589 |
| seagrass | 575 |
| deep | 314 |
| mangrove | 277 |
| wall | 210 |
| open water | 101 |
| anemone | 45 |
| wreck | 9 |
| surface | 1 |

### What is missing

| Not recorded | Species | Share |
|---|---:|---:|
| English name | 448 | 9% |
| Colour in the record | 2,188 | 46% |
| Colour or marking in the record or the search evidence | 1,018 | 21% |
| Sentence on what tells it apart | 0 | 0% |
| Largest size | 176 | 4% |
| Depth | 1,001 | 21% |
| Habitat | 469 | 10% |
| Places | 4 | 0% |

### Names and duplicates

- Records that share a common name, ignoring hyphens and capitals: 6. That share a scientific name or a spelling of it: 0. That share a source number: 0.
- Other names carried by more than one species: 755. The search treats these as names of a group.
- Records that list an older scientific name: 213 by a rough count (another genus, the same species word).
- Records with a question still open after this pass: 42. See the [register](ScientificCorrections.md).
- The other gaps, species by species: [species_data_issues.csv](../../../exports/species/species_data_issues.csv).

No record was changed for any of these gaps: this pass corrects only the questions Codex sent.

## The added species

**165 species**, all drafts: in Debug and Internal, never in Release.

| Group | Species | Colour | Marking | Feature | Size | Depth | Look-alikes | English name | Uncertainty noted |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Sea anemones | 40 | 40 | 21 | 40 | 40 | 24 | 39 | 39 | 2 |
| Sea stars | 80 | 78 | 59 | 80 | 60 | 66 | 80 | 78 | 26 |
| Hermit crabs | 35 | 35 | 24 | 27 | 22 | 24 | 35 | 33 | 14 |
| Sharks | 8 | 8 | 8 | 7 | 8 | 8 | 8 | 8 | 0 |
| Rays | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 0 |
| All | 165 | 163 | 114 | 156 | 132 | 124 | 164 | 160 | 42 |

### Where they live

| Area | Added | Approved |
|---|---:|---:|
| Eastern Indian Ocean | 67 | 1,890 |
| Eastern Central Pacific | 63 | 1,700 |
| Western Central Pacific | 55 | 2,548 |
| Western Indian Ocean | 45 | 1,817 |
| Northwest Pacific | 45 | 1,942 |
| Southwest Pacific | 44 | 707 |
| Northeast Atlantic | 38 | 279 |
| Western Central Atlantic | 34 | 633 |
| Mediterranean and Black Sea | 31 | 330 |
| Northeast Pacific | 31 | 48 |
| Northwest Atlantic | 23 | 276 |
| Eastern Central Atlantic | 23 | 497 |
| Southwest Atlantic | 16 | 512 |
| Southeast Pacific | 16 | 509 |
| Southeast Atlantic | 14 | 568 |
| Arctic Ocean | 8 | 20 |
| Antarctic Indian Ocean | 1 | 3 |

### Traits the new words and questions rest on

A trait was added only where these records have it.

| Group | Trait | Species |
|---|---|---:|
| sea anemone | short tentacles | 28 |
| sea anemone | fish live in it | 10 |
| sea anemone | long tentacles | 9 |
| sea anemone | bumps or knobs | 8 |
| sea anemone | shrimps or crabs live in it | 7 |
| sea anemone | smooth surface | 7 |
| sea anemone | like a carpet | 5 |
| sea anemone | fine and fluffy | 3 |
| sea anemone | tentacle tips like bubbles | 2 |
| sea star | five arms | 60 |
| sea star | long, thin arms | 34 |
| sea star | bumps or knobs | 26 |
| sea star | spines | 19 |
| sea star | smooth surface | 18 |
| sea star | short or thick arms | 18 |
| sea star | more than five arms | 17 |
| sea star | hardly any arms | 5 |
| hermit crab | one claw much bigger | 20 |
| hermit crab | hairy legs or claws | 14 |
| hermit crab | sea anemones on its shell | 2 |
| hermit crab | smooth surface | 1 |
| hermit crab | spines | 1 |
