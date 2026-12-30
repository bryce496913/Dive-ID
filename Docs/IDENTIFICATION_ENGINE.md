# Identification engine

How a written description becomes a list of possible species, why it works that way, and how
to measure or explain a search. Everything runs on the phone. No description leaves it.

- **In use since CC-005 (2026-12-27):** the evidence engine, below.
- **Kept as a fallback:** the engine before it, [unchanged](#switching-back).
- **Since CC-006 it also reads evidence kept beside the records:** located colours, markings and
  forms from FishBase, Wikipedia and hand research ([guide](SPECIES_ENRICHMENT.md)).
- **What limits it now:** still mostly data. See [what is missing](#what-limits-it-now) and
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
| Follow-up questions | `IdentificationRefinementService.swift` | Which question would separate the leading species best ([more](GUIDED_IDENTIFICATION.md)) |
| Answers | `AnswerWeighing.swift` | What each answer counts for, compared with the likely species |
| Engine | `EvidenceIdentificationEngine.swift` | Runs the stages. Stops when a search is cancelled |

Each stage can be tested alone. `LocalMarineLifeIdentificationService` and the screens call the
engine through the same `DescriptionSearching` interface as before.

## Reading a description

*"Blue fish with a yellow tail and no stripes, maybe a spot near the eye"* becomes five
observations: blue body; yellow **tail**; stripes **absent**; a spot **by the eye**, less
certain; a fish.

- **Colours keep their place.** A yellow tail isn't a yellow fish. "On a yellow sponge" colours
  the sponge.
- **How much of the animal.** "Completely yellow" and "yellow all over" speak of the whole animal, "mostly yellow" of most of it. "Yellow fish"
  leaves it open. "All its fins are yellow" speaks of the fins.
- **An edge isn't the part.** "Black tips on its fins", "a tail edged in white" and "only the tips are yellow" are edges.
- **Colours are graded.** "Turquoise" is partly blue and partly green. The catalogue has 11
  colour words and stores pink as red and purple as blue, so those match less than fully.
- **Patterns keep their colour, direction, number and place.** Bars run down, stripes along, and so does one "from its nose to its tail".
- **Halves.** "Purple in front and yellow behind" gives each colour its half. One of them alone ("a yellow reef behind it") says nothing about the animal.
- **"No stripes" counts against stripes. "I couldn't see its tail" says nothing** about the tail.
  "Maybe", "sort of" and "I think" lower the weight.
- **Sizes and depths are ranges.** "About 30 cm", "the size of my hand" and "tiny" each get
  their own. A species' maximum size is a maximum, so a smaller animal still fits.
- **Spelling is corrected cautiously:** one letter for a word of five or more, two for nine or
  more, never a word the catalogue or everyday English uses, and never when two words are as close.

## Profiles

Profiles are built from the catalogue in memory when the app opens (about 0.7 s on the Linux
test machine) and rebuilt when the catalogue changes. Nothing is stored, so nothing can go
stale or be damaged. They change no record. A missing or unreadable evidence file leaves the records alone.

| Where a fact comes from | Weight | Example |
|---|---:|---|
| The record's fields, or its own words | 1.0 | `colors`; "Yellow tail." |
| Evidence beside the record (`SpeciesEnrichment.swift`) | 0.95 | "Two black bars on the side", from the source's description |
| The species' names | 0.9 | Yellowtail tang, for a record with no colours |
| What is true of its whole group | 0.6 | Every boxfish is box-shaped |
| Not recorded | 0 | – |

- **Not recorded is kept as not recorded.** It never counts for or against a species.
- **Said twice, counted once.** The search takes the best statement about a trait, never the sum,
  so a trait in both the record and the evidence is worth no more, and a fuller profile gains
  nothing for what the diver didn't mention.
- **Body colour.** Records list colours without saying where. When a source gives the body's own colour,
  "a yellow fish" is compared with that, and the other colours count as being elsewhere.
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

**How widely a species is known** is the other part, since CC-007D: up to 1.2 for a species with an article in all five Wikipedias that were read, as much
as a record's own "common". It exists for every species, so the eight records above are no longer alone. It is a guess at what a diver is likely
to have met, **never evidence**: it orders equals, isn't shown, and can't make a match good or strong by itself.

**The whole animal's colour.** Since CC-007D the described body colour is also compared with the tail and fins on record, unless the diver spoke of them:

| Described | Each of tail, fins and body in the same colour | In another colour |
|---|---:|---:|
| "Completely yellow" | +0.55 | −0.7, and −0.5 for markings in another colour |
| "Mostly yellow" | +0.3 | −0.3 |
| "Yellow", and no other colour or marking mentioned | +0.25 | −0.12 |
| "Yellow" beside other colours or markings | 0 | 0 |
| Tail or fins not recorded | 0 | 0 |

**A name wins.** Typing a species' common or scientific name, or an alias, puts it first. With nothing else described, it is the only result.
**Except** a lesser name that only says a colour and a kind of animal. "Grey shark" is listed as a name of the spot-tail shark and "brown stingray" of
Jenkins whipray, but who writes them is describing. Since CC-007D they count as a description.

**Outlines** (CC-007E). A ray's disc is round, like a diamond or much wider than long; its tail is long or short; a shell is a spiral, two halves or an ear. One excludes
the others, so a described outline counts against a species recorded with another, and never against a silent record. Round and diamond shade into each other and count half.
What the family mostly has fills a silent record, and gives way to the species' own.

**No markings** counts 0.8 against a species with markings on its back or sides, 0.3 for markings only on its fins, tail or head, and nothing for the belly.

**Lengths of a part.** Octopuses, squids and cuttlefishes are measured without their arms and lobsters often by the carapace. "About 60 cm" doesn't count against a mantle of 20 cm.

**A "squid looking thing"** may not be a squid: the kind of animal then counts 0.6.

## Confidence

An outline that whole families share, and "flat", never count as telling, so they can't make a match good or strong by themselves.

| Outcome | When | What the diver sees |
|---|---|---|
| Strong candidate | At least four kinds of evidence, three of them telling, little against, and a clear lead | A strong match |
| Likely candidate | At least three kinds, two telling, and a lead | A good match |
| Several plausible | Close scores | "Several species fit" |
| Broad group only | The leaders are one group and can't be separated | The group is named |
| Insufficient information | Too little said: "fish", "blue", "something swimming" | Asks for one more detail |
| No supported match | Nothing fits, or an animal the catalogue doesn't have | Says so |

**A good or strong match also needs a clear lead** (CC-007F): what the diver described must fit the first species at least 0.3 better than each of its twelve closest
rivals. Otherwise it stays *possible*, whatever else speaks for it. The lead counts only what was described and compared. It leaves out:

- **a name made of common words.** "Black sea urchin" is one urchin's name and also what anyone would call five others;
- **a trait only a species' name gives,** when the rivals' records are silent about it. Silence isn't a difference;
- **how widely a species is known, and the wording of its record.** They order species that fit equally and say nothing about this animal;
- **facts nobody has confirmed** ([unconfirmed excerpts](SPECIES_ENRICHMENT.md#search-excerpts-are-leads)), for or against. None is in the app since CC-007H (D-CC-62); the rule stays for when one is.

**A name two species share doesn't settle which one it is** (CC-007I.1). "Round stingray" and "chocolate chip starfish" each belong to two. They still come
first, as *possible* matches, and become good only when the rest of the description fits one of them at least 0.3 better than the other. Before, a tie was shown as good.

**A name anyone would use for others is a description.** "Brown ray" is one ray's name, and 39 other rays are brown. A main name that says one plain colour or marking and the kind of animal,
where at least three others of that kind could be called the same, no longer counts as naming a species (151 names). Typed alone it still comes first, as a *possible* match, with the others the words fit and a question.
"Whale shark", "Copper shark" and "Blue-spotted stingray" are names as before.

One clue said three ways counts once, a trait nobody recorded is never a contradiction, and a full record gets nothing for being full. The rules change no species' place in the list.
They are in `ConfidenceRules`; [how they were chosen and what was dropped](../Reports/Identification/CC-007F.md#confidence).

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

Since CC-007 the results screen can ask one question at a time, chosen for the species still in the running.
[Guided identification](GUIDED_IDENTIFICATION.md) explains how it chooses, what an answer means and how well it works.
An answer is read like the observations above, and then counts only as far as it sets a species apart from the other likely ones
([how](GUIDED_IDENTIFICATION.md#how-an-answer-is-weighed)). It is never added to the text. "Add Details" feeds the same reading. **Without answers, results are exactly what they were.**

## Visual descriptions

Since CC-007C a diver can tap what they saw instead of writing it. A choice holds the same observations the reader makes from words, and is
weighed the same way. [Visual identification](VISUAL_IDENTIFICATION.md) lists what each choice means. **Ranking and written searches are unchanged.**
The engine before this one, kept as the fallback, doesn't read choices, and nothing about it changed in CC-007D or CC-007E.

## Results

**Newest figures: [CC-007G](../Reports/Identification/CC-007G.md)**, with a faster first search and about 100 corrected facts; [CC-007F](../Reports/Identification/CC-007F.md) checked evidence and made matches stricter; [CC-007E](../Reports/Identification/CC-007E.md) added sharks, rays and invertebrates, and [CC-007D](../Reports/Identification/CC-007D.md) added colours by body part. Right species first in 77 of 90
development, 96 of 125 tuning and 53 of 68 check descriptions, and in the first ten in 88, 116 and 65. The sections below are the earlier passes.

### CC-006: the same engine with evidence beside the records

Release build, Linux, Global version 26, the same descriptions. No expected answer changed.

<!-- cc006 -->
|  | Development, before | now | Tuning, before | now | Check, before | now |
|---|---:|---:|---:|---:|---:|---:|
| Descriptions of a species or group | | 90 | | 125 | | 68 |
| Species first | 74 (82%) | 78 (87%) | 86 (69%) | 92 (74%) | 47 (69%) | 49 (72%) |
| In the first three | 82 (91%) | 86 (96%) | 103 (82%) | 108 (86%) | 55 (81%) | 54 (79%) |
| In the first five | 84 (93%) | 86 (96%) | 107 (86%) | 112 (90%) | 59 (87%) | 59 (87%) |
| In the first ten | 85 (94%) | 87 (97%) | 112 (90%) | 118 (94%) | 60 (88%) | 62 (91%) |
| Compared at all | 90 (100%) | 90 (100%) | 121 (97%) | 121 (97%) | 66 (97%) | 66 (97%) |
| Mean reciprocal rank | 0.87 | 0.91 | 0.76 | 0.81 | 0.76 | 0.78 |
| No answer, though there is one | 0 | 0 | 4 | 4 | 2 | 2 |
| No answer when there should be none | 20/20 | 20/20 | 10/10 | 10/10 | 5/5 | 5/5 |
| Shown as a good or strong match, and wrong | 0 of 15 | 0 of 17 | 0 of 4 | 0 of 8 | 1 of 5 | 1 of 9 |

- **Check is the fairest column.** Its descriptions were not read in this pass, and the gain there is small: first place in 49 instead of 47, first three in 54 instead of 55.
- Development and tuning failures were read, and some species in them were researched by hand, so those gains are partly made to measure.
- The brief's targets are 85% first, 95% in three and 98% in ten. Development reaches the first two, tuning and check none.

**Where the gain comes from**

| | Development /90: first, first 3, first 10 | Tuning /125 | Check /68 |
|---|---:|---:|---:|
| Records alone (CC-005) | 74, 82, 85 | 86, 103, 112 | 47, 55, 60 |
| With the source evidence, no hand research | 75, 86, 87 | 90, 105, 115 | 47, 55, 62 |
| Plus hand research | 78, 86, 87 | 92, 108, 118 | 49, 54, 62 |
| The last row without the one engine change (body colour) | 76, 86, 86 | 90, 106, 116 | 50, 55, 62 |

On the check descriptions, the evidence read by machine for thousands of species adds no first places; the
hand research adds two. The body-colour rule helps on descriptions that were read (+4) and not on the check (-1), so
it is unproven. It stays because its reason holds without the benchmark, and is one constant to turn off.

The one engine change: when a source gives the body's own colour, "a yellow fish" is compared with that. A
second small one stops holding back species described only by their phases, such as parrotfishes.

**Speed**

|  | Records alone | With evidence |
|---|---:|---:|
| Search, median | 46 ms | 45 ms |
| Search, 95th of 100 | 127 ms | 124 ms |
| Slowest search | 169 ms | 164 ms |
| First search, everything built from nothing | 7.1 s | 6.5 s |
| Memory added | 50 MB | 60 MB |
| Building the profiles | – | 1.0 s |
| Evidence file | none | 0.68 MB (0.17 MB compressed) |

Both columns come from one run on a shared Linux machine; differences this small are noise. **Nothing was measured on an iPhone.**

### Cases that rank lower since CC-006

31 development and tuning descriptions rank better, 173 the same and 11 worse:

| Description | Before | Now | Why |
|---|---:|---:|---|
| Orange fish with black flanks and a pale band on its head, tucked into an anemone. `v05-15-paraphrase` | 1 | 2 | Fire clownfish now has orange, black and a white head bar on record, as its sources describe it, so it fits the words as well. |
| gray-brown marine turtle resting under a reef ledge `realistic-044` | 1 | 3 | Its colours are now recorded for Hawksbill and Loggerhead turtles too; nothing else in the description separates the three. |
| butterflyfish with one big black spot near the tail `diver-050` | 1 | 10 | Spots are now placed for many butterflyfishes, so several fit one black spot near the tail as well as the expected species. |
| Black and white fish with a really long streamer. `diver-060` | 3 | 4 | White, black and the long fin are now recorded for both. "Streamer" does not say which fin, so gobies and blennies with long fins or tails fit equally. |
| massive school of big silver fish going round in a tornado, forked tails `diver-075` | 1 | 4 | Silver and schooling are now recorded for many big fish with forked tails. |
| small thin blue fish with a black stripe cleaning a bigger fish `diver-115` | 1 | 5 | Bluestriped fangblenny, a cleaner mimic, now has blue and black stripes on record. It fits the words as written. |
| juvenile angelfish, dark blue with white circles `diver-128` | 2 | 4 | The juveniles are now recorded as dark blue with white lines and rings. "White circles" is read as spots, not rings. |
| big headed little fish popping up and down out of its burrow, had eggs in its mouth `diver-160` | 1 | 2 | Jawfishes are recorded as burrowing and carrying eggs. A cardinalfish with a recorded blunt head ranks just ahead. |
| At the end of the dive two fish came past, about hand sized, tall and thin, black white and yellow bands, and each one had a really long white thread trailing from the top fin. Pointy mouth too. `diver-200` | 1 | 2 | Black, white, yellow and the long fin are now recorded. "Trailing" is misread as a slender body, which counts against a tall fish. |
| hawkfish with freckles on its face `diver-215` | 4 | 9 | Several hawkfishes now have spots recorded on the face; the expected two still do not. |
| long yellow stick fish hanging vertically next to the coral `diver-217` | 6 | 9 | Trumpetfishes (Aulostomus), the likeliest answer, are not in the catalogue. Cornetfishes have no yellow form in the sources read. |

<!-- end -->

### CC-005: this engine and the one before it, on the records alone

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

**Since CC-007G the first search after starting is about four times faster** on the same computer (5.6 s to 1.3 s), with identical results: species documents, the word index and the profiles
are prepared on several cores (`ConcurrentMap`). Searches after it are at least as fast as before. [Figures](../Reports/Identification/CC-007G.md#speed). The table is from CC-006.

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

## Sea stars, sea anemones and hermit crabs (CC-007I)

165 species came in with CC-007I.1 (D-CC-78) as **drafts, in Debug and Internal**. Release shows approved species only, so there a description of a
sea star still ends in "the catalogue has none", no question about one is asked and the visual builder has no tile for it. All of that follows from the species a build may show; nothing is switched by hand.

- **Traits.** Five arms or more, long, short or hardly any; smooth, bumpy or spiny. Long, short, carpet-like or fluffy tentacles, their
  tips, and who lives among them. One big claw, hairy legs, anemones on the shell. Two new parts: the middle, and an anemone's stalk.
- **What a word means depends on the animal.** "Long arms" is a trait of a sea star and "long tentacles" one of an anemone.
  On a sea star, "no arms" is the shape of a cushion star.
- **What they all have is never evidence:** a borrowed shell, legs or claws for a hermit crab, arms for a sea star, holding on to a rock for either.
- **Divers' short words** (CC-007I.1). "Purple star with skinny arms" is a sea star, unless another animal is named or "star" describes a marking. A crab *in* a shell is a
  hermit crab; a crab *with* a hard shell is any crab. "Green anemone" is a green animal, and "a fish in a green anemone" isn't.
- **"Crab" alone means one with its own shell first (CC-007I.1).** A hermit crab still fits the word, 1.2 less than another crab does. Without this,
  "crab with a brown shell" gave hermit crabs.
- **An anemone beside another animal is a place.** "Clownfish in an anemone" is about the fish, and "anemone with a clownfish in it" about the anemone.
- **Shared names.** Where two species share a common name, one is listed as "Round stingray (*Urobatis halleri*)". The search now finds both by
  the plain name, and is less sure of either.

Results, on synthetic scenarios: [BenchmarkResults.md](../Reports/Identification/CC-007I.1/BenchmarkResults.md) and [ConfidenceEvaluation.md](../Reports/Identification/CC-007I.1/ConfidenceEvaluation.md).

## Sea slugs and mantis shrimps (CC-007J)

**The app has none yet.** 40 nudibranchs and 25 mantis shrimps are [staged](../Reports/Identification/CC-007J/ActivationPlan.md), not active. The search understands the words now, so
"nudibranch" ends in "the catalogue has none" as before, and works on the day a set is let in. Nothing is switched by hand.

- **Groups.** A sea slug is a nudibranch, a sap-sucking slug, a headshield slug or a sea hare. "Nudi" is a nudibranch and "slug" any of them. "Sea bunny" and "Spanish dancer" are names of staged species, and are understood once they are in. A mantis shrimp
  is no shrimp, so "shrimp" doesn't bring one up first.
- **Parts of a slug:** horns (rhinophores), the feathery tuft of gills, the soft fingers on the back (cerata), the edge. Each keeps its own colour: orange horns
  are no orange body. The tips are kept apart from the rest. Divers' words mean the same: "feathers on its back", "bunny ears", "frilly skirt".
- **The same word for another animal keeps its meaning.** "Spikes on its back" are cerata on a slug and spines on a fish.
- **Mantis shrimps:** clubs or spears, eyes on stalks, spots on the front arms and the tail, the scales by the feelers. Bright eyes, a burrow or two front arms fit them all, and choose no species.
- **A name after which "like" follows** describes. "Pikachu like slug" is a clue and no name.
- **Few of a group known: be modest.** Where the catalogue holds less than a tenth of a group's species, a match is "good" only with two telling clues of its own (`IdentificationAssessment.isThin`).
  About 2,200 nudibranchs and 455 mantis shrimps have been recorded. A look-alike the app doesn't know is likelier than for fish.

More: [MacroIdentification.md](../Reports/Identification/CC-007J/MacroIdentification.md) and [LookalikeAnalysis.md](../Reports/Identification/CC-007J/LookalikeAnalysis.md).

## What limits it now

Of the 45 development and tuning descriptions still not answered first, 20 fit several species
equally, 10 lack data, 8 are ranked too low, 4 are too vague to answer and 3 are misread
([each case](../Data/Identification/SearchFailures.json)). With the evidence of CC-007A, 1,020 species
still have nothing recorded that a diver could see on the animal
([coverage](../Reports/Identification/TraitCoverage.md)).

Known engine limits, left for a pass of their own: "streamer" doesn't say which fin; "a black ball with
long spines" isn't read as an urchin; "trailing" is misread as a slender body; "white circles" are
read as spots, not rings.

## Adding what is missing

Follow [SPECIES_ENRICHMENT.md](SPECIES_ENRICHMENT.md). In short: research goes into one file per species,
with sources, and is used only after it is checked and listed. A trait enters the **catalogue** only after a
named human accepts it. An illustration is never a source.

## Measure it

```sh
DIVEID_ENGINE_EVAL_REPORT="$PWD/Reports/Identification/EnrichmentEvaluation.json" \
  DIVEID_ENGINE_EVAL_ENGINES=evidence DIVEID_ENGINE_EVAL_STAGES=1 \
  swift test -c release -Xswiftc -enable-testing --filter testCompareEnginesOnDevelopmentDescriptions
```

`DIVEID_ENGINE_EVAL_ENGINES` takes several names, separated by commas: `previous`,
`previous-pool-200`, `previous-all-species`, `evidence`, `evidence-text-50`, `evidence-text-200`,
`evidence-text-traits-200`, `evidence-wording-0.5`, `evidence-records-only` (without the evidence file) and
`evidence-listed-colours` (without the body-colour rule). Keep `BaselineEvaluation.json` and
`EngineEvaluation.json` as they are: the engine before CC-005, and CC-005.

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
