# Can the 65 staged species be found, and did anything old get worse?

Measured 2026-12-30 on Linux with the app's own engine, region Global. **Every case is synthetic.** An agent wrote the descriptions and the records, so they compare versions and don't show how real divers will do. Nothing ran in Xcode or on an iPhone.

## In short

- **With set 2 the right species is first in 86 of 118 descriptions and in the first three in 99.** Five of the 118 expect a species that isn't staged and can't be found.
- **Good matches: 34 right, 1 wrong.** All 29 vague or foreign descriptions were held back.
- **Without set 2, today's app is unchanged:** every older result is the same as in CC-007I.1.
- **Speed is the same.**

## 158 new descriptions

Written and saved before any species was drafted or any code changed ([file](../../../DiveIDTests/Fixtures/MacroDevelopment.v1.json), its own commit). A development set: faults it showed were mended, so the last column is no independent score. None comes from a frozen or protected set.

| | Today's catalogue | Set 2, first run | Set 2, now |
|---|---:|---:|---:|
| One species meant: right one first | 0 of 118 | 81 | **86 (73%)** |
| … among the first three | 0 | 92 | **99 (84%)** |
| … among the first ten | 0 | 101 | **106 (90%)** |
| **From looks alone,** first / three / ten | 0 | – | **65 / 78 / 85 of 96** |
| A group meant: right group first | 0 of 15 | – | **15 of 15** |
| Vague, or an animal the app lacks: not sure | 29 of 29 | – | **29 of 29** |
| Shown as a good match, right / wrong | 0 / 1 | – | **34 / 1** |
| 14 vague starts, before questions | 0 | – | 2 / 8 / 13 |
| … after questions | 0 | – | **11 / 14 / 14** |

The first run had 57 staged species, the last has 65. The eight added ones are mantis shrimps, several of them look-alikes of species that were there.

| | One species meant | First | In three | In ten | Good, right / wrong |
|---|---:|---:|---:|---:|---:|
| Nudibranchs | 81 | 60 | 68 | 72 | 26 / 0 |
| Mantis shrimps | 37 | 26 | 31 | 34 | 8 / 1 |

| Kind of description | Cases | First | In three | In ten |
|---|---:|---:|---:|---:|
| Looks of a nudibranch | 42 | 38 | 40 | 40 |
| Looks of a mantis shrimp | 20 | 14 | 16 | 17 |
| Book words, "cerata", "uropods" | 20 | 12 | 15 | 16 |
| Names | 22 | 21 | 21 | 21 |
| Vague, then questions: first list | 14 | 1 | 7 | 12 |

**The one wrong good match:** "rainbow shrimp living in a hole" gives a prawn that really has that name. It does so today too.

**Expected and not staged:** *Chromodoris quadricolor* (twice), *Peltodoris nobilis*, *Rissoides desmaresti*, *Cadlina luteomarginata*. They stay in the numbers as misses.

## What if the app lacks the species?

For 78 descriptions the right species was taken out. The app looked sure of another one in **7**. Six are true look-alikes: [which ones](LookalikeAnalysis.md#the-seven-that-still-look-sure-without-their-species).

## The older set and these two groups

The 150 descriptions of CC-007I hold two of these animals, as examples of what the app lacks: "purple nudibranch with orange gills" (x135) and "green mantis shrimp with big eyes" (x138). They were **not changed**. With set 2 the catalogue does have both groups, and what they expect, "nothing sure", still holds: the app shows several at 0.58 and 0.52.

## Everything the app could do before

Today's catalogue, first / three / ten. *Check* sets are frozen: only totals were seen.

| | Cases | CC-007I.1 | Now |
|---|---:|---|---|
| New species of CC-007I | 116 | 68 / 89 / 99 | the same |
| … their good matches, right / wrong | | 30 / 2 | the same |
| First 80, after questions | 76 | 36 / 51 / 63 | the same |
| Development | 131 | 56 / 87 / 109 | the same |
| Fins | 33 | 15 / 24 / 29 | the same |
| Sharks, rays, invertebrates | 103 | 56 / 85 / 98 | the same |
| **Check** | 118 | 47 / 72 / 89 | the same |
| Sharks, rays, invertebrates, check | 77 | 29 / 50 / 64 | the same |
| Drawn from the catalogue | 150 | 7 / 18 / 44 | the same |
| … check, second check | 300 | 9 / 19 / 40, 7 / 16 / 32 | the same |
| Written: development, tuning, check | 283 | 77 / 83 / 87, 94 / 112 / 117, 52 / 57 / 65 | the same |
| Visual: development, check | 112 | 35 / 51 / 57, 24 / 37 / 42 | the same |
| Visual, sharks, rays, invertebrates: development, check | 62 | 25 / 30 / 32, 17 / 25 / 28 | the same |
| Colours: development, check | 213 | 90 / 113 / 127, 39 / 51 / 63 | the same |
| Confidence scenarios, good right / wrong: development, check | 141 | 10 / 1, 4 / 2 | the same |

The stored search orders of all five packs are unchanged as well.

## Speed and size

Linux, Release, versions in turn, machine idle. **A phone is slower and was not measured.**

| | CC-007I.1 | Now | With set 2 |
|---|---:|---:|---:|
| Loading the catalogue | 794 ms | 796 ms | – |
| First search, index included | 1,027 to 1,098 ms | 1,006 to 1,082 ms | 1,311 to 1,564 ms, against 1,295 for today's catalogue in the same test |
| Later written searches, median / 95% | 24 to 25 / 74 to 75 ms | 24 to 25 / 75 to 76 ms | – |
| Search with its question, median / 95% | 37 / 82 ms | 38 / 87 ms | – |
| The same on the new descriptions, median / 95% | – | 20 / 28 ms | 21 / 28 ms |
| Choices of the visual builder | – | 0.01 ms | 0.01 ms |
| Visual builder, an update, median / 95% | 14 / 55 ms | 14 / 57 ms | – |
| Memory the search adds | 55 MB | 55 to 56 MB | – |
| Data in the app | 29.4 MB | unchanged | about 0.3 MB more |

Everything stays on the phone. Set 2 itself is 0.5 MB in the repository and not in the app.
