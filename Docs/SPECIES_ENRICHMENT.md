# Species evidence for the search

How Dive ID learns more about what each species looks like, from sources, without changing a
species record. Written for whoever adds evidence next, including Codex.

- **The records stay as approved.** Evidence is kept beside them, and only the description
  search reads it. Species pages don't show it.
- **Every statement keeps its source,** down to the characters of text it was read from.
- **No person has reviewed the evidence species by species.** An automatic reader made most of
  it. [How often it is wrong](#how-good-it-is) was sampled, not proven.
- **To switch it off,** remove `Enrichment.json` from the app. The search then uses the records
  alone, exactly as before.

## Where things are

| File | What it is |
|---|---|
| `Data/GlobalMarine/Expansion1/Observations.jsonl` | The same for the species staged in CC-007I. Read only once the owner lets them in ([how](../Tools/Expansion/README.md)). `Expansion2` holds those of CC-007J, not let in yet |
| `Data/Identification/Enrichment/SourceObservations.jsonl` | What FishBase and SeaLifeBase say, one line per species |
| `…/ArticleObservations.jsonl` | What English Wikipedia says |
| `…/KeyObservations.jsonl`, `IdentificationKeys.json` | What FishBase's identification keys say on the way to the species, and the title of each key |
| `…/TranslatedObservations.jsonl` | What German, French, Spanish and Italian Wikipedia say |
| `…/PhotoObservations.jsonl`, from `Data/Identification/PhotoReadings.txt` | Colours an agent read from one licensed photograph of a species ([rules](#colours-read-from-photographs)) |
| `…/Languages.json` | In how many Wikipedias a species has an article: how widely it is known, never how it looks |
| `Data/Identification/Research/<speciesID>.json` | Traits researched by hand, by Claude Code or Codex |
| `…/IntegratedResearch.json` | Which research files the search may use |
| `Data/Identification/Verification/ExcerptVerification.jsonl`, `Policy.json` | What came of every fact first seen in a search excerpt, and what the app may do with unconfirmed ones ([rules](#search-excerpts-are-leads)) |
| `…/Register.jsonl` | One line per species: read or not, what was filled, missing or disputed |
| `…/Distinctions.jsonl` | What tells look-alikes of one genus apart, and the pairs in `Data/Identification/ConfusedPairs.txt`. The app doesn't read it. [As a page](../Reports/Identification/LookAlikes.md) |
| `Data/Identification/ColorResearchQueue.json` | Whose colours to research next. [What is known now](../Reports/Identification/ColorCoverage.md) |
| `DiveID/Resources/IdentificationPacks/Global/Enrichment.json` | What the app reads. **Generated; never edit it** |

## The steps

```
FishBase and SeaLifeBase ─┐
English Wikipedia ────────┤
Identification keys ──────┼─► observations ─► checks ─► disputes set aside ─► Enrichment.json ─► search
Four more Wikipedias ─────┤
One photograph each ──────┤
Hand research, once listed┘
```

One observation is one statement: a colour, marking, feature, shape, habitat or behaviour, the
**part** it is on, the **form** it belongs to, and its evidence. "Caudal fin with a black spot"
becomes *a black spot on the tail*, never *a black tail*.

**Keys and the four other Wikipedias only fill gaps or confirm.** Both are easier to misread, so the search ignores
one of their statements, and the register lists it under `setAside`, when it

- contradicts the record or a plain description,
- says only that there are spots or stripes, with no colour, place, direction or number, or
- adds another kind of marking to a species whose usual markings are already described with their colours.

**The shape of the tail** is used only where the record has none, all sources agree and the text means the fin's outline,
not its lobes or a spot on it. It doesn't count towards completeness: most fishes share one of five shapes.

**Crabs, snails and octopuses** have parts of their own: `claws`, `legs`, `antennae`, `arms`, `mantleEdge`. A crustacean's
abdomen is stored as `tail`, which is what divers call it.

### Colours read from photographs

Written descriptions rarely give the colour of a tail or a fin. The archive holds one licensed photograph for 3,926 species, whose species
the owner checked one by one. In CC-007D an agent looked at 941 of them, chosen among the best known species, and wrote down the colours it saw.

- **The name was hidden** while looking, so that the reading is of the picture and not of memory.
- **A photograph only fills a gap.** Where any text speaks of the same part, the text is used and the register notes whether the photograph agrees.
- **Water adds blue.** In a photograph with a strong blue or green cast, those colours are left out.
- **One photograph is one animal.** Where the sexes or phases differ and the photograph doesn't show which it is, it isn't used. A tail or fin
  known only this way is listed as *uncertain* in the [coverage report](../Reports/Identification/ColorCoverage.md).
- Every reading has `confidence: medium` and `review: unreviewed`. **Nobody has checked them.** Where a text could be compared, bodies agreed in about
  88% and tails in 91%.
- Only wild animals photographed by divers. No aquarium breeds, and never a Codex illustration.

To add more, write lines in `PhotoReadings.txt` in the format at its top, then `enrich.py photos --date YYYY-MM-DD` and `enrich.py build`.

### Sharks, rays and invertebrates (CC-007E)

A word can mean another thing in another animal: a ray's "short tail", a sea cucumber's "tubercles". `FEATURES_OF` in `describe.py` lists the animals each of these
belongs to, and a reading outside them is dropped. A white belly is kept as the belly's colour and never as the back's.

A research file names **one source per trait**: the page or excerpt it was seen in. Traits from the stored Wikipedia articles also give the characters they were read from.
A page that could only be seen as a search excerpt gives a *low* confidence fact, which stays in the research file and out of the app until someone reads the page. Of 28 such facts
checked against their page, 8 weren't there as written. CC-007F then checked all of them, CC-007E's 114 and the 510 older ones: [next section](#search-excerpts-are-leads).

[`group_audit.py`](../Tools/Identification/group_audit.py) counts what each animal group has on record and which similar species it tells apart:
[the audit](../Reports/Identification/CC-007E/GroupAudit.md), [rays pair by pair](../Reports/Identification/CC-007E/RayDifferences.md).

### Search excerpts are leads

A search engine's excerpt can join two sentences, drop a "not", or come from the page of another species. It tells you which page to read. It is no evidence.

A fact seen only in an excerpt goes into a research file as `low`, its source saying "read as a search excerpt", and stays out of the app. Then someone reads a page, and adds a row to
[the register](../Data/Identification/Verification/ExcerptVerification.jsonl):

| Outcome | Means | In the app |
|---|---|---|
| `SOURCE_CONFIRMED` | The page itself was read and says it. If another source differs, `note` says how | Yes |
| `INDEPENDENTLY_CORROBORATED` | Another source that was read says it | Yes |
| `PARTIALLY_SUPPORTED` | Part of it holds. `corrected` says which | The corrected fact |
| `INCORRECT_EXTRACTION`, `WRONG_SPECIES`, `WRONG_VARIANT` | It says something else, or it is about another animal or form | No, or the corrected fact |
| `CONFLICTING_EVIDENCE` | What was read contradicts it, and its own page couldn't be read or doesn't settle it | No |
| `SOURCE_UNAVAILABLE`, `INSUFFICIENT_EVIDENCE`, `PENDING_HUMAN_REVIEW` | Nobody could settle it | Only if the app used it before CC-007F, and then as supporting evidence |

- A row names the fact, the page or source that was read, how, and when. It belongs to exactly those words: change the fact and it needs a new row.
- **An agent's check is not a person's review.** `humanReview` takes a named person and nothing else; no row has one yet.
- **Supporting** means: helps to order species, never makes a match good or strong, and gives way to anything that was read. In `Enrichment.json` such facts are listed under `u`.
- `Policy.json` decides about the unconfirmed ones: `supporting`, or `excluded`. Change the word, then `enrich.py build`. **It is `excluded` since CC-007H, by the owner's decision ([D-CC-62](../coordination/DECISIONS.md)):** the 31 statements for 22 species stay in the register and are in no build.

```sh
python3 Tools/Identification/verification.py status
```

```sh
python3 Tools/Identification/verification.py queue
```

`queue` lists what to read next, the sites with most first. Where every observation comes from: `evidence_audit.py --out FOLDER`.

**What is refused when evidence comes in** (`enrich.py validate`): no source, or one nobody could find; the same source twice; an address or article about another catalogue species;
a fact for a form the source doesn't mean; an excerpt fact without a row, or dated after CC-007F and not `low`; an excerpt confirmed by an excerpt; an approval without a person's name.

### How the parts of a colour are kept

One statement holds the colour, the part, whether it is only an edge, the marking it belongs to, the form and the source. What the colour *is* to the
animal follows from that, so it isn't stored twice: `body` with one colour is dominant, with several secondary; `tail`, `fins` and their edges speak
for themselves; `listed` is a colour of no stated part, and counts for less. No share of the body in percent is recorded, because no source gives one.

## What each status means

| Status | Meaning | Does the search use it? |
|---|---|---|
| `coded` | FishBase's own fields, such as "vertical stripes" | Yes |
| `stated` | Read from a sentence of a source | Yes |
| `researched` | Found by hand, medium or high confidence, no conflict, file listed | Yes, and it settles a dispute |
| Awaiting | A research file nobody has listed yet | No |
| Low confidence, or a conflict noted | Kept in the research file | No |
| Disputed | Two statements about one part have nothing in common | Not for that part. For the body, both colours count as possible and neither as the main one |
| Superseded | The record's phrase contradicts its own source ("Black tail." from "black spot on tail") | The phrase is ignored in search. The record is unchanged |
| Unknown | No source read says | Neither for nor against |

## What the reader refuses to do

- Guess a direction. "Five bands" has no direction until a source says "vertical".
- Mix forms. A juvenile's colour never joins an adult's pattern.
- Turn an edge into a whole fin, or a spot into a coloured part.
- Use statements about preserved specimens, other species, some individuals only, or breeding,
  night and mood colours. The register counts what was left out for each species.
- Take a place or a habit from a sentence that denies it ("absent from seagrass"), says it of others ("feeds on schooling fishes"), or is about eggs, larvae or trade ("sand paper").
- Read an illustration. Nothing made by an artist or a generator is ever a source.

## Commands

```sh
python3 Tools/Identification/enrich.py status --family Labridae
```

```sh
python3 Tools/Identification/enrich.py show "Zanclus cornutus"
```

```sh
python3 Tools/Identification/enrich.py validate --all
```

`status`, `mine`, `articles`, `keys` and `translated` take `--species`, `--family`, `--group`, `--missing TRAIT`,
`--batch` and `--limit`. Reading skips species that are done, so a stopped run carries on.

| To | Run |
|---|---|
| Read the source tables | `fetch.py` in `Tools/FishBaseIntake` first, then `enrich.py mine --date YYYY-MM-DD`. Needs `pyarrow` |
| Fetch and read the articles | `wikipedia.py --tables FOLDER`, then `enrich.py articles --date YYYY-MM-DD`. Downloads much and keeps little |
| Read the keys | `enrich.py keys --date YYYY-MM-DD`, from the same tables. Needs `pyarrow` |
| Read another language | `wikipedia.py --language de` (`fr`, `es`, `it`), then `enrich.py translated --date YYYY-MM-DD`. The word lists are in `gloss.py` |
| Read photographs | `enrich.py photos --date YYYY-MM-DD` |
| Count the languages | `wikipedia.py` for all five, then `enrich.py languages --date YYYY-MM-DD` |
| Make the app's file | `enrich.py build` |
| Renew the colour coverage and its queue | `color_coverage.py`, and `look_alikes.py` for the page of look-alikes |
| Check everything | `enrich.py validate`. **Errors** stop it and must be fixed; **for scientific review** is a list for a person |
| Renew coverage and the queue | `audit_traits.py` |
| See what the questions can read | The two commands under [Coverage of the questions](#coverage-of-the-questions) |
| Compare with an earlier commit | `compare_evidence.py --since COMMIT --name PASS` lists each species and what it gained |

To carry on after a stop, give the same command again. `--again` reads species a second time, which is needed after a change to a reader.

### Coverage of the questions

The app's own code says what it can answer for each species, so this needs Swift. Run it three times to compare: as it is, with
`DIVEID_TOPIC_EVIDENCE=none`, and with `DIVEID_TOPIC_EVIDENCE` set to an older `Enrichment.json`.

```sh
DIVEID_TOPIC_READINGS=/tmp/now.json swift test -c release -Xswiftc -enable-testing \
  --filter testWhatEachQuestionKnowsAcrossTheCatalogue
```

```sh
python3 Tools/Identification/topic_coverage.py /tmp/now.json --records /tmp/records.json --before /tmp/before.json
```

An invalid observation is dropped from the app's file; the rest of that species stays. After a change
to `describe.py`, raise `READER` in `enrich.py` and read everything again.

`Tools/SpeciesExport` doesn't touch any of these files, and they don't change it.

### What the visual builder would gain from

In the order that would help most. The first three use traits the format already has. The last three need a new trait first, so
don't collect them yet.

| Characteristic | Now |
|---|---|
| Colours of the tail, fins and head | Offered. Few records have them ([coverage](../Reports/Identification/TopicCoverage.md)) |
| Whole-animal colour of common reef fishes | Offered, and since CC-007D a tail and fins of the same colour count too |
| Tail shape, from texts | Forked, rounded and pointed are offered. Straight isn't, because of the records' "truncate". That word is set aside, and another source's shape is used where there is one (D-CC-46) |
| Width of bands and lines, size of spots | Not offered. No trait for it |
| Colour of a shell; transparent bodies | Not offered. No place or colour for it |
| Following other animals | Not offered. No behaviour for it |

## Handing in research (Codex or anyone)

1. Pick species from the [queue](../Data/Identification/EnrichmentQueue.json), or hand back what you
   found while researching an illustration.
2. Write `Data/Identification/Research/<speciesID>.json` in the
   [format](../Tools/Identification/trait-evidence.schema.json)
   ([example](../Tools/Identification/trait-evidence.example.json)): trait, place, form, value, sources,
   confidence, conflicts. Leave `review` as `unreviewed`.
3. Check it: `python3 Tools/Identification/enrich.py validate`. A warning "no term for…" means the
   value is kept but the search can't use those words.
4. **It isn't used yet.** Claude Code reads it, compares it with its sources, and lists it:
   `enrich.py integrate FILE`, then `build`. Listing isn't approval. A file that changes later is
   refused until it is listed again.

If a species already has a file, add to it. A trait that contradicts another goes in with
its conflict written down.

**Artwork, its prompts and its review pages are never evidence.** The path runs one way: sources to
records to pictures.

## How good it is

| Sample, read against its sentence by Claude Code | Correct | Wrong |
|---|---:|---|
| FishBase, 60 random statements | 58 | "The *absence* of bars" read as bars (fixed everywhere); produced fin lobes read as a long streamer |
| Wikipedia, 60 random statements | 60 | – . A few say less than the sentence, such as a line without its exact place |

| German, French, Spanish and Italian Wikipedia, 50 random visible traits | 49 | A white band read as a white body |
| FishBase's keys, 30 random visible traits | 29 | "Forked, emarginate or truncate" read as forked |

The last two are from CC-007A, after its faults were fixed. The first such sample found more: 55 of 60 and 28 of 30.
Checking the search's results found others that no sample had: a young fish's yellow tail given to the adult, and bands of scales
called "horns". Expect more like them. An earlier sample of 170 found faults that were then fixed, so it isn't counted. These checks ask
whether the reader understood the sentence, **not whether the sentence is true**. They were made by
an agent. A marine biologist hasn't checked any.

## Sources and licences

| Source | Used as | Licence |
|---|---|---|
| FishBase and SeaLifeBase, release v26.06 | Coded fields and descriptions already licensed for the catalogue | CC BY-NC 4.0 |
| English Wikipedia, 1 June 2023 ([files and checksums](../Tools/Identification/wikipedia-snapshot.json)) | Descriptions | CC BY-SA 3.0 |
| Wikipedia in German, French, Spanish and Italian, 1 June 2023 ([files and checksums](../Tools/Identification/wikipedia-languages.json)) | Descriptions, read through word lists; no translation is stored | CC BY-SA 3.0 |
| FishBase's identification keys, same release | Descriptions | CC BY-NC 4.0 |
| Research photographs from iNaturalist, credited one by one in the evidence and in the [archive](../archive/legacy-species-images) | Colours seen, in Dive ID's words. The photographs stay outside the app | CC BY-NC 4.0, CC BY 4.0 or CC0, as listed for each |
| Museum and field-guide pages, named in each research file | Single facts, in Dive ID's words | Facts only; no text copied |

The repository stores facts, article titles and positions in the text, never the text. The app
credits the sources under Data Sources and Credits.
