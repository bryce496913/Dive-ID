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
| `Data/Identification/Enrichment/SourceObservations.jsonl` | What FishBase and SeaLifeBase say, one line per species |
| `…/ArticleObservations.jsonl` | What English Wikipedia says |
| `…/KeyObservations.jsonl`, `IdentificationKeys.json` | What FishBase's identification keys say on the way to the species, and the title of each key |
| `…/TranslatedObservations.jsonl` | What German, French, Spanish and Italian Wikipedia say |
| `Data/Identification/Research/<speciesID>.json` | Traits researched by hand, by Claude Code or Codex |
| `…/IntegratedResearch.json` | Which research files the search may use |
| `…/Register.jsonl` | One line per species: read or not, what was filled, missing or disputed |
| `…/Distinctions.jsonl` | What tells look-alikes of one genus apart. For ranking work and later questions; the app doesn't read it |
| `DiveID/Resources/IdentificationPacks/Global/Enrichment.json` | What the app reads. **Generated; never edit it** |

## The steps

```
FishBase and SeaLifeBase ─┐
English Wikipedia ────────┤
Identification keys ──────┼─► observations ─► checks ─► disputes set aside ─► Enrichment.json ─► search
Four more Wikipedias ─────┤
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
| Make the app's file | `enrich.py build` |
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
| Whole-animal colour of common reef fishes | Offered. The yellow tang's record says white and yellow, so "yellow" alone barely finds it |
| Tail shape, from texts | Forked, rounded and pointed are offered. Straight isn't, because of the records' "truncate" (D-CC-46) |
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
| Museum and field-guide pages, named in each research file | Single facts, in Dive ID's words | Facts only; no text copied |

The repository stores facts, article titles and positions in the text, never the text. The app
credits the sources under Data Sources and Credits.
