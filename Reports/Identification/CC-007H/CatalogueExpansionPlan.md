# Plan for the animals the catalogue lacks

Prepared in CC-007H for [D-CC-60](../../../coordination/DECISIONS.md), your decision that these get a pass of their own.
**Nothing was added:** no record, no image request, no export change. It extends the [count of what is missing](../CC-007F/MissingGroups.md), which has the first species by name and what SeaLifeBase holds for each group.

## In short

- 4,798 species today, **310 of them invertebrates**, chosen for fisheries and not for divers.
- Proposed: **about 340 species in six groups first**, then about 105 in four more.
- **Names, places and depths can be imported. Looks can't:** of 127 species found in SeaLifeBase, 12 had a description of looks. Research comes before import, or the new records would crowd search results without being findable.
- The search, record format and storage are ready. Two groups need new categories, and four need new questions.

## Groups

Priority: 1 first. "Where" is where divers meet them most.

| Group | Now | Proposed | Priority | Where | Why this place in the order |
|---|---:|---:|---|---|---|
| Sea anemones | 0 | 40 | **1** | Indo-Pacific, Caribbean, north-east Atlantic | Few, and the ten hosts of anemonefishes are asked for constantly |
| Sea stars | 0 | 80 | **1** | Everywhere | Easy to see, plain differences, no lookalike in the catalogue |
| Hermit crabs | 0 | 35 | **1** | Indo-Pacific, Caribbean, north-east Atlantic | Leg and claw colours already work in the search |
| Mantis shrimps | 0 | 25 | **2** | Indo-Pacific, Caribbean | Small group, sought after |
| Nudibranchs | 0 | 120 | **2** | Indo-Pacific first, then Mediterranean | Most wanted, most work. In lots of 40 |
| Other sea slugs | 0 | 40 | **3** | Indo-Pacific, Caribbean | After nudibranchs, with the same questions |
| Other echinoderms: brittle stars, feather stars, long-spined urchins | 7 urchins, 37 sea cucumbers | 40 | **3** | Everywhere | *Diadema* first: three evaluation searches ask for it. Feather stars often can't be named from a photo |
| Marine worms | 6 | 20 | **3** | Everywhere | Christmas tree worm, feather duster worms, fireworms, flatworms. Flatworms are taken for nudibranchs |
| Cleaner and boxer shrimps, cowries, cones, giant clams, blue-ringed octopuses | A few | 35 | **3** | Indo-Pacific, Caribbean | Small gaps in groups that work already |
| Sharks and rays still missing: round stingrays, horn sharks, wobbegongs, sand tiger | 154 sharks and rays | 10 | **1** | Eastern Pacific, Australia, Caribbean | Safety: a missing ray makes a wrong one look likely |

Corals, gorgonians, sponges and hydroids are left out on purpose: many need a sample to be named.

## What each group needs

| Group | Traits and words the app has | New traits and words | New follow-up question | Visual builder | Illustration |
|---|---|---|---|---|---|
| Sea anemones | Colour | Tentacle tips (bulb, point, bead); long tentacles or carpet; colour of the column; its guests | "What were the tips like?" "Who lived in it?" | **A new animal**, tips as drawings | One open view from the side and above. Variable colours: name one form |
| Sea stars | Colour, bumps, spines | Number of arms; long, short or no arms ("cushion") | "How many arms?" "How long?" | **A new animal**, arms as drawings | From above. Simple |
| Hermit crabs | Colour of legs, claws, eyes | Larger claw left or right; hairy legs; anemones on the shell | "Which claw was bigger?" | A form of crab | With a plain shell, said to be only an example |
| Mantis shrimps | Colour, stalked eyes, burrows | Clubs or spears; spot or paddle on the tail | "Did you see its front claws?" | A form of crustacean | From the side, claws folded |
| Nudibranchs, other slugs | Body, edge and spot colours, bumpy skin, frilly edge | Gill plume or finger-like growths; colour of gills and horns; edge of the mantle as a part | "Tuft or fingers on its back?" "What colour were the horns?" | A form of mollusc, parts for gills and horns | From above at an angle. Expect many holds: colours vary |
| Brittle and feather stars | Colour | Thin or feathery arms, banding | Same arms question | With sea stars | From above |
| Marine worms | Colour, body shape | Tube with a crown; bristles; flat and frilly | "In a tube, or crawling?" | A form of worm | Crown open |
| Shrimps, cowries, cones, clams, octopuses | Bands, feelers, shell shape, rings | Mantle over a shell (cowries) | None | As it is | As for their groups |
| Sharks and rays | All | None | None | As it is | As it is |

## Sources

| Need | Source | State |
|---|---|---|
| Names, places, depth, size | SeaLifeBase (pinned copy), FishBase for sharks and rays; WoRMS for current names | Ready. 13 of 140 names tried need settling first |
| Looks | Pages read one by one: FAO guides, museums, Marine Life Information Network, Sea Slug Forum, Roy's List of Stomatopods | **The main work.** Some sites aren't reachable from the cloud session and would need your permission or your Mac |
| Photos to compare with | iNaturalist, openly licensed | Existing tool |
| Approval of each record | **You**, in batches as before | About 340, then 105 |

Facts are written in our own words, with their page. Search excerpts are only leads ([rules](../../../Docs/SPECIES_ENRICHMENT.md#search-excerpts-are-leads)).

## What stands in the way in the app

| Limit | What it takes |
|---|---|
| Sea star and sea anemone aren't categories | Add them to `CatalogueVocabulary`, the field guide, group questions, the visual builder and its drawings. **An older app refuses a pack with an unknown category**, so app and pack ship together, as now |
| Questions about arms, tips, gills | New topics in the question service, each tested to be asked only for its own group |
| "Not in the catalogue" rules | Today "sea star" and "nudibranch" are recognised as missing, and tests hold that. Those tests change group by group, never all at once |
| Evaluation | New development scenarios for each group **before** its records go in. The protected sets stay closed |
| Regions | Taken from the areas on record, as now |
| Time and space | About 3 KB a record: 445 make about 1.5 MB. The search compares every species, so about 9% longer (30 ms becomes about 33) |
| Picture requests | Only after you approve the records, from the usual export |

## Suggested passes

1. Categories, questions and builder for sea stars and anemones, with tests; research and records for anemones, sea stars, hermit crabs, sharks and rays (165).
2. Mantis shrimps and the first 40 nudibranchs, with gill and horn questions (65).
3. Nudibranchs, the other 80, and other sea slugs (120).
4. Other echinoderms, worms and the small gaps (95).

**Before the first one, you decide:** the size (445, or only pass 1), and whether agents may read the slug sites.
