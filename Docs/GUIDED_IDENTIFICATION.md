# Guided identification

After a description search, the results screen can ask one short question at a time under
**Help narrow it down**. Each answer updates the matches in place. It is optional, works offline
and changes nothing unless the diver answers.

- **Built in CC-007 (2026-12-27).** More evidence since CC-007A. Since CC-007B (2026-12-28) questions are chosen, and answers
  weighed, with what the records *don't* say in mind. Tested on Linux. Not yet built in Xcode or tried on an iPhone
  by an agent: [the device steps](DEVICE_TESTING.md#k-guided-questions) are for the owner.
- It is part of the [identification engine](IDENTIFICATION_ENGINE.md), not a second one. An answer is read like a clue in
  the description, and then [compared with the other likely species](#how-an-answer-is-weighed).

## What the diver sees

1. The matches appear first, as before. If the description is too thin for a match, the question
   appears with that message.
2. The question card sits directly above the matches. It has 2 to 4 answers in a fixed order,
   **Something else** where the list isn't complete, and **Not sure**.
3. **Skip** puts the questions away and keeps the matches. They can be picked up again.
4. The card lists the answers given. Each can be changed or removed, and one button returns to the
   first matches. **What I described** also lets the diver correct something they wrote.
5. Any match can be opened at any time. Coming back shows the same answers and matches.

A species found by its name gets no question. Neither do photo searches, the field guide or saved records.

## Where it is in the code

| Part | File | Does |
|---|---|---|
| Topics | `Core/Identification/RefinementTopic.swift` | The 27 things that can be asked, their wording, answers and the observation each answer stands for |
| Choosing | `Core/Identification/IdentificationRefinementService.swift` | Scores every topic for the species still in the running and picks one, or says why not |
| Reading | `Core/Identification/ObservationSupplement.swift` | Merges answers and added details with the description's own observations. Finds conflicts |
| Weighing | `Core/Identification/AnswerWeighing.swift` | Decides what each answer counts for, compared with the species that still fit |
| Session | `Core/Models/GuidedIdentificationSession.swift` | One search's answers, limits, results and stopping reason. A plain value, with no clock, task or screen |
| Screen | `IdentificationResultsViewModel.swift`, `GuidedQuestionCard.swift` | Runs the search for an answer, drops late results, shows the card |

**The description is never edited and answers are never added to its text.** Each update starts
again from the description and the answers in force, so changing or removing an answer leaves
nothing behind.

## Choosing the question

For every topic that applies and isn't settled:

> **value = (½ information gain + ½ change among the first three) × (1 − 0.6 × repetition) × memorability × diagnostic value × (1 − 0.25 × share needing a second tap)**

1. **Who counts.** The 40 best-fitting species when there are matches, otherwise every species that
   still fits. After "a shark or ray" or "not a fish", only those: thousands of unlikely fishes would
   otherwise still choose the question. Each is weighted by its evidence, `exp((total − best) / 1.5)`. The weights compare
   questions. They are not probabilities, and are never shown.
2. **Information gain** is the expected drop in uncertainty, in bits, from the answers the records lead us to expect.
3. **Change among the first three** is how much more weight the first three are expected to hold after the answer, times four.
   Information gain alone also likes questions that sort out species far behind.
4. **Coverage is by weight.** Silent records give no answer, so a question few likely species can answer is worth little by itself. It
   needs records holding at least 40% of the weight. A trait rare in the catalogue is still asked about when the leaders have it on record.
5. **Presence-only traits** (whiskers, long spines, horns, feelers, claws) are recorded only when an animal has them. Their absence
   is a weak sign, and at least 6% must have one before it is asked.
6. **Trust.** A record is trusted as far as records on that topic agreed with field guides for 135 species: 0.9 for stripe direction, 0.6 for
   the number of stripes, 0.2 for long spines (`RefinementTopic.agreement`). A tail recorded as "truncate" is
   [set aside](../coordination/DECISIONS.md) (D-CC-46): it counts as no record, for questions and for answers.
   **After "not sure"** about one detail of a shark or ray, its other details are worth half (since CC-007E).
   **The colour of the fins** needs records holding 80% (since CC-007D). Few records have it, half the divers aren't sure, and asked more freely it hurt
   more often than it helped. **Tips or edges in another colour** are asked about on their own: divers do notice black fin tips.
7. **Repetition** is the share of the likely species whose tail, fins or head have the colour of the body.
8. **Memorability** is how likely a diver is to have noticed: 1 for the kind of animal, 0.95 for
   colour and shape, 0.45 for the shape of the tail. **Diagnostic value** is how much it says about the
   species and not the moment: 1 for shape and markings, 0.45 for whether it was alone, 0.3 for depth.
   The kind of animal gets 1.5, because it decides which other questions make sense. Both are judgements, set in `RefinementTopic`, not measurements.
9. The best value wins if it is at least 0.09. Ties go by name, so the same search always asks the same thing.

A topic is skipped when the description covers it, denies it or says it wasn't seen; when the diver
already answered it, in the card or in Add Details; and when it makes no sense for the animal. An
octopus is never asked about its tail, nor a stingray whether it was flat: the name gives it.
Since CC-007E the questions for rays, sharks, crustaceans, shells and soft-bodied animals are asked only once the diver has said it was one of those.

| Kind | Topics |
|---|---|
| What it was | Kind of animal; legs, shell or arms |
| Colour | Body, tail, fins, head; tips and edges of the fins; legs or claws, for animals that have them |
| Markings | Kind; stripe direction, number and colour; spot number, colour and place |
| Shape and parts | Body shape, tail shape, nose, whiskers, long spines, head, feelers, claws |
| Size and place | Length, where it was, depth. Units follow the app's setting |
| Behaviour | What it was doing, whether it was alone |
| Rays (CC-007E) | Shape from above, tail length, tail markings, width from wing tip to wing tip, thorns |
| Sharks (CC-007E) | Size of the second back fin, tip of the first back fin, tip or edge of the tail |
| Crustaceans, shells and soft bodies (CC-007E) | Bands on the legs, see-through or not, kind of shell, smooth or bumpy skin |

## What an answer means

| Answer | Effect |
|---|---|
| A choice | One observation, trusted a little less than something the diver volunteered: 0.9, less for tail shape |
| No clear markings, No long spines | Kept and shown, and count for nothing. Species that field guides call plain have stripes on record as often as any other (55% against 50%), and records call any firm fin "spines" |
| Something else | First shows the topic's remaining choices. If none fits either, weak evidence (0.6) against everything offered |
| Not sure | Nothing. The matches and their confidence stay exactly the same, and it isn't asked again |
| Skip | Nothing. No answer is recorded |

### How an answer is weighed

The [engine's evidence](IDENTIFICATION_ENGINE.md) says what an answer would count for if it stood in the description. Then:

1. **Compared with the likely species.** What the answer does on average for the likely species whose records say something is taken
   off. If they are all tall, "tall" sets none of them apart, and a species whose shape isn't recorded keeps its place.
2. **A silent record** neither gains nor loses. One that gained on its juvenile's colours, or on a colour of no stated part, wasn't silent, and is
   compared like the rest (CC-007D). Before, "yellow tail" gave a blue fish with a yellow juvenile more than a yellow fish.
3. **A record that gives the very answer given** is never put down by it.
4. **A tail recorded as "truncate"** neither gains nor loses by an answer about the tail, unless another source gives its shape
   (CC-007H; before, it could gain 0.3). The record itself isn't changed.
5. **One answer** counts for at most +1.6 and −1.2, so later answers can make a mistake good. This rarely bites.
6. **The text score** of all species is compared once there are answers. With only the best 50, two equal species were
   half a point apart for being 50th and 51st.

Where this raises a species, it changes the order and never the confidence. Where it lowers one, it lowers both. No species is ever removed: any of them can
come back. Every update starts from the description, so the order of changes doesn't matter. A **correction** counts as if it had been written that way, without these rules.

**When it disagrees with the description:**

- **Same thing twice** counts once. "Grey" and "silver" don't disagree.
- **A contradiction** ("yellow tail", then Black) replaces the described clue. The screen says so, and no match
  shows as more than *possible* (confidence at most 0.6) until it is settled.
- **A correction**, made with **Correct**, settles it and has no such limit.
- **An answer that no longer applies** is kept and not used. Stripe direction does this if the markings change to spots.

Answers never raise confidence by themselves. The [same rules](IDENTIFICATION_ENGINE.md#confidence) apply as for a description.

### With a visual description

[Choices](VISUAL_IDENTIFICATION.md) count as described, so their questions aren't asked: any choice settles its own section's question,
and **Not sure** there settles it too. Changing a choice in the builder drops an answer about the same thing and keeps the others.

## When it stops

| Reason | The diver can go on |
|---|---|
| The description names a species, or an animal the catalogue doesn't have | No |
| One match is well ahead: confidence 0.85, or 0.65 with a clear lead | Yes |
| The likely species don't differ in anything a diver could tell | No |
| Their records don't say enough | No |
| Five questions answered | Yes |
| "Not sure" three times running | Yes |
| Skipped | Yes |

The screen gives the reason in one line. It never says the animal has been identified.

## Add Details, and saving

- **Add Details** stays. Both feed one reading, so neither asks what the other knows. A detail replaces a
  question's answer about the same thing. It still opens a new results screen, and takes the answers along.
- **Saved identifications** keep the answers beside the original description (`refinement.guided`), and so do exports and
  backups. Files saved before CC-007 open unchanged, and a search without answers is saved exactly as before.
- **"Was this right?"** is hidden once a question is answered, because it records the description's own results.
- Nothing is sent anywhere. The session is dropped with its search.

## How well it works

> **Read these numbers with care.** An agent wrote the descriptions, and the answers come from general
> field-guide knowledge of the animal, given by a simulated diver who only errs where the script says so.
> This compares methods. It doesn't show how real divers will fare.

The first 80 sessions, 76 with a known species, are the ones every pass has been measured on. The other sets are new since CC-007B.
In the `check` sets only totals were ever read.

| | Description only | CC-007E | Now |
|---|---:|---:|---:|
| **First 80:** species first | 14 (18%) | 34 (45%) | 34 (45%) |
| … in the first three | 25 (33%) | 51 (67%) | 51 (67%) |
| … in the first five | 27 (36%) | 59 (78%) | 60 (79%) |
| … in the first ten | 34 (45%) | 65 (86%) | 65 (86%) |
| … wrong, and shown as a good or strong match | 0 | 0 | 0 |
| **Development**, 131: first / first three / first ten | 32 / 61 / 90 | 60 / 88 / 109 | 61 / 88 / 109 |
| **Check**, 118: first / first three / first ten | 37 / 59 / 75 | 46 / 73 / 90 | 45 / 71 / 90 |
| … wrong, and shown as a good or strong match | 1 | 3 | **1** |
| **Sharks, rays, invertebrates**, 103 | 48 / 73 / 88 | 57 / 89 / 98 | 56 / 89 / 98 |
| … wrong, and shown as a good or strong match | 0 | 1 | 1 |
| **The same animals, check**, 77 | 26 / 42 / 56 | 31 / 48 / 63 | 30 / 50 / 63 |
| … wrong, and shown as a good or strong match | 2 | 4 | 4 |

- **The goals of 40% first, 65% in the first three and 80% in the first ten are met,** on sessions this engine was developed against. The check set is at 38%, 60% and 76%.
- **4.6 questions** on average on the first 80, of at most five. 47 sessions ended higher in the ten shown, 3 lower.
- Full comparison: [GuidedComparison.md](../Reports/Identification/CC-007F/GuidedComparison.md). What each question is worth:
  [QuestionEffectiveness.md](../Reports/Identification/CC-007F/QuestionEffectiveness.md). Every session that got worse:
  [GuidedRegressions.md](../Reports/Identification/CC-007F/GuidedRegressions.md). Reasons and what was tried: [CC-007F.md](../Reports/Identification/CC-007F.md).
  The same reports for [CC-007B](../Reports/Identification/CC-007B.md), [CC-007D](../Reports/Identification/CC-007D.md) and [CC-007E](../Reports/Identification/CC-007E.md) are kept.

### Speed

From an answer to the new list and the next question: median 65 ms, 95% within 108 ms, longest 148 ms (62, 107 and 130 for CC-007E, measured in
the same hour), on a 4-core Linux
machine in Release. **Not an iPhone:** the device steps ask for that. No second index is built.

## Questions about sea stars, sea anemones and hermit crabs (CC-007I)

| Animal | Questions |
|---|---|
| Something with arms | What did it look like? A star, a flower fixed to one place, a jellyfish, or something else |
| Sea star | How many arms? What were they like? What was its surface like? |
| Sea anemone | What were its tentacles like? Their tips? Was anything living in it? |
| Something with legs or claws | Was it living inside a snail's shell? |
| Hermit crab | Was one claw much bigger? Were its legs or claws hairy? |

They compete with every other question by the same value, and are weighed up only when the catalogue has such an animal
(`RefinementTopic.isAbout`). Since CC-007I.1 Debug and Internal have them and ask. **Release has no such species and never asks.**
"No fish in it" only means that none was seen, so it counts for nothing. Claws "about the same" are something seen, so that answer does count. [What each question did](../Reports/Identification/CC-007I.1/BenchmarkResults.md). For new sharks and rays the existing questions are enough:
nose, spots, back fins, shape of the disc, length and markings of the tail.

## Questions about sea slugs and mantis shrimps (CC-007J)

| Animal | Questions |
|---|---|
| No kind of animal named yet | Did it have two soft horns on its head? |
| Sea slug | What colour were the horns? Was anything growing on its back? Did the edge have another colour? Was its body broad or narrow? |
| Mantis shrimp | What were its large front arms like? Did its tail have spots? |
| A shrimp or lobster | Were its eyes on stalks? |
| Both | About how long was it? Seven small sizes, of which the four most telling are shown |

**None is asked yet in any build:** the catalogue has neither animal until set 2 is let in. "No" to horns, spots, stalks or an edge only means that none was seen, so it counts for nothing.
[What they do](../Reports/Identification/CC-007J/BenchmarkResults.md)

## What limits it

- **Records.** Tail, fin and head colours, stripe direction and counts are missing for many species, so
  the best question often can't be asked, and a species whose record matches still passes one whose record is silent.
- **Records that differ from the animal.** Some list every colour of every life stage, or a shape a diver
  wouldn't choose. A true answer can then count against the right species.
- **Invertebrates.** 51 of 133 crustaceans have nothing visible on record. For octopuses and squids questions don't help yet.
- **Fin colour** is on record for a quarter of the fishes, so it is rarely asked.
- **Memory.** One wrong answer can push the right species out of the first ten. That is why answers are easy to change.
- The memorability and diagnostic values are judgement. Real divers' answers would show which questions they can answer.

[The research queue](SPECIES_ENRICHMENT.md) lists the species where better records would help most.

## Measure it

Compare the current method with an earlier one. Policies choose the questions; the ranking is always the current one. They are `CC-007A`, `CC-007B`, the steps between, or your own such as `"trial:ahead=0"`.
Leave the `check` suites for the end of a pass ([protocol](../Data/Evaluation/GuidedProtocol.v2.json)).

```sh
DIVEID_GUIDED_COMPARE="$PWD/comparison.json" DIVEID_GUIDED_SUITES=known,development DIVEID_GUIDED_POLICIES=CC-007A,CC-007B \
  swift test -c release -Xswiftc -enable-testing --filter GuidedPolicyComparisonTests
```

```sh
python3 Tools/Identification/guided/report.py comparison.json --before CC-007A --after CC-007B --out /tmp
```

The standing report on the first 80 sessions:

```sh
DIVEID_GUIDED_REPORT="$PWD/Reports/Identification/GuidedEvaluation.json" \
  swift test -c release -Xswiftc -enable-testing --filter GuidedIdentificationEvaluationTests
```

Set `DIVEID_GUIDED_PRINT=1` to print each session. The scenarios are in
`DiveIDTests/Fixtures/GuidedScenarios.v1.json`. In Debug and Internal builds, **Identification diagnostics** at the
bottom of the results shows every question considered, why it was chosen or passed over, how much of the likely weight has an answer on record,
and what each answer changed.
