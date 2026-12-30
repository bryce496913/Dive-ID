# How the app reads sea slugs and mantis shrimps

2026-12-30. **None of this shows in any build yet.** The catalogue has no sea slug and no mantis shrimp, and set 2 is staged. What is written under "with set 2" was seen in tests that add the 65 species in memory. Nothing ran in Xcode or on an iPhone.

## What divers write

Before any code changed, thirteen phrases were tried on the app as it was.

| Phrase | Before | Now, without set 2 | With set 2 |
|---|---|---|---|
| Nudibranch, Nudi, Sea slug, Colourful slug | "The catalogue has none" | The same | The group, no species. Asks for the main colour |
| Sea bunny | Not understood | The same | The sea bunny, sure |
| Spanish dancer | Not understood | The same | The Spanish dancer, sure |
| Sea sheep | Not understood | A sap-sucking slug: none here | The same: none in set 2 |
| Mantis shrimp | "The catalogue has none" | The same | The group, no species. Asks for the main colour |
| Peacock shrimp | Prawns, not sure | The same | The peacock mantis shrimp first, not sure |
| Flying shrimp, Prawn | Prawns, not sure | The same | The same |
| Lobster | Lobsters, not sure | The same | The same |
| Shrimp looking creature | Too little to go on. Asks | The same | The same |

No phrase has an answer of its own in the code. The words lead to groups, parts, colours and markings, and those are compared with each record.

**What the catalogue holds,** of the animals nearest to these:

| | Species | | Species |
|---|---:|---|---:|
| Crabs, lobsters, shrimps, hermit crabs | 167 | Squid, cuttlefish, octopus | 36 |
| of them mantis shrimps | **0** | Clams, scallops, oysters | 45 |
| Snails | 39 | Sea slugs of any kind | **0** |

## Sea slugs

A slug is read by its parts, and each part keeps its own colour.

| Part | What a diver may say |
|---|---|
| Horns (rhinophores) | horns, ears, bunny ears, antennae, feelers |
| Gill tuft (dorids) | feathery tuft, feathers on its back, plume, fluffy gills |
| Soft fingers (cerata) | fingers, spikes or tentacles on its back |
| Edge (mantle) | edge, border, rim, frilly skirt |
| Tips | "orange tipped fingers": the colour of the tips only |
| Also | bumps, spots, rings, a net, lines along or across, see-through, long or broad |

- "White nudibranch with orange horns" is a white animal. The orange doesn't count towards its body.
- The same word means the right thing for another animal: spikes on a fish's back are spines.
- An unnamed animal with such parts is taken for a sea slug, less surely than one that is named.

## Mantis shrimps

| Clue | How it is used |
|---|---|
| Clubs or spears, "boxing gloves", "arms like a praying mantis" | Tells the two kinds apart |
| Spot on the inside of the front arm, and its colour | Often the best clue |
| Colour of legs, tail fan, feelers and their scales | Each kept apart |
| Bands across the body | Tells the zebra-like ones from the rest, and not from each other |
| Eye-like spots on the tail | Tells two or three species |
| Bright eyes, a burrow, two big front arms | Every one has them, so they **choose no species** |

"Shrimp" brings up shrimps first. A mantis shrimp fits the word too, a little less.

## Questions

Nine new ones, asked only where the catalogue has the animal and only when the answer would move the list.

| | |
|---|---|
| Did it have two soft horns on its head? | Yes, like a snail's or a rabbit's ears · No |
| What colour were the horns? | Colours |
| Was anything growing on its back? | One feathery tuft · Lots of soft fingers · Neither |
| Did the edge of its body have another colour? | Colours · No, the same all over |
| Was its body broad or narrow? | Broad or oval · Long and narrow |
| What were its large front arms like? | Rounded, like clubs or boxing gloves · Long and spiny, like spears |
| Were its eyes on stalks? | Yes · No |
| Did its tail have spots? | Yes · No |
| About how long was it? | Four of seven sizes, from "smaller than a grain of rice" to "longer than my hand" |

Every question also has "Not sure", which changes nothing. "No" to horns, stalks, spots or an edge means it wasn't seen, and counts for nothing.

**What they do:** 14 vague starts such as "nudibranch". Right species first, in three and in ten: **2 / 8 / 13 before, 11 / 14 / 14 after.**

## Visual builder

Two tiles, **Sea slug** and **Mantis shrimp**, with the parts above and seven sizes: under 5 mm, 5–10 mm, 1–2, 2–5, 5–10, 10–20 and over 20 cm. They are line drawings of the kind the builder always used, not artwork. **They stay hidden** until a build's catalogue has the animal, and Release hides them for as long as the species are drafts.

## When it may be sure

Fewer than 2 in 100 known nudibranchs are in set 2, and about 5 in 100 mantis shrimps. A diver has probably seen one the app doesn't know. So where the catalogue holds less than a tenth of a group's known species, a good match needs two telling clues of its own. Groups the app knows well are judged as before.

The known numbers come from the OBIS and GBIF species grids: 2,211 nudibranchs, 455 mantis shrimps.

## Not solved

- "Rainbow shrimp" is a name some use for a prawn, *Mierspenaeopsis sculptilis*, and gives that prawn for sure. The name is real, so it was left.
- "A white edge and a feathery tuft" also colours the tuft white. The app shares a colour across "and" in general.
- Words such as "zebra striped creature with two big eyes" name no animal, and find none.
