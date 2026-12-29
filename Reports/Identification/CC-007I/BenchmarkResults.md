# Does the search find the new species, and did anything old get worse?

Measured 2026-12-29 on Linux with the app's own engine, region Global. **Every case is synthetic**, written by an agent. They compare versions and don't show how well real divers will do. Nothing was run in Xcode or on an iPhone.

## The new species

150 descriptions, written before any of the 165 records. The staged species were added in memory; the app doesn't have them. This is a development set: it was looked at, and faults it showed were fixed.

| | Today's catalogue | With the staged species |
|---|---:|---:|
| Descriptions of one species: right one first | 0 of 116 | **66 (57%)** |
| … among the first three | 0 | 86 (74%) |
| … among the first ten | 0 | 97 (84%) |
| Descriptions of a group: right group first | 9 of 22 | **22 of 22** |
| Too vague or another animal: rightly not certain | 12 of 12 | 12 of 12 |
| Shown as a good match: right / wrong | 0 / 1 | 29 / 5 |
| 16 with follow-up questions, first / three / ten: before | 0 / 0 / 0 | 0 / 6 / 11 |
| … after the questions | 0 / 0 / 0 | **9 / 15 / 15** |

- **28 of the 116 are names** (common, scientific or part of one), and 27 of those come first. **From looks alone it is 29 of 53.** That is the number to watch.
- "Today's catalogue" can't be right about animals it doesn't have. It shows how seldom such an animal gets a false good match: once.
- 2 of the 116 expect species that were not staged for lack of evidence (*Alicia mirabilis*, *Nemanthus annamensis*).
- The first run gave 62 / 83 / 95 for first / three / ten.

### By group

| | One species described | First | In three | In ten | Right group first | Good match, right / wrong | Questions: before → after |
|---|---:|---:|---:|---:|---:|---:|---|
| Sea stars | 45 | 26 | 33 | 37 | 4 of 4 | 12 / 1 | 0 / 2 / 4 → 5 / 6 / 6 |
| Sea anemones | 30 | 17 | 21 | 23 | 3 of 3 | 8 / 2 | 0 / 2 / 3 → 3 / 4 / 4 |
| Hermit crabs | 23 | 13 | 17 | 21 | 6 of 6 | 6 / 1 | 0 / 1 / 3 → 1 / 4 / 4 |
| Sharks | 12 | 6 | 9 | 10 | 2 of 2 | 3 / 0 | 0 / 0 / 0 → 0 / 0 / 0 |
| Rays | 6 | 4 | 6 | 6 | 3 of 3 | 0 / 1 | 0 / 1 / 1 → 0 / 1 / 1 |

### By kind of description

| Kind | Descriptions | Of one species | First | In three | In ten |
|---|---:|---:|---:|---:|---:|
| too vague | 6 | 0 | 0 | 0 | 0 |
| fits several | 12 | 1 | 1 | 1 | 1 |
| body only | 7 | 0 | 0 | 0 | 0 |
| common name | 14 | 14 | 13 | 14 | 14 |
| by its looks | 53 | 53 | 29 | 38 | 44 |
| before the questions | 16 | 16 | 0 | 6 | 11 |
| part of a name | 6 | 6 | 6 | 6 | 6 |
| with a place | 8 | 8 | 3 | 5 | 5 |
| several animals | 4 | 0 | 0 | 0 | 0 |
| scientific name | 8 | 8 | 8 | 8 | 8 |
| look-alikes | 10 | 10 | 6 | 8 | 8 |
| not covered | 6 | 0 | 0 | 0 | 0 |

### Wrong ones shown as a good match

| Described | Shown first | Expected | |
|---|---|---|---|
| "round stingray" | *Taeniurops grabatus* | *Urobatis halleri*, second | Both have this name. A tie |
| "chocolate chip starfish, tan with dark brown spikes" | *Protoreaster nodosus* | *Nidorellia armata*, second | Both have this name. A tie |
| "big anemone with long white tentacles that end in purple tips" | *Condylactis aurantiaca* | *C. gigantea*, second | Close relatives with the same look |
| "carpet anemone … white and dark tentacles making a pattern" | *Oulactis muscosa* | *Stichodactyla haddoni*, not in ten | A real miss |
| "hermit crab with greenish claws and a blue band …" | *Calcinus elegans* | One of four others, third | Close relatives |

### What is still weak

- Places don't choose a species: "purple starfish in California" finds purple sea stars from anywhere.
- Species recorded in many colours fit many descriptions, so none stands out.
- "Small brown shark" fits most small sharks. The horn sharks need their ridges or fin spines mentioned.

## Everything the app could do before

Right species first / in three / in ten, after questions. *Check* sets are frozen: only totals were seen, and nothing was tuned on them.

| | Cases | CC-007H | CC-007I |
|---|---:|---|---|
| First 80 | 76 | 36 / 51 / 64 | 36 / 51 / 64 |
| Development | 131 | 56 / 84 / 110 | 56 / **86** / 110 |
| Fins | 33 | 15 / 24 / 29 | 15 / 24 / 29 |
| Sharks, rays, invertebrates | 103 | 56 / 88 / 98 | 56 / 88 / 98 |
| **Check** | 118 | 47 / 75 / 92 | **45 / 73 / 89** |
| Sharks, rays, invertebrates, check | 77 | 30 / 50 / 64 | 30 / 50 / 64 |
| Drawn from the catalogue | 150 | 7 / 14 / 38 | 7 / **16 / 39** |
| … check | 150 | 8 / 18 / 38 | 8 / 18 / 38 |
| … second check | 150 | 7 / 17 / 31 | 7 / 17 / 31 |

- **One set is two or three cases lower.** The old engine with the corrected records gives 46 / 74 / 90, so most of it comes from the corrections and one case each from the engine. Which cases they are wasn't looked at, because the set is frozen. No correction was taken back for it: the old records were wrong.
- **On the same records, the new engine changes 1 of 668 open descriptions:** "hermit crab with a red claw in a shell" used to get five wrong crabs, and now gets none.
- Written descriptions, first and in ten: 77 and 88, 96 and 117, 53 and 65. Before: 77 and 88, 96 and 116, 53 and 65.
- Visual builder and colour cases: the same, or one case either way.
- Good or strong matches in the guided sets, right / wrong: 36 / 6, as before. Confidence scenarios 11 / 0 and, in check, 4 / 1, as before.
- No expected result of an older test was changed. Three things were brought up to date: the stored search order and the catalogue version after the corrections, and one test that expects every question to be asked, which now leaves out questions about animals the catalogue lacks.

A first version let "ragged teeth" and two equal back fins make a sand tiger certain for a shark that isn't in the catalogue. The group's traits were cut back, and it is uncertain again.

## Speed

Linux, Release. A phone is slower and was not measured.

| | Before | Now | With the staged species |
|---|---:|---:|---:|
| First search | 1.4 to 1.6 s | 1.4 to 1.7 s | Not measured apart |
| Preparing the profiles, part of it | – | 0.9 to 1.0 s | 0.8 to 1.1 s |
| Later written searches, median / 95% | 31 to 32 / 96 to 101 ms | 31 to 32 / 99 to 106 ms | – |
| Eight mixed descriptions with their question, median / 95% | – | 24 to 25 / 39 to 43 ms | 31 to 32 / 41 ms |
| Memory growth | 53 MB | 46 to 54 MB | – |

"Before" is the engine of CC-007H on the corrected records.

With the staged species a search takes about 7 ms longer here: descriptions of a sea star or an anemone now have something to be compared with.
