# From Codex's batch to the app

Written in CC-007G (2026-12-29). How a batch of illustrations reaches the owner's iPhone, and later
a release. The [asset contract](ASSET_CONTRACT.md) says what an illustration is, the
[loader](ILLUSTRATION_LOADER.md) how the app draws one, and [PILOT_ILLUSTRATIONS.md](PILOT_ILLUSTRATIONS.md)
how the app holds unapproved ones. This page joins them up.

| Who | Does | Never does |
|---|---|---|
| Codex | Draws, checks, revises, keeps the production records | Edits the app or its prepared folder |
| Claude Code | Finds, checks, copies and shows what the owner allowed | Edits, recompresses or invents a picture, or changes a review |
| The owner | Allows batches into the app, judges the art, approves for release | |

**After a new batch is merged and the owner has allowed it, one command does the rest:**

```bash
python3 Tools/PilotIllustrations/import_pilot.py --authorise 105-110 --decision D-CC-NN
```

## 1. Codex delivers

A batch is a folder `Reports/IllustrationReview/CX-008/batch-NNN/`, with a folder per species that holds
`checkpoint.json`, the display image (1,024 px) and the thumbnail (256 px). A new revision is a folder `rN` beside
or inside it. Three records matter:

| Record | Says | Role |
|---|---|---|
| `checkpoint.json`, one per revision | Species ID, revision, file checksums and sizes, technical and visual checks | **The source of truth for a picture** |
| `Data/SpeciesIllustrations/Progress/primary.csv` | The current revision and the state of each species, and any decision by a person | Compared with each picture. A `REVISE`, `REGENERATE` or `REJECT` there blocks the picture |
| `review.csv`, contact sheets, plates | For people to read | Never read by the importer to decide anything |

## 2. The importer finds it

`python3 Tools/PilotIllustrations/import_pilot.py` looks through every batch folder, so nobody lists new ones by hand.
It says what is new, and **stops there** for anything not allowed yet. Finding is not allowing.

`--dry-run` shows what would change, `--check` fails if the folder is out of date, and `--check --decode` also decodes every picture and
points out any with a faint veil left around the animal (Pillow needed).

## 3. Authorise

`Tools/PilotIllustrations/authorised.json` lists what the app may show, in every build: species ID, batch, revision and both
checksums, under the decision that allowed it. `--authorise 105-110 --decision D-CC-NN` adds the pictures now in those batches.
The decision must already be in `coordination/DECISIONS.md`, and it must be the owner's.

- A batch that isn't named stays out, however good it is.
- A **new revision** of an allowed species stays out too, because its checksum differs. The allowed one keeps showing
  until someone adds `--revisions` with a decision.
- Batches 001 to 082 came in with D-CC-68, 69 and 79, for Debug only. **D-CC-86 added 083 to 104 and put them all in every build.
  Batches 105 on are not authorized.**
- **A picture may break one named rule.** Its entry then has `accepts` with that rule, on the owner's word, and any other fault still blocks it.
  Four do: [the list](PILOT_ILLUSTRATIONS.md#pictures-that-break-a-rule). Nobody here crops or shrinks a picture to fit.

## 4. The files are checked

A picture is copied, byte for byte, only if all of this holds. Otherwise the species keeps the ordinary stand-in, and the reason is in the inventory.

| Check | |
|---|---|
| Identity | The ID is in the catalogue, with the same scientific name. Names are compared, never used to match |
| Choice | One revision per species: the newest finished one when it was allowed. The same species and revision in two folders is refused |
| Files | Both there, WebP, right size, and the checksums Codex recorded |
| Pictures | Decode in full; display and thumbnail have the same shape; transparent |
| Records | No failed technical check, not rejected |
| Precedence | An owner-chosen pilot is never replaced by a CX-008 picture |

A missing thumbnail is reported to Codex, not made here.

## 5. The app is updated

The command writes `Data/SpeciesIllustrations/Integration/PilotIllustrations/Candidates/` (pictures and manifest) and
`candidate-inventory.csv`. Commit them. Xcode copies the folder into every build, so a clean checkout builds with all the pictures:
nothing to drag, no script to run, no project change. Running the command twice changes nothing.

Saved sightings store the species' ID, so an old one shows a new picture by itself.

### Where a picture shows

One view draws them all, `SpeciesIllustrationView`, so a species looks the same everywhere.

| Screen | File used |
|---|---|
| Field Guide: groups and lists | Thumbnail |
| Browse All Species | Thumbnail |
| Matches from a description, from questions, from choices, and from a photo | Thumbnail; the first match is larger and uses the display image at 512 px |
| "Compared with" and "Similar species" on a species page | Thumbnail |
| Species page | Display image |
| Dive log: a dive's sightings, unassigned sightings | Thumbnail |
| Illustration Review | Any of the three, as chosen |

The app has no favourites and no separate history screen: the dive log is the history. Two places show names only,
by design: the species chooser in Feedback, and Credits.

## 6. The owner reviews on an iPhone

Home > **Illustration Review**. Filter by set, batch, group, issues or notes, search by either name, swipe through, and
choose what is wrong. Steps: [DEVICE_TESTING.md, phase O](../DEVICE_TESTING.md#phase-o-the-new-illustrations).

## 7. Feedback goes back to Codex

**Prepare export**, then **Share review** makes three files: JSON, CSV and a readable one. Each line has the species ID, both names, batch,
revision, checksum, what was wrong and the note. Give the CSV to Codex. A note is not an approval or a rejection: Codex
records what it does about it in its own files.

## 8. Approved art enters a release

Different path, and nothing here can start it:

1. A named human approves the revision's exact bytes ([contract](ASSET_CONTRACT.md)).
2. Codex moves it to `Data/SpeciesIllustrations/Approved/`, and `Tools/AssetContract/contract.py` passes.
3. Claude Code's production tool writes `DiveID/Resources/IdentificationPacks/Global/Illustrations/` and its manifest.
4. Every build, Debug too, then prefers it to a candidate. Species can be approved one at a time.

No illustration has been through this. What Release shows today came in under D-CC-86, unapproved and labelled so.

## 9. Replacing a bad picture

| Case | What to do | Meanwhile the app shows |
|---|---|---|
| Codex made a better revision | `--authorise BATCH --revisions --decision …` | The older one |
| The owner wants one gone now | Delete its line in `authorised.json`, run the importer | The stand-in |
| Its review now says revise, regenerate or reject | Run the importer: it leaves the picture out and says so | The stand-in |
| A file is damaged | Nothing. The app checks each candidate's checksum | The stand-in |

Superseded files stay in Codex's folders as history. They are never in a build.

## Candidates and approved art stay apart

Both can be in Release. [What keeps them apart](PILOT_ILLUSTRATIONS.md#what-still-keeps-them-apart-from-approved-art).
