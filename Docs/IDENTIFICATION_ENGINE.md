# Identification engine

How a written description becomes a list of possible species, why it works that way, and how
to measure or explain a search. Everything runs on the phone. No description leaves it.

- **In use since CC-005 (2026-12-27):** the evidence engine, below.
- **Kept as a fallback:** the engine before it, [unchanged](#switching-back).
- **What limits it now:** the catalogue. See [what is missing](#what-limits-it-now) and
  [how to add it](#adding-what-is-missing).

All figures here come from development and synthetic descriptions. **They are not evidence of
how well real divers will be served;** that still needs the
[independent diver collection](../Data/Evaluation/IndependentDiverCollection.md), which has no
records yet.

## The stages

| Stage | File in `DiveID/Core/Identification/` | What it does |
|---|---|---|
| Vocabulary | `MarineVocabulary.swift`, `MarineGroups.swift` | Words divers use, and what each says: a colour, shape, feature, group, habitat, behaviour. Never a species |
| Reading | `MarineObservationParser.swift` | Turns text into separate observations, each with its place, colours, number, certainty and the words it came from |
| Profiles | `SpeciesIdentificationProfile.swift` | What is recorded about each species, in the same terms, with where each fact came from |
| Ranking | `SpeciesEvidenceRanker.swift` | Weighs each observation against each species |
| Confidence | `IdentificationAssessment.swift` | Decides how much the evidence supports: an answer, a group, or a request for more |
| Explanation | `IdentificationAssessment.swift` | Says what matched, what didn't, what isn't recorded and what stays uncertain |
| Follow-up questions | `IdentificationRefinementService.swift` | Which question would separate the leading species best |
| Engine | `EvidenceIdentificationEngine.swift` | Runs the stages. Stops when a search is cancelled |

Each stage can be tested alone. `LocalMarineLifeIdentificationService` and the screens call the
engine through the same `DescriptionSearching` interface as before.

## Reading a description

*"Blue fish with a yellow tail and no stripes, maybe a spot near the eye"* becomes five
observations: blue body; yellow **tail**; stripes **absent**; a spot **by the eye**, less
certain; a fish.

- **Colours keep their place.** A yellow tail isn't a yellow fish. "On a yellow sponge" colours
  the sponge.
- **Colours are graded.** "Turquoise" is partly blue and partly green. The catalogue has 11
  colour words and stores pink as red and purple as blue, so those match less than fully.
- **Patterns keep their colour, direction, number and place.** Bars run down, stripes along.
- **"No stripes" counts against stripes. "I couldn't see its tail" says nothing** about the tail.
  "Maybe", "sort of" and "I think" lower the weight.
- **Sizes and depths are ranges.** "About 30 cm", "the size of my hand" and "tiny" each get
  their own. A species' maximum size is a maximum, so a smaller animal still fits.
- **Spelling is corrected cautiously:** one letter for a word of five or more, two for nine or
  more, never a word the catalogue or everyday English uses, and never when two words are as close.

## Profiles

Profiles are built from the catalogue in memory when the app opens (about 0.7 s on the Linux
test machine) and rebuilt when the catalogue changes. Nothing is stored, so nothing can go
stale or be damaged. They change no record.

| Where a fact comes from | Weight | Example |
|---|---:|---|
| The record's fields, or its own words | 1.0 | `colors`; "Yellow tail." |
| The species' names | 0.9 | Yellowtail tang, for a record with no colours |
| What is true of its whole group | 0.6 | Every boxfish is box-shaped |
| Not recorded | 0 | – |

- **Not recorded is kept as not recorded.** It never counts for or against a species.
- **Forms stay apart.** Juvenile, male and female looks are compared one at a time. A species
  never matches on its juvenile's colour plus its adult's stripes.
- **Outline and cross-section.** FishBase gives both and the records list them together. Beside
  an outline, "round" and "oval" are the cross-section and aren't used as the shape.

## Which species are compared

**Every one.** The previous engine first picked 50 by matching words, and the right species was
sometimes not among them. Comparing all 4,798 takes tens of milliseconds, so there is no
shortlist to be left off. Alternatives measured on the same descriptions:

<!-- retrieval -->
| Species compared | Dev. compared /90 | first | Tuning compared /125 | first | Check compared /68 | first | Median / 95th |
|---|---:|---:|---:|---:|---:|---:|---:|
| **Previous engine: 50 word matches** | 85 | 69 | 107 | 50 | 55 | 30 | 50 / 61 ms |
| Previous ranking, 200 word matches | 88 | 67 | 118 | 44 | 63 | 30 | 133 / 224 ms |
| Previous ranking, every species | 90 | 44 | 125 | 28 | 68 | 19 | 2018 / 2315 ms |
| New ranking, 50 word matches | 82 | 69 | 102 | 80 | 54 | 43 | 26 / 86 ms |
| New ranking, 200 word matches | 86 | 72 | 114 | 82 | 61 | 46 | 28 / 87 ms |
| New ranking, 200 word matches plus shared traits | 89 | 74 | 119 | 86 | 65 | 47 | 29 / 89 ms |
| **New ranking, every species (in use)** | 90 | 74 | 121 | 86 | 66 | 47 | 34 / 95 ms |
<!-- end -->

Word matching still helps with order: a record's own prose can say what no field does. The best
50 word matches get up to 1 point. This is used for order only, never shown as evidence, and
never lets a species in by itself. Values from 0 to 2.5 were tried on the development and tuning
descriptions; 1 was best.

## Weighing the evidence

For each observation, a species gets

> log ( chance a diver says this about it ÷ chance a diver says it about any species )

so a rare trait counts more than a common one: horns say more than blue. Three rules follow.

1. **A match adds.** The rarer the trait and the closer the fit, the more.
2. **A recorded difference subtracts, but never excludes.** Divers misjudge colour and size.
3. **A gap does nothing.**

| Constant | Value | Why |
|---|---:|---|
| Chance a described trait isn't really there | 0.12 | Mistakes, light at depth, and incomplete records |
| Chance a named group is right | 0.95 | People who say "ray" are nearly always looking at one |
| Habitat, behaviour, depth, place | × 0.5, 0.55, 0.6, 0.8 | Animals move. What they look like matters more |
| Whole-body traits, for a juvenile with no juvenile record | × 0.45 | Juveniles often look different |
| Word match | up to 1 | See above |
| Familiarity | about 0 to 1.9 | Below |

These are stated beliefs about descriptions, not fitted numbers. They were adjusted while
looking at the development and tuning descriptions, so results there are optimistic.

**Familiarity** separates species that fit equally well. It comes from the record: how many
countries, reef, shallow depth, number of names and, where recorded, how common it is. It is
added to the order only. **Eight older, hand-written records are nearly the only ones that say
how common they are** (Atlantic Blue Tang, Stoplight Parrotfish, Red Lionfish, Great Barracuda,
Green Sea Turtle, Spotted Eagle Ray, Queen Angelfish, French Angelfish). They are also the
answer in 56 of the 90 development cases, so development results flatter both engines.

**A name wins.** Typing a species' common or scientific name, or an alias, puts it first. With nothing else described, it is the only result.

## Confidence

| Outcome | When | What the diver sees |
|---|---|---|
| Strong candidate | At least four kinds of evidence, three of them telling, little against, and a clear lead | A strong match |
| Likely candidate | At least three kinds, two telling, and a lead | A good match |
| Several plausible | Close scores | "Several species fit" |
| Broad group only | The leaders are one group and can't be separated | The group is named |
| Insufficient information | Too little said: "fish", "blue", "something swimming" | Asks for one more detail |
| No supported match | Nothing fits, or an animal the catalogue doesn't have | Says so |

The number behind a match orders results and picks its label. **It is not a probability,** and
none is shown.

## Explanations

A result lists only what was actually weighed. When a record says "black spot" but not where,
the page says it has a black spot and that the place isn't recorded. It never repeats the
diver's words as if the record confirmed them. **Possible uncertainty** says when others fit as
well.

## Places and regions

- Nothing uses GPS, the network or a guess at where the diver is.
- A place in the description ("in the Red Sea") adds a little to species recorded there and
  takes a little from those that aren't. It excludes nothing.
- In **Global**, that is the only effect of location. In one of the four regions, only that
  region's species are compared, and naming a place outside it gives the same message as before.

## Follow-up questions

`IdentificationRefinementService` looks at the leading species and returns the questions whose
answers would separate them most, with only options that differ between them. It skips what was
already said, and always allows "not sure". An answer is added to the words of the description,
so it goes through the same reading. **No screen uses it yet.** The existing "Add details" screen
keeps its fixed questions, by design; the owner's planned pass for this is CC-007.

## Results

Release build, Linux, Global version 26. "Before" is the previous engine, unchanged.

<!-- results -->
|  | Development, before | now | Tuning, before | now | Check, before | now |
|---|---:|---:|---:|---:|---:|---:|
| Descriptions of a species or group |  | 90 |  | 125 |  | 68 |
| Species first | 69 (77%) | 74 (82%) | 50 (40%) | 86 (69%) | 30 (44%) | 47 (69%) |
| In the first three | 75 (83%) | 82 (91%) | 63 (50%) | 103 (82%) | 37 (54%) | 55 (81%) |
| In the first five | 78 (87%) | 84 (93%) | 74 (59%) | 107 (86%) | 40 (59%) | 59 (87%) |
| In the first ten | 81 (90%) | 85 (94%) | 82 (66%) | 112 (90%) | 45 (66%) | 60 (88%) |
| Compared at all | 85 (94%) | 90 (100%) | 107 (86%) | 121 (97%) | 55 (81%) | 66 (97%) |
| Mean reciprocal rank | 0.81 | 0.87 | 0.48 | 0.76 | 0.50 | 0.76 |
| No answer, though there is one | 0 | 0 | 15 | 4 | 5 | 2 |
| No answer when there should be none | 20/20 | 20/20 | 10/10 | 10/10 | 4/5 | 5/5 |
| Shown as a good or strong match, and wrong | 2 of 8 | 0 of 15 | 8 of 11 | 0 of 4 | 5 of 8 | 1 of 5 |
<!-- end -->

- **Development** are the 116 cases already used to improve the previous engine.
- **Tuning** (150) and **check** (78) are [new synthetic descriptions](../DiveIDTests/Fixtures/DiverDescriptions.v1.json)
  written for CC-005 before the engine was tuned. Check results were read only as totals, with
  one exception: the brief's own example, "Long brown snake thing sticking out of the rocks", is
  in it and was fixed after failing. Compared case by case once, after the last change, 28 check
  descriptions rank better, 36 the same and 4 worse: `diver-123` (6 to not shown), `diver-157`
  (5 to 7), `diver-164` (1 to 5) and `diver-220` (2 to 4). Nothing was changed because of them.
- Neither protected set was opened: not the benchmark's holdout, not any diver's record.
- Full results: [every case](../Reports/Identification/EngineEvaluation.json),
  [the engine before](../Reports/Identification/BaselineEvaluation.json).

### Speed

<!-- speed -->
|  | Before | Now |
|---|---:|---:|
| Search, median | 50 ms | 34 ms |
| Search, 95th of 100 | 61 ms | 95 ms |
| Slowest search | 97 ms | 116 ms |
| First search, everything built from nothing | 3.6 s | 4.5 s |
| Memory added | 55 MB | 59 MB |

Of a search now, reading takes 2 ms, word matching 12 ms and ranking every species 20 ms (medians). Loading the catalogue takes 0.8 s, building the
profiles 0.7 s and the word index 3.6 s; the app stores the word index, so that happens once per
catalogue version. Long descriptions take longest.
<!-- end -->

**These are not iPhone figures.** Nobody has measured this engine on a phone.

### Cases that got worse

<!-- regressions -->
Of the 215 development and tuning descriptions, 75 rank better, 123 the same and 17 worse:

| Description | Before | Now | Why |
|---|---:|---:|---|
| Green reef grazer with a beak and a yellow spot near its gill cover. `v05-02-diagnostic` | 1 | 3 | missing data: The record lists yellow but not the yellow spot by the gill cover. |
| Black angelfish covered in gold-edged scales, swimming with a partner by sea fans. `v05-04-diagnostic` | 1 | 2 | ambiguous: Queen Angelfish also has yellow-edged scales on record; only black separates them. |
| A compressed fish at 3 meters depth, blue stripes outlined black across yellow sides. `v05-14-paraphrase` | 1 | 4 | ranking: The striped sides are recorded, but its six listed colours dilute blue and yellow. |
| Reddish brown fish with cheek spines and pale stripes beside a bubble-tip anemone. `v05-16-paraphrase` | 1 | 2 | missing data: No colours recorded. |
| plain blue fish with a tiny mouth and crescent tail `realistic-008` | 1 | 3 | ambiguous: Several plain blue fish with a crescent tail fit; its tail shape is not recorded. |
| brown initial-phase grazer around one metre long `realistic-015` | 1 | 7 | missing data: No colours for the initial phase, which is brown and red with pale spots. |
| thick-bodied reef fish with obvious fused teeth `realistic-017` | 2 | 3 | ambiguous: Every parrotfish has fused teeth. |
| adult sea turtle whose shell looked mottled brown, not bright green `realistic-049` | 1 | 2 | ambiguous: A mottled brown shell fits Hawksbill turtle as well. |
| Tiny yellow square fish with black dots. `diver-030` | 6 | 7 | wrong data: Its shape is recorded as compressed, the opposite of a box. |
| Big grey shark with loads of white spots. `diver-034` | 5 | not shown | missing data: White spots over the whole back are recorded only as spots; six colours are listed. |
| pinkish clownfish with a white line down its back `diver-053` | 5 | 8 | missing data: The stripe down the back is not placed, and pink is stored as orange. |
| Something silver swimming in a school. `diver-074` | 1 | not shown | declined: "Something silver" in a school; the engine asks for more. |
| small bright orange juvenile wrasse with white blotches edged in black `diver-127` | 1 | not shown | missing data: No juvenile form and no colours recorded. |
| big black angelfish with yellow edges on its scales, two of them following us `diver-131` | 1 | 2 | ambiguous: Queen Angelfish also has yellow-edged scales on record. |
| tiny electric blue fish darting around the coral `diver-141` | 4 | not shown | declined: Blue, tiny and coral are all common; hundreds of species fit. |
| hawkfish with a long nose and red checkered pattern on a sea fan `diver-167` | 1 | 2 | missing data: Its long snout is not recorded. |
| hawkfish with freckles on its face `diver-215` | 2 | 4 | missing data: Freckles on the face are not placed. |
<!-- end -->

## What limits it now

Of the 55 development and tuning descriptions not answered first, 37 fail because the record
lacks what was described or is misleading, and 12 fit several species equally
([each case](../Data/Identification/SearchFailures.json)). Only
54% of species have any colour recorded, 12% have a pattern with its colour or place, and 1,719 have
nothing recorded that a diver could see on the animal
([coverage](../Reports/Identification/TraitCoverage.md)).

## Adding what is missing

1. The [enrichment queue](../Data/Identification/EnrichmentQueue.json) lists species and the
   traits wanted, most useful first. It is input, not progress.
2. Research comes back as one file per species, in the
   [trait evidence format](../Tools/Identification/trait-evidence.schema.json)
   ([example](../Tools/Identification/trait-evidence.example.json)): the trait, its value, where
   on the body, which form, sources, confidence, conflicts and review status. "Not found" is a
   valid result.
3. Check it:

   ```sh
   python3 Tools/Identification/trait_evidence.py FILE_OR_FOLDER
   ```

4. **A named human accepts or rejects each trait.** An agent never does.
5. Claude Code adds accepted traits to the catalogue in a pass of their own, renews
   `exports/species/`, and measures again.

Nothing in the app reads research files, and no illustration is ever a source for a trait.

After the catalogue or the failure list changes, renew the reports:

```sh
python3 Tools/Identification/audit_traits.py
```

## Measure it

```sh
DIVEID_ENGINE_EVAL_REPORT="$PWD/Reports/Identification/EngineEvaluation.json" \
  DIVEID_ENGINE_EVAL_ENGINES=evidence DIVEID_ENGINE_EVAL_STAGES=1 \
  swift test -c release -Xswiftc -enable-testing --filter testCompareEnginesOnDevelopmentDescriptions
```

`DIVEID_ENGINE_EVAL_ENGINES` takes several names, separated by commas: `previous`,
`previous-pool-200`, `previous-all-species`, `evidence`, `evidence-text-50`, `evidence-text-200`,
`evidence-text-traits-200`, `evidence-wording-0.5`. Keep `BaselineEvaluation.json` as it is.

## Explain a search

Put one description per line in a file:

```sh
DIVEID_EXPLAIN=descriptions.txt \
  swift test -c release -Xswiftc -enable-testing --filter testExplainDescriptions
```

It prints what was read, corrected and ignored, the leading species with each piece of evidence
and its weight, and the follow-up questions. In Debug and Internal builds the same report is at
the bottom of the results screen. It isn't in Release, and is never saved or sent.

## Switching back

- **For everyone:** set `DescriptionRetrievalEngine.productionDefault` to `.productionBM25`, in
  `DiveID/Core/Services/SemanticRetrievalRuntime.swift`. No data changes. Saved identifications
  open with either.
- **On one Debug build:** launch with `-DiveIDPreviousSearch YES`.

## The engine before: what it did well, and what it didn't

Kept in `HybridDescriptionSearchEngine`, `LocalObservationParser` and `LocalSpeciesRanker`.

**Well:** exact names, abstaining on vague text (20 of 20), few confident mistakes, and it could
be explained.

| Weakness | Effect |
|---|---|
| Only 50 word matches were ranked | 5 of 90 development answers were never considered. Ranking all species with the old ranker was worse: 44 of 90 first |
| Colours had no place | "Blue with a yellow tail" and "yellow with a blue tail" were the same |
| Stripes, bars and bands were one trait | Direction and number were lost |
| "No stripes" deleted the words | It counted for nothing |
| Fixed points: group 6, region 5, habitat and marking 4, colour 3 | Common traits counted as much as rare ones, and habitat more than colour |
| "Small" meant 10 cm, "deep" 30 m | Hard limits |
| Missing traits simply scored nothing, against a fixed total | Sparse records lost to full ones |
| Confidence was points out of 42 | It ignored how close the next species was |
