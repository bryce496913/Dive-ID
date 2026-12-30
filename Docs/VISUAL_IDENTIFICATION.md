# Visual identification

**Build a Visual Description** on Home lets a diver identify an animal by tapping what they noticed: the kind of animal, its
shape, colours, markings, size, place and behaviour. Nothing has to be typed. It works offline.

- **Built in CC-007C (2026-12-28).** Tested on Linux. Not yet built in Xcode or tried on an iPhone:
  [the device steps](DEVICE_TESTING.md#l-visual-description) are for the owner.
- It is a third way into the [identification engine](IDENTIFICATION_ENGINE.md), beside a written description and
  [follow-up questions](GUIDED_IDENTIFICATION.md). All three share one ranking, one confidence scale and one set of evidence.

## What the diver sees

1. One screen with nine sections: Animal, Shape, Colours, Markings, Features, Size, Place, Behaviour and Depth. Every section is
   optional and opens in any order.
2. **What you chose** at the top lists every choice. Each can be opened to change it, or removed. **Clear All** can be undone.
3. A bar at the bottom names the closest species so far and holds **View Possible Matches**. It never says how many species fit.
4. The results screen is the usual one, with follow-up questions, Add Details and saving. **Change** returns to the builder with
   everything as it was, including the answers given since.
5. A note in the diver's own words is optional. A written search can also go on in the builder, with **Choose Colours and Markings**.

## Where it is in the code

| Part | File | Does |
|---|---|---|
| The choices | `Core/Identification/VisualDescription.swift` | What was chosen, as a plain value: toggling, removing, summary, saving |
| What they mean | `Core/Identification/VisualTraits.swift` | Every option, the animals it suits, and the observations it stands for |
| The drawings | `Core/Identification/VisualPictograms.swift` | 117 original line drawings as short path texts. No image files |
| The visit | `Core/Models/VisualIdentificationSession.swift` | Choices, note, answers brought back, and the closest species so far |
| Reading | `Core/Identification/ObservationSupplement.swift` | Merges choices with a description, details and answers |
| Screens | `Features/VisualIdentification/` | The builder, its tiles, swatches and summary |

**Choices never become text.** An option holds the same `DiverObservation` values the description reader produces, and the engine
takes them as they are. Tests check that a choice and the word for it give equal observations, for every colour swatch and a sample of the rest.

## What a choice means

| Choice | Counts as |
|---|---|
| Nothing in a section | Nothing. The search never assumes a part was absent |
| **Not sure** | Nothing, and the follow-up questions don't ask about it |
| One animal | That kind. "Fish" includes eels and seahorses. "Eel or snake-like" is a body shape, so sea snakes and pipefishes stay in |
| Several animals | Only what they have in common, such as "shark or ray". Never that it was one of them |
| Two colours on a part | Both were there. **One, not sure which** makes them alternatives, and a record with either fits |
| A colour on the tail, fins, head or legs | A colour of that part, not of the body |
| A marking | A pattern with its direction, and with its colour, place and number if given |
| Fin edges, a mask on the face | A colour on that part, so nothing until a colour is chosen. The screen says so |
| **No obvious markings** | A note. Records can't be trusted to list every marking, so it rules nothing out (D-CC-47) |
| A tail shape | As sure as the follow-up question about it. A straight edge isn't offered (D-CC-46) |
| A size band | An approximate length. A length in cm, m, in or ft is taken as a measurement. Neither rules a species out by itself |
| Place, behaviour, depth | Soft evidence. A record that says nothing never loses by it |

**Changing the animal.** Options that make no sense for the animal are hidden. A choice made before is set aside, not deleted: the summary
lists it as not used, VoiceOver announces it, and it returns when the animal changes back.

**For rays, sharks and invertebrates** (CC-007E) there are more shapes and features, offered only for the animal they belong to: round, diamond and very wide discs, a short tail,
a flap on the tail, a head that sticks out, thorns; two equal back fins or a small second one; see-through, covered in weed, long legs or claws, paddle legs, eyes on stalks,
bumpy skin and an ear-shaped shell. Markings can be on the legs. They mean exactly what the same words mean. No new screen.

**For sea stars, sea anemones and hermit crabs** (CC-007I) there are tiles, parts and features of their own. A tile shows only where
the build's catalogue has such an animal (`VisualTraits.absentAnimals(from:)`): in Debug and Internal since CC-007I.1, not in Release. Until the catalogue has loaded they stay hidden. They use the existing sections, cards and
line drawings. The screen takes one more value, the animals to leave out. A borrowed shell isn't offered as a feature. Of number of arms, shape of arms, tentacles and surface, one choice each.

**For sea slugs and mantis shrimps** (CC-007J) the tiles, parts and features are ready: horns, gill tuft, soft fingers, their tips and the edge; clubs, spears and eyes on stalks;
and seven sizes from under 5 mm to over 20 cm. **They stay hidden** until the build's catalogue has such species. They use the line drawings the builder has always used, and no artwork.

## With a description, answers and details

- **A note or description** is read as before and kept exactly as written. The app never writes one for the diver, so a saved
  visual sighting has an empty description.
- **Said twice counts once.** A choice that the description already gives adds nothing.
- **When they disagree,** the choice is used, the results say so, and no match is shown as more than possible.
- **Follow-up questions** never ask about something chosen. An answer about something the diver then chooses in the builder is dropped, and the rest are kept.
- Every update starts from the choices, text and answers in force, so removing one leaves nothing behind.

## Saving, export and backups

A saved sighting holds the choices beside the description (`refinement.visual`). Exports add a last CSV column, `visual_description`,
and `saved_from` says `visual`. Older files open unchanged, and searches without choices are saved exactly as before.
"Was this right?" isn't offered on these results, because it records a written description's own results.

## How well it works

Synthetic cases only: [the newest figures](../Reports/Identification/CC-007F.md), and [the first report](../Reports/Identification/CC-007C.md) with fourteen worked examples.
In brackets: CC-007D.

| Right species, check cases | Choices only | After up to five questions |
|---|---:|---:|
| **All kinds (48):** first | 22 (21) | 24 (23) |
| In the first three | 32 (32) | 38 (37) |
| In the first ten | 43 (43) | 42 (42) |
| Wrong, shown as good or strong | 0 (0) | 0 (0) |
| **Sharks, rays, invertebrates (30):** first | 14 (10) | 16 (14) |
| In the first three | 25 (24) | 25 (24) |
| In the first ten | 28 (27) | 28 (28) |
| Wrong, shown as good or strong | 2 (1) | **2 (0)** |

## Accessibility

- Every tile and swatch has a visible name, is at least 44 points high, and shows its state with a tick and a border as well as colour.
- VoiceOver reads the name, the size range and "selected". Drawings are hidden from it.
- At accessibility text sizes the grids become fewer columns, then one. The bar's preview shortens to one line.
- Strings are in `AppCopy` or with the option they name, in plain English, ready to be moved to a string catalogue. The app has no translations.

These were built to the design system and read in code. **None has been checked on a device.**

## What limits it

Left out, because the engine or the records can't use them:

| Not offered | Why |
|---|---|
| Width of bands or lines, size of spots | No record says it. The number of stripes or spots is offered instead |
| Transparent bodies | No such colour in the records or the vocabulary |
| Colour of a shell | Read as the body's colour. No separate place for it |
| Following a diver or another fish | No record has it |
| Straight tail edge | The records' word for it can't be trusted (D-CC-46) |
| Corals, sponges, sea slugs | None is in the catalogue. "Something else" says only that it wasn't a fish |

The records decide the rest: many species have few colours and no part colours. [What each question knows](../Reports/Identification/TopicCoverage.md),
and [what to research next](SPECIES_ENRICHMENT.md#what-the-visual-builder-would-gain-from).

## Measure it

Two sets of cases, written before the builder was first run: 75 for development and 54 for checking. No diver made them.
[The protocol](../Data/Evaluation/VisualProtocol.v1.json) froze them. The check set gives totals only, and nobody should read its cases while changing the builder.

```sh
python3 Tools/Identification/visual/make_cases.py --check
```

```sh
DIVEID_VISUAL_REPORT="$PWD/Reports/Identification/VisualEvaluation.json" swift test -c release -Xswiftc -enable-testing \
  --filter VisualIdentificationEvaluationTests
```

`DIVEID_VISUAL_PRINT=1` prints each development case and `DIVEID_VISUAL_PERF=1` the times.
