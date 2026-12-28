# Guided identification

After a description search, the results screen can ask one short question at a time under
**Help narrow it down**. Each answer updates the matches in place. It is optional, works offline
and changes nothing unless the diver answers.

- **Built in CC-007 (2026-12-27),** with more evidence and one more question since CC-007A. Tested on Linux. Not yet built in Xcode or tried on an iPhone
  by an agent: [the device steps](DEVICE_TESTING.md#k-guided-questions) are for the owner.
- It is part of the [identification engine](IDENTIFICATION_ENGINE.md), not a second one. An answer
  is weighed exactly like a clue in the description.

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
| Session | `Core/Models/GuidedIdentificationSession.swift` | One search's answers, limits, results and stopping reason. A plain value, with no clock, task or screen |
| Screen | `IdentificationResultsViewModel.swift`, `GuidedQuestionCard.swift` | Runs the search for an answer, drops late results, shows the card |

**The description is never edited and answers are never added to its text.** Each update starts
again from the description and the answers in force, so changing or removing an answer leaves
nothing behind.

## Choosing the question

For every topic that applies and isn't settled:

> **value = information gain × memorability × diagnostic value × (1 − 0.25 × share needing a second tap)**

1. **Who counts.** The 40 best-fitting species when there are matches, otherwise every species that
   still fits. After "a shark or ray" or "not a fish", only those: thousands of unlikely fishes would
   otherwise still choose the question. Each is weighted by its evidence, `exp((total − best) / 1.5)`.
2. **Information gain** is the expected drop in uncertainty, in bits, from the answers the records
   lead us to expect. Each answer is assumed right 88% of the time at most, less for weaker facts.
3. **Silent records are left out** of the sum. They count neither for nor against, and a question
   needs records covering at least 40% of the weight.
4. **Presence-only traits** (whiskers, long spines, horns, feelers, claws) are recorded only when an animal has them. Their absence
   is a weak sign, and at least 6% must have one before it is asked.
5. **Memorability** is how likely a diver is to have noticed: 1 for the kind of animal, 0.95 for
   colour and shape, 0.45 for the shape of the tail. **Diagnostic value** is how much it says about the
   species and not the moment: 1 for shape and markings, 0.45 for whether it was alone, 0.3 for depth.
   The kind of animal gets 1.5, because it decides which other questions make sense. Both are judgements, set in `RefinementTopic`, not measurements.
6. The best value wins if it is at least 0.09 bits. Ties go by name, so the same search always asks the same thing.

A topic is skipped when the description covers it, denies it or says it wasn't seen; when the diver
already answered it, in the card or in Add Details; and when it makes no sense for the animal. An
octopus is never asked about its tail.

| Kind | Topics |
|---|---|
| What it was | Kind of animal; legs, shell or arms |
| Colour | Body, tail, fins, head; legs or claws, for animals that have them |
| Markings | Kind; stripe direction, number and colour; spot number, colour and place |
| Shape and parts | Body shape, tail shape, nose, whiskers, long spines, head, feelers, claws |
| Size and place | Length, where it was, depth. Units follow the app's setting |
| Behaviour | What it was doing, whether it was alone |

## What an answer means

| Answer | Effect |
|---|---|
| A choice | One observation, trusted a little less than something the diver volunteered: 0.9, less for tail shape and "no clear markings" |
| Something else | First shows the topic's remaining choices. If none fits either, weak evidence (0.6) against everything offered |
| Not sure | Nothing. The matches and their confidence stay exactly the same, and it isn't asked again |
| Skip | Nothing. No answer is recorded |

**When it disagrees with the description:**

- **Same thing twice** counts once. "Grey" and "silver" don't disagree.
- **A contradiction** ("yellow tail", then Black) replaces the described clue. The screen says so, and no match
  shows as more than *possible* (confidence at most 0.6) until it is settled.
- **A correction**, made with **Correct**, settles it and has no such limit.
- **An answer that no longer applies** is kept and not used. Stripe direction does this if the markings change to spots.

Answers never raise confidence by themselves. The [same rules](IDENTIFICATION_ENGINE.md#confidence) apply as for a description.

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

`Reports/Identification/GuidedEvaluation.json` has every step of 80 scripted sessions.

> **Read these numbers with care.** An agent wrote the descriptions, and the answers come from general
> field-guide knowledge of the animal, given by a simulated diver who only errs where the script says so.
> The question settings were chosen while looking at these same sessions. This shows what the questions can
> do with good answers. It doesn't show how real divers will fare.

| Sessions with a known species: 76 | From the description | After the questions |
|---|---:|---:|
| Species first | 13 (17%) | 23 (30%) |
| In the first three | 19 (25%) | 34 (45%) |
| In the first five | 25 (33%) | 47 (62%) |
| In the first ten | 27 (36%) | 57 (75%) |
| Shown as a good or strong match, and wrong | 0 | 0 |

- **4.59 questions** on average (4.72 taps), of at most five. 43 sessions ended higher in the ten shown, 6 lower.
- Stopped because: five answered 54, records say too little 20, "Not sure" three times 2,
  named 2, not in the catalogue 2.
- **These are the figures with the evidence of CC-007A.** [Its report](../Reports/Identification/CC-007A.md#guided-identification) compares them with
  CC-007, says why the targets of 40%, 65% and 80% were not met, and goes through the sessions that got worse.
- What each question can read for the catalogue: [TopicCoverage.md](../Reports/Identification/TopicCoverage.md).

### As measured in CC-007

The rest of this section shows how sessions run. It was measured with the evidence of CC-007 and isn't kept up to date.

The 8 that ended lower in the ten shown:

| Description | Species | Place | The answer that cost most |
|---|---|---|---|
| Blue fish with a yellow tail | Paracanthurus hepatus | 1 → 4 | What markings did it have? Patches or blotches: 1 → 9 |
| red fish with blue dots | Cephalopholis miniata | 1 → 82 | What shape was the end of its tail? Rounded: 1 → 57 |
| little black fish with a white spot | Dascyllus trimaculatus | 4 → 5 | Where were the spots? On its side: 1 → 5 |
| big fish with a bump on its head | Cheilinus undulatus | 3 → 6 | Was it alone? Alone: 4 → 6 |
| a black sausage thing lying on the sand | Holothuria atra | 3 → 4 | What markings did it have? No clear markings: 2 → 3 |
| blue fish with a yellow tail, I couldn't see the head | Paracanthurus hepatus | 7 → 15 | What shape was the end of its tail? Straight across: 6 → 15 |
| blue fish with a yellow tail | Paracanthurus hepatus | 1 → 16 | About how long was it? Shorter than my hand (a scripted mistake): 1 → 6 |
| black fish with white dots | Balistoides conspicillum | 8 → 158 | What shape was its body? Long and slender (a scripted mistake): 8 → 324 |

The true answer isn't in the species' record, or another species' record says it more plainly.

### Twelve sessions

Measured, from the same scripted runs: good, middling and bad ones. *Place* is among all species, counted before any limit on what is shown.

**“black and white fish”** (Dascyllus aruanus). Place 4; too little for a match at the start.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| What shape was its body? | Tall or round from the side | 20 | Black and white snapper | 0.22 |
| What markings did it have? | Stripes or bars | 17 | Honeyhead damsel | 0.25 |
| What colour were the stripes? | Black | 1 | Whitetail dascyllus | 0.35 |
| Which way did the stripes run? | Up and down | 1 | Whitetail dascyllus | 0.40 |
| About how many stripes were there? | Two or three | 1 | Whitetail dascyllus | 0.47 |

Stopped: five questions answered.

**“black fish with white dots”** (Balistoides conspicillum). Place 8; first match at the start: Turkey moray.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| What shape was its body? | Tall or round from the side | 5 | Turkey moray | 0.31 |
| About how long was it? | Hand to forearm length | 1 | Clown triggerfish | 0.38 |
| What colour were its fins? | Not sure | 1 | Clown triggerfish | 0.38 |
| What shape was the end of its tail? | Not sure | 1 | Clown triggerfish | 0.38 |
| What was it doing? | Not sure | 1 | Clown triggerfish | 0.38 |

Stopped: the records say too little for another.

**“small red fish with stripes”** (Centropyge loriculus). Place 35; first match at the start: Fivestripe wrasse.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| What colour were the stripes? | Black | 1 | Flame angel | 0.30 |
| What shape was its body? | Tall or round from the side | 1 | Flame angel | 0.36 |
| Which way did the stripes run? | Up and down | 1 | Flame angel | 0.36 |
| About how many stripes were there? | Four to six | 1 | Flame angel | 0.41 |
| What shape was the end of its tail? | Not sure | 1 | Flame angel | 0.41 |

Stopped: five questions answered.

**“small orange fish”** (Amphiprion ocellaris). Place 28; too little for a match at the start.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| What shape was its body? | Tall or round from the side | 33 | Sea goldie | 0.23 |
| What markings did it have? | Stripes or bars | 25 | Sea goldie | 0.26 |
| What colour were the stripes? | White | 2 | Yellowtail clownfish | 0.35 |
| About how many stripes were there? | Two or three | 4 | Maroon clownfish | 0.43 |
| Which way did the stripes run? | Up and down | 3 | Maroon clownfish | 0.47 |

Stopped: five questions answered.

**“flat animal lying on the sand”** (Bothus lunatus). Place 48; first match at the start: Spotted Eagle Ray.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| Which was it most like? | A fish | 32 | Wide-eyed flounder | 0.39 |
| What was the main colour of its body? | Brown | 26 | Wide-eyed flounder | 0.42 |
| What markings did it have? | Spots | 26 | Wide-eyed flounder | 0.46 |
| What colour were the spots? | Blue or purple | 9 | Bluespotted cornetfish | 0.48 |
| About how long was it? | Hand to forearm length | 3 | Brown ray | 0.39 |

Stopped: five questions answered.

**“A weird creature.”** (Octopus cyanea). Place 1077; too little for a match at the start.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| Which was it most like? | Something with a shell, legs or arms, or a soft body | 92 | none yet | – |
| What did you notice about its body? | Arms or tentacles | 9 | European squid | 0.33 |
| What was the main colour of its body? | Brown | 2 | Common octopus | 0.36 |
| About how long was it? | Hand to forearm length | 4 | Horned octopus | 0.42 |
| What markings did it have? | Not sure | 4 | Horned octopus | 0.42 |

Stopped: five questions answered.

**“A big animal.”** (Mobula birostris). Place 634; too little for a match at the start.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| Which was it most like? | A shark or ray | 106 | none yet | – |
| What was the main colour of its body? | Black | 34 | none yet | – |
| What shape was its body? | Flat, like a pancake | 4 | Spotted Eagle Ray | 0.38 |
| What markings did it have? | Patches or blotches | 8 | Yellownose skate | 0.49 |
| What was its nose like? | Not sure | 8 | Yellownose skate | 0.49 |

Stopped: five questions answered.

**“a green eel”** (Gymnothorax funebris). Place 1; first match at the start: Green moray.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| About how long was it? | Longer than my arm | 1 | Green moray | 0.52 |
| What markings did it have? | No clear markings | 1 | Green moray | 0.52 |
| Where was it? | On the reef | 1 | Green moray | 0.53 |

Stopped: the records say too little for another.

**“a jellyfish”** (Aurelia aurita). Place 2; first match at the start: Purplestriped jelly.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| What was the main colour of its body? | White | 1 | Moon jelly | 0.52 |
| Where was it? | In open water | 1 | Moon jelly | 0.56 |

Stopped: the records say too little for another.

**“Blue fish with a yellow tail”** (Paracanthurus hepatus). Place 1; first match at the start: Palette surgeonfish.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| What shape was its body? | Tall or round from the side | 1 | Palette surgeonfish | 0.39 |
| About how long was it? | Hand to forearm length | 1 | Palette surgeonfish | 0.44 |
| What markings did it have? | Patches or blotches | 9 | Bumpnose trevally | 0.52 |
| What colour were its fins? | Blue or purple | 7 | Bumpnose trevally | 0.54 |
| Was it alone? | In a group | 4 | Bumpnose trevally | 0.57 |

Stopped: five questions answered.

**“weird fish that looked like a rock”** (Synanceia verrucosa). Place 17; too little for a match at the start.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| What was the main colour of its body? | Brown | 5 | none yet | – |
| What shape was its body? | Lumpy, like a rock | 1 | Stonefish | 0.31 |
| What markings did it have? | Patches or blotches | 55 | Broadbarred firefish | 0.39 |
| Where was it? | On the reef | 47 | Broadbarred firefish | 0.41 |
| Was there anything on its head? | Not sure | 47 | Broadbarred firefish | 0.41 |

Stopped: five questions answered.

**“blue fish”** (Paracanthurus hepatus). Place 43; too little for a match at the start.

| Question | Answer | Place | First match | Confidence |
|---|---|---:|---|---:|
| What shape was its body? | Not sure | 43 | none yet | – |
| About how long was it? | Not sure | 43 | none yet | – |
| What markings did it have? | Not sure | 43 | none yet | – |

Stopped: “Not sure” three times.

### Speed

From an answer to the new list and the next question: median 39 ms, 95% within 80 ms, longest 134 ms, on a 4-core Linux
machine in Release. **Not an iPhone:** the device steps ask for that. No second index is built.

## What limits it

- **Records.** Tail, fin and head colours, stripe direction and counts are missing for many species, so
  the best question often can't be asked, and a species whose record is silent falls behind one whose record matches.
- **Records that differ from the animal.** Some list every colour of every life stage, or a shape a diver
  wouldn't choose. A true answer can then count against the right species.
- **Invertebrates.** Few have colours, shapes or markings recorded. After "not a fish" the questions run out early.
- **Memory.** One wrong answer can push the right species out of the first ten. That is why answers are easy to change.
- The memorability and diagnostic values are judgement. Real divers' answers would show which questions they can answer.

[The research queue](SPECIES_ENRICHMENT.md) lists the species where better records would help most.

## Measure it

```sh
DIVEID_GUIDED_REPORT="$PWD/Reports/Identification/GuidedEvaluation.json" \
  swift test -c release -Xswiftc -enable-testing --filter GuidedIdentificationEvaluationTests
```

Set `DIVEID_GUIDED_PRINT=1` to print each session. The scenarios are in
`DiveIDTests/Fixtures/GuidedScenarios.v1.json`. In Debug and Internal builds, **Identification diagnostics** at the
bottom of the results shows every question considered, its value, the answers and what each changed.
