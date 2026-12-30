# Can the new species be found, and did anything old get worse?

Measured 2026-12-30 on Linux with the app's own engine, region Global. **Every case is synthetic**, written by an agent. They compare versions and don't show how well real divers will do. Nothing ran in Xcode or on an iPhone.

## In short

- **The new species are found, a little better than in the trial of CC-007I.** From looks alone the right one is first in 30 of 53 and in the first three in 40.
- **Everything the app could do before is as good as before, within three cases either way.** With 165 more animals to choose from, a few old answers move down a place.
- **The frozen set that fell in CC-007I is back up,** from 45 / 73 / 89 to 47 / 72 / 89, without anyone looking at it.
- **Speed is the same.** Searches take 1 to 2 ms longer on this computer.

## The new species

### The 150 descriptions of CC-007I

Written before the records. A development set: its faults were looked at and mended.

| | CC-007I, added in memory | Now, in the app |
|---|---:|---:|
| Descriptions of one species: right one first | 66 of 116 | **68 (59%)** |
| … among the first three | 86 | **89 (77%)** |
| … among the first ten | 97 | **99 (85%)** |
| **From looks alone,** first / three / ten | 29 / 38 / 44 of 53 | **30 / 40 / 45** |
| Descriptions of a group: right group first | 22 of 22 | 22 of 22 |
| Too vague or another animal: rightly not certain | 12 of 12 | 12 of 12 |
| Shown as a good match, right / wrong | 29 / 5 | **30 / 2** |
| 16 with questions, first / three / ten: before | 0 / 6 / 11 | 1 / 6 / 11 |
| … after | 9 / 15 / 15 | 9 / 14 / 14 |

| | One species described | First | In three | In ten | Before |
|---|---:|---:|---:|---:|---|
| Sea stars | 45 | 26 | 33 | 37 | the same |
| Sea anemones | 30 | 19 | 24 | 25 | 17 / 21 / 23 |
| Hermit crabs | 23 | 13 | 17 | 21 | the same |
| Sharks | 12 | 6 | 9 | 10 | the same |
| Rays | 6 | 4 | 6 | 6 | the same |

### 70 new descriptions in divers' own words

"Starfish with chunky arms", "bubble looking anemone", "crab walking around in a shell". What each should give was written before the first run: 18 brief ones that fit several species, and 52 longer ones. The set showed faults, which were mended, so the last column isn't an independent score.

| | First run | Now |
|---|---:|---:|
| Brief: the right kind of animal first | 15 of 18 | **17 of 18** |
| Brief: shown as certain without reason | 1 | **0** |
| Longer: the right kind first | 45 of 52 | **50 of 52** |
| Longer, where one species was meant: first / three / ten | 21 / 31 / 33 of 42 | **22 / 35 / 37** |
| Longer: good matches, right / wrong | 2 / 2 | 2 / 1 |

**What was mended:** "star" with nothing else is a sea star. A colour before "anemone" isn't dropped any more. "Bristly" and "furry" are hairy. "Making" is no longer read as "marking". A name after "like" isn't the animal's name.

**Still wrong:**

- "Carpet looking creature on the reef" gives a wrasse first and the sun anemone third. It asks which animal it was, and one tap settles it.
- "Blob of dark red jelly" is not taken for a beadlet anemone.
- "Hermit crab with white spots on red legs" is a good match for *Pagurus cuanensis*, whose record does say so. *Dardanus megistos* was meant, and comes after it.

### The ten new questions

24 new species, each with only a vague start such as "starfish". A simulated diver answers what a diver could know, and says "Not sure" otherwise.

| After | Right one first | In three | In ten | Middle position |
|---|---:|---:|---:|---:|
| no answer | 3 | 7 | 13 | 10 |
| 1 | 3 | 8 | 16 | 5 |
| 2 | 4 | 9 | 18 | 5 |
| 3 | 4 | **11** | **18** | 5 |
| 5 | 4 | 11 | 19 | 5 |

Most of the gain comes from the first three questions. Good matches: 1 right, 0 wrong.

| Question | Asked | Better / same / worse | |
|---|---:|---:|---|
| Tentacles | 8 | 7 / 0 / 1 | Useful |
| Surface of a sea star | 9 | 7 / 1 / 1 | Useful |
| One claw bigger | 6 | 5 / 1 / 0 | Useful. **Was never asked before this pass** |
| Number of arms | 10 | 5 / 2 / 3 | Useful |
| Shape of the arms | 9 | 5 / 0 / 4 | Mixed: "thick" and "thin" are judged differently |
| Tentacle tips | 4 | 1 / 3 / 0 | Weak: most records don't say |
| Animals living in it | 4 | 2 / 1 / 1 | Mixed |
| Colour of legs or claws (older) | 5 | 0 / 1 / 4 | **Poor for hermit crabs:** the right one lost places in 4 of 5. It is older than this pass and works for other crabs, so it was left. Worth a look with real sightings |
| Hairy legs | 0 | – | Never worth asking here: only a "yes" says anything |
| Living in a snail's shell | 0 | – | For a plain "crab". It is asked there |
| What the arms belonged to | 0 | – | For "something with arms". It is offered there |

Tests confirm that no question comes up for the wrong kind of animal, none repeats what was said or answered, "Not sure" changes nothing, a changed answer replaces the old one, and taking answers away gives the first list again. **An answer that a record can't confirm never counts against that species.**

### By tapping alone

16 new species in the visual builder: the right one is first, in three and in ten for 8 / 13 / 15 from the choices, and 9 / 13 / 16 after the questions. Whatever is tapped, the first three are of that kind of animal.

## Everything the app could do before

Right species first / in three / in ten, after questions. *Check* sets are frozen: only totals were seen, and nothing was tuned on them.

| | Cases | CC-007I | Now |
|---|---:|---|---|
| First 80 | 76 | 36 / 51 / 64 | 36 / 51 / 63 |
| Development | 131 | 56 / 86 / 110 | 56 / 87 / 109 |
| Fins | 33 | 15 / 24 / 29 | 15 / 24 / 29 |
| Sharks, rays, invertebrates | 103 | 56 / 88 / 98 | 56 / **85** / 98 |
| **Check** | 118 | 45 / 73 / 89 | **47 / 72 / 89** |
| Sharks, rays, invertebrates, check | 77 | 30 / 50 / 64 | 29 / 50 / 64 |
| Drawn from the catalogue | 150 | 7 / 16 / 39 | 7 / 18 / 44 |
| … check | 150 | 8 / 18 / 38 | 9 / 19 / 40 |
| … second check | 150 | 7 / 17 / 31 | 7 / 16 / 32 |
| Written, development | 90 | 77 / 83 / 88 | 77 / 83 / 87 |
| Written, tuning | 125 | 96 / 113 / 117 | 94 / 112 / 117 |
| Written, check | 68 | 53 / 58 / 65 | 52 / 57 / 65 |
| Visual, after questions | 64 | 35 / 51 / 57 | 35 / 51 / 57 |
| … check | 48 | 24 / 37 / 42 | 24 / 37 / 42 |
| Visual, sharks, rays, invertebrates | 32 | 25 / 30 / 32 | 25 / 30 / 32 |
| … check | 30 | 17 / 25 / 28 | 17 / 25 / 28 |
| Colours, first / three / five / ten | 143 | 90 / 114 / 120 / 128 | 90 / 113 / 119 / 127 |
| … check | 70 | 37 / 50 / 57 / 63 | 39 / 51 / 57 / 63 |

- **Three fewer in the first three** among sharks, rays and invertebrates: a guitarfish described as "like a shark with a flat pointy head" now has the sand tiger before it, whose snout is on record as flat and pointed; a small round ray has the new round stingrays before it; and a crab has a hermit crab before it. All are new animals that fit, and none is shown as a good match.
- **A fault the benchmark found:** plain "crab … with a brown shell" first gave hermit crabs. A hermit crab now fits the word "crab" less than a crab with its own shell. There is a test for it.
- Good and strong matches: [ConfidenceEvaluation.md](ConfidenceEvaluation.md).
- **Tests brought up to date, none weakened:** the stored search orders (Global only; the other four packs are identical in all 137), the number of drafts, and the sources that may be credited, now that a draft can cite Wikipedia.

## Speed and size

Linux, Release, the two versions in turn on an idle machine. A phone is slower and was not measured.

| | CC-007I | Now |
|---|---:|---:|
| Loading the catalogue | 758 to 761 ms | 787 to 794 ms |
| Preparing the first search | 893 to 945 ms | 960 to 966 ms |
| Later written searches, median / 95% | 22 / 71 to 73 ms | 23 to 24 / 73 to 74 ms |
| Search with its question, median / 95% | 36 / 79 ms | 37 / 85 ms |
| Visual builder, an update, median / 95% | 14 / 52 ms | 14 / 55 ms |
| Memory the search adds | 53 MB | 55 to 57 MB |
| Highest memory of the test, all packs | 208 to 213 MB | 212 to 227 MB |
| Catalogue files | 28.7 MB | 29.4 MB |
| Pictures, Debug only | 68.7 MB | 73.1 MB |

That is about what 165 more species should cost. Memory differs between runs by more than it rose.
