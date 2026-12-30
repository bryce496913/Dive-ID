# Wrong matches shown as good, and the lower frozen score

2026-12-30, Linux, the app's own engine. **All cases are synthetic.** They compare versions and don't show how real divers will do.

## In short

| 116 descriptions of one new species | CC-007I | Now |
|---|---:|---:|
| **Wrong, shown as a good match** | 5 | **2** |
| Right, shown as a good match | 29 | **30** |
| Right one first / in three / in ten | 66 / 86 / 97 | **68 / 89 / 99** |
| Too vague or another animal: rightly not certain | 12 of 12 | 12 of 12 |

Confidence wasn't lowered across the board: the number of right good matches went up. The two that are left are close relatives with the same look.

## The five, one by one

| Described | Shown as good | Cause | Done | Now |
|---|---|---|---|---|
| "round stingray" | *Taeniurops grabatus*, expected *Urobatis halleri* | **Shared name.** Two species have it, and a tie counted as good | Rule changed: a shared name is good only if the rest of the description fits one of them clearly better | Possible, both listed |
| "chocolate chip starfish, tan with dark brown spikes" | *Protoreaster nodosus*, expected *Nidorellia armata* | **Shared name**, the same | The same rule | Possible |
| "carpet anemone lying in sand with white and dark tentacles making a pattern" | *Oulactis muscosa*, expected *Stichodactyla haddoni* | **Words misread.** "Carpet" was lost inside the group's name, and "making" was "corrected" to "marking" | "Carpet anemone" now also says what it looks like. "Making" stays as it is | Possible. The expected one went from outside the first ten to second |
| "big anemone with long white tentacles that end in purple tips" | *Condylactis aurantiaca*, expected *C. gigantea* | **Look-alikes, and thin records.** Both have long tentacles with purple tips. One record says its tentacles are banded with white, the other lists white only for the whole animal | Nothing. A rule against it would weaken true matches, and no source was at hand to say more about the second | Still good, wrong. A diver can tell them by region: one lives only in the Mediterranean |
| "hermit crab with greenish claws and a blue band near the tip of its legs" | *Calcinus elegans*, expected one of four relatives | **Look-alikes, and a doubtful expectation.** *C. elegans* has greenish claws and blue bands too, so the match isn't plainly wrong | "Claws" no longer counts as evidence for a hermit crab, since all have them | Still good, but only just: 0.66 where good starts at 0.65. It was 0.80 |

None is a ranking, taxonomy or illustration fault.

## What changed in the rules

1. **A name that two species share** is a good match only with a lead of at least 0.3 in what else was described. This is the rule CC-007F set for every other match; names had been left out of it.
2. **What every hermit crab has** (a shell, legs, claws) and what every sea star and anemone does (holding on to rock) is no evidence.
3. **A likeness isn't a name.** "Star … like a comet" was a *strong* match for the fish called Comet.
4. **"Purple star" is a description.** The app made that name itself from "Purple starfish" and then took it for a certain one.

Nothing names a species or a test phrase. The threshold wasn't tuned: it is the one already in use.

## What it cost elsewhere

Good and strong matches, right / wrong:

| | CC-007I | Now | |
|---|---:|---:|---|
| New species, 116 descriptions | 29 / 5 | **30 / 2** | |
| All older sets with questions | 36 / 6 | 36 / 7 | The one more is a frozen case marked "not in the catalogue" |
| Confidence scenarios, development | 11 / 0 | 10 / 1 | The "wrong" one is right, see below. One right match is now only possible, because a hermit crab fits nearly as well |
| … check, frozen | 4 / 1 | 4 / 2 | The same: totals show it is a case marked "not in the catalogue" |
| Written, 283 descriptions | 28 / 1 | 28 / 2 | One is new, see below |

**Why "wrong" went up without a fault:** some older cases describe an animal the catalogue lacked, so any good match counted as wrong. One development case describes a sand tiger: "big brownish shark with ragged teeth sticking out, a hunched back and two back fins the same size, hanging in a cave". The app now has that shark and puts it first with 0.84. The case was left as it is, so the numbers stay comparable.

**One new wrong good match in the older sets:** "sandy coloured shark covered in small dark spots with a very long tail resting on the bottom" was written for the zebra shark. The new epaulette shark comes before it with 0.76, and every word fits it too. The zebra shark's record says only "spots and stripes". Its size would tell them apart, and the description has none. Left as it is: a rule against it would only hide that the description fits both.

## The frozen set that went down in CC-007I

The set of 118 guided cases fell from 47 / 75 / 92 to 45 / 73 / 89 (first, three, ten). **Its cases and answers were not opened, then or now, and nothing was tuned on it.** Two things could have caused it, so each was tested on something else:

| Question | Independent test | Result |
|---|---|---|
| Did the corrected records make their own species harder to find? | 40 new descriptions of corrected species, written from field knowledge before the run. The same engine on the records before and after the corrections | **No, slightly easier:** 16 / 29 / 31 before, **17 / 29 / 33** after. Six moved: four up (*Centropyge colini* from 43rd to 1st, *Rhinecanthus lunula* from 16th to 6th), two down (*Coris julis* from 2nd to 6th, *Cirrhitus rivulatus* from 1st to 2nd) |
| Did the engine change? | CC-007I's own comparison on the same records | 1 of 668 open descriptions |

What fits both: a correction moves the corrected species *and* everything close to it by a few hundredths. Where several fishes fit about equally, that is enough to swap places. In a set of 118 that shows as two or three cases, in either direction. **No correction was taken back:** each follows a source, and making a record wrong again to win a case would be the wrong trade.

Frozen totals now: **47 / 72 / 89**, against 47 / 75 / 92 in CC-007H and 45 / 73 / 89 in CC-007I. The first place is back; the first ten is not.

*Set used here: `DiveIDTests/Fixtures/CorrectedRecords.v1.json`, and a test that keeps at least 28 of the 40 in the first ten.*

## Limits

- The agent that wrote the records also wrote these descriptions.
- With 32 good matches in all, one case is worth three points. Don't read small differences as real.
- The number behind a match orders results and picks its label. It isn't a probability.
