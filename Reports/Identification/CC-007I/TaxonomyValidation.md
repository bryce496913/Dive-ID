# Taxonomy and duplicate checks

Written by `python3 Tools/Expansion/expansion.py reports`.

Names were checked against the pinned SeaLifeBase and FishBase v26.06 tables, which carry WoRMS numbers (AphiaID). WoRMS itself can't be reached from the cloud session, so **nothing here was compared with WoRMS as it is today**.

## Result

| In the pinned tables | Species |
|---|---:|
| Accepted under the same name | 151 |
| Listed under another name | 7 |
| Not in SeaLifeBase | 7 |

- With a WoRMS number: 150 of 165.
- Problems left after the checks below: **0**.
- Catalogue species that share a name, spelling, synonym, source number or ID with a staged one: **0**.

## Names that differ from SeaLifeBase

The staged name is the one the pages read use now. The older name is kept as another name, so a search for it still works.

| Staged as | SeaLifeBase has | Group |
|---|---|---|
| *Radianthus magnifica* | *Heteractis magnifica* | sea anemone |
| *Radianthus crispa* | *Heteractis crispa* | sea anemone |
| *Radianthus malu* | *Heteractis malu* | sea anemone |
| *Bunodosoma cavernatum* | *Bunodosoma cavernata* | sea anemone |
| *Cylista elegans* | *Sagartia elegans* | sea anemone |
| *Exaiptasia diaphana* | *Aiptasia diaphana* | sea anemone |
| *Evasterias troschelii* | *Evasterias troscheli* | sea star |

## Not in SeaLifeBase

Their family, authority and places come from the pages read, and they have no WoRMS number here. **Check these seven first.**

| Species | Family | Places from the pages read |
|---|---|---|
| *Fromia nodosa* | Goniasteridae | Western Indian Ocean |
| *Luidia australiae* | Luidiidae | Eastern Indian Ocean, Southwest Pacific |
| *Pentagonaster duebeni* | Goniasteridae | Eastern Indian Ocean, Southwest Pacific |
| *Pentagonaster pulchellus* | Goniasteridae | Southwest Pacific |
| *Plectaster decanus* | Echinasteridae | Eastern Indian Ocean, Southwest Pacific |
| *Meridiastra gunnii* | Asterinidae | Eastern Indian Ocean, Southwest Pacific |
| *Calcinus tubularis* | Diogenidae | Eastern Central Atlantic, Mediterranean and Black Sea, Southeast Atlantic |

## Species that need a decision about their name

- ***Acanthaster planci***: staged as one species, as SeaLifeBase has it. Some authors split off the Pacific form (*A. solaris*) and the eastern Pacific one (*A. ellisii*). This pass read nothing that tells them apart by sight.
- ***Radianthus***: SeaLifeBase still calls these *Heteractis*. *Heteractis aurora* keeps its name.
- ***Exaiptasia diaphana***: SeaLifeBase also ties *Exaiptasia* to *Andresia*, another animal. That link was ignored.
- **Tube anemones** (Ceriantharia) are not sea anemones and were left out.

## Rules every staged record passes

`python3 Tools/Expansion/expansion.py check` applies them and fails on the first set that breaks one.

- Its scientific name, its spelling without the ending, its synonyms, its ID and its source number are new to the catalogue and to the set.
- Its common name and other names belong to no other species.
- It passes the catalogue's own validator and risk rules: ranges, units, places, known words.
- Its measurement suits its group: no total length for a sea star, an anemone or a hermit crab.
- Its traits fit its group and don't contradict each other: not five arms and more than five, not smooth and spiny.
- A sea star has a number of arms or is a cushion.
- It has a colour or marking, a feature or marking, and a sentence that tells it apart. Without them it isn't staged.
- It has a source and a place, no picture, and is a draft.

## Candidates not staged

| Outcome | Candidates |
|---|---:|
| not enough evidence | 44 |
| reserve | 29 |
| already in the catalogue | 23 |
| synonym or older name | 11 |
| not a marine animal divers meet | 2 |
| wrong group | 1 |

Each one with its reason: [RejectedCandidates.csv](RejectedCandidates.csv). "Reserve" means possible later, not refused.
