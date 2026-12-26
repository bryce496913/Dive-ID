# Species illustration asset contract

**Status: draft 0.1 (CC-001, 2026-12-26).** Nothing here is implemented: no illustration,
manifest or loader exists yet. CC-002 finalizes it after Codex answers
[CC-001-R1](../../coordination/requests/pending/CC-001-R1-asset-contract-review.md) and the
owner settles the items marked **needs owner**. Figures marked *proposed* are not measured.

Codex produces illustrations and their production records. Claude Code integrates approved
ones and reads them in the app. This file is the interface between the two.

## 1. Three separate image categories

| | Generated illustrations | Reference photography | Photo-identification datasets |
|---|---|---|---|
| Purpose | Show the diver what the animal looks like, in one consistent style | Real photos, shown to divers and matched against | Measuring and tuning photo identification |
| Where | `Data/SpeciesIllustrations/`; approved copies in the Global pack (section 5) | `DiveID/Resources/IdentificationPacks/Global/Images/`, `Data/SpeciesPhotos/` | `Data/PhotoIndex/`, `Data/PhotoEvaluation/` |
| Record field | None. A separate manifest, keyed by species ID | `bundledImage` in `Creatures.json` | Their own manifests |
| Today | 0 | 3,926 of 4,798 species | One index entry per bundled photo; 42 no-match photos and no species photos yet |
| Owner | Codex | Claude Code | Claude Code |

**An illustration must never be written to `bundledImage`.** The app treats any JPEG or PNG
there as a photograph (`BundledSpeciesImage.isPhoto`), so it would:

- become a reference for photo identification: the index builder takes every `bundledImage`;
- be credited as a photo, under "Species photos are by the photographers named";
- count as "Has photo" in the field guide;
- need a photo licence from a fixed list that has no entry for generated work;
- change `Creatures.json`, which makes the photo index stale (`Tools/CI/test_photo_index.py`
  fails until it is rebuilt on a Mac).

A separate manifest avoids all five and leaves every species record unchanged.

An illustration is also never evidence. If a drawing and a record disagree, the drawing is
wrong or the record needs a sourced correction; the drawing never corrects the record.

## 2. Identity

- **Species ID:** the `id` in `Creatures.json`, a UUID in lowercase. This is the only key.
  Swift prints UUIDs in uppercase, so compare them without regard to case. Six of
  the 4,798 are not version-5 UUIDs (for example `00000000-0000-0000-0000-000000000003`,
  Atlantic Blue Tang), so accept any UUID.
- **Scientific name:** a two-word binomial (`Genus species`), unique in the catalogue, no
  authority. Copy it into records for people to read. Never use it, or the common name, as
  a key: names change and IDs don't.
- Regions reuse Global's records, so one illustration serves every region.
- Don't invent an ID for a species that isn't in the catalogue. Send a request.

## 3. Variants and views

Each illustration is one **variant** in one **view**.

- **Variant** is `default` or the `id` of an entry in the species'
  `appearanceVariants`. `default` is the form a diver most often sees, normally the adult;
  the record says which form was drawn. 711 species list 894 variants (490 juvenile, 249
  male, 155 female). IDs are unique only within a species (`juvenile`, `juvenile-yellow`).
- If a species needs a variant its record lacks, send a request. Codex doesn't add variants to records.
- **View** is one of `lateral`, `dorsal`, `ventral`, `frontal`, `oblique`, `detail`.
  Lateral suits most fish; dorsal suits rays and flat animals.
- A species may have many variants and views. Exactly one approved illustration per species
  is `primary`; the app shows it where there is room for only one.
- `default` comes first. Variants are optional, and most valuable where forms look like different species.

**Asset ID:** `illus:<speciesID>:<variant>:<view>`. It never changes. New versions keep it.

## 4. Files

`<speciesID>-illus-<variant>-<view>-v<assetVersion>.<ext>` for the display image, with
`-thumb` before the extension for its thumbnail:

```text
00000000-0000-0000-0000-000000000003-illus-default-lateral-v1.png
00000000-0000-0000-0000-000000000003-illus-default-lateral-v1-thumb.png
```

Lowercase ASCII only. `-illus-` keeps these apart from photo files (`-inat-`), which the
publishing tool deletes when they lose approval. Variant IDs contain hyphens, so read the
manifest; don't parse file names.

## 5. Directories

```text
Data/SpeciesIllustrations/
  Records/<speciesID>.json        Codex        production records (section 9)
  Integration/<speciesID>.json    Claude Code  integration records (section 9)
  Styles/                         Codex        style versions, prompts and templates
  Approved/                       Codex        approved exports, ready to integrate
  Candidates/                     Codex        not in Git
  Masters/                        Codex        not in Git
Data/CatalogReview/IllustrationBatches/        the owner's recorded decisions
Reports/IllustrationReview/       Codex        review pages with small proofs
Tools/SpeciesIllustrations/       Codex        tooling and its tests
DiveID/Resources/IdentificationPacks/Global/
  Illustrations.json              generated    combined manifest (section 10)
  Illustrations/                  generated    approved files only
```

- **Candidates never go under `DiveID/`.** Xcode copies that whole folder into the app, so
  a stray file there ships.
- `Candidates/` and `Masters/` are git-ignored, like photo staging files. Git has no large
  file storage set up, the history is already about 129 MB, and thousands of masters would
  be many gigabytes. **They are therefore lost when a cloud session ends** unless stored
  elsewhere. Where they live **needs owner** ([D-CC-12](../../coordination/DECISIONS.md)).
- Committing `Approved/` as well as the pack copy doubles their size in Git. CC-002 decides
  whether to keep both.

## 6. Lifecycle

| State | Meaning | Set by | Stored in |
|---|---|---|---|
| `requested` | Wanted, not started | Codex | Production record |
| `researching` | Collecting sourced traits | Codex | Production record |
| `generating` | Producing images | Codex | Production record |
| `candidate` | An image exists; Codex's checks are not finished | Codex | Production record |
| `revision_required` | Failed a check or the owner's review; the reason is recorded | Codex | Production record |
| `pending_approval` | Passed Codex's checks; waiting for the owner | Codex | Production record |
| `approved` | A recorded human approval covers these exact bytes | The review tool, from the owner's decision | Production record and decision file |
| `integrated` | In the app pack and manifest | Claude Code | Integration record |
| `verified` | Seen correct in a built app | Claude Code | Integration record |
| `blocked` | Can't proceed; reason, date and who is blocked are recorded | Either agent, in its own record | Either |

```text
requested → researching → generating → candidate → pending_approval → approved → integrated → verified
                              ↑             ↓              ↓
                              └──── revision_required ─────┘
```

- `blocked` can follow any state, and returns to the state it interrupted.
- States belong to an asset **version**. Replacing an approved image starts a new version at
  `generating`; the approved one stays in the app until the new one is approved.
- If integration finds a fault, Claude Code marks its integration record `blocked` and sends
  a request. It never edits the production record.
- **Only `approved` versions are eligible for the app.** The integration tool recomputes
  each file's SHA-256 and refuses any file whose approval doesn't match.

## 7. Image specification (*proposed*)

| | Master | Display | Thumbnail |
|---|---|---|---|
| Canvas | 2,048 × 1,536 or larger, 4:3 | 1,200 × 900 | 300 × 300 |
| Format | PNG | PNG for the test collection; HEIC or WebP for production | Same as display |
| Colour | sRGB, 8-bit, alpha | sRGB, alpha | sRGB, alpha |
| In the app | No | Yes | Yes |

Why these sizes: the species page shows the image about 361–408 pt wide and at least 280 pt
high, so up to about 1,224 × 840 pixels on a 3x screen. List rows are 44–96 pt squares, so
up to 288 pixels.

**Composition**

- One whole animal, nothing cropped, no text, watermark, border, scenery or cast shadow
  outside the animal.
- At least 5% clear margin on every side.
- The app currently **fills** its frame and crops the overflow (`scaledToFill`), which would
  cut off snouts and tails. CC-003 must fit illustrations instead.
- On the species page the name covers the lower part of the image. Until CC-003 changes that
  layout, keep diagnostic features out of the bottom third.
- The thumbnail is composed for its square, not only scaled down. A long eel shrunk to a
  square is unreadable; curving the body is acceptable if it is natural for the species.

**Transparency**

- Real alpha, not a painted background. No halo or fringe from the removed background.
- **The app is always dark** (black, and purple near `#1F0A33`). Dark species must stay
  readable there. Codex checks every image on `#000000`, `#1F0A33`, `#2E1445` and white.
- Whether illustrations sit directly on the dark surface or on a lighter plate is an art
  direction question for CX-003.

**Format notes**

- PNG works everywhere in today's tooling but is large. JPEG has no transparency.
- iOS 18 reads HEIC and WebP with alpha through the same ImageIO call the app already uses.
  This hasn't been tested in this app; CC-003 must test it on a device.
- `Tools/CatalogReview/catalogue_validation.py` reads only PNG and JPEG dimensions, so the
  chosen production format needs a new check.
- Hard limits, matching the app's existing ones: 5,000,000 bytes and 4,096 pixels a side.

## 8. Storage and offline behaviour

The app is fully offline, with no downloads and no network connections. Every illustration must
be in the app bundle. Today the packs hold about 132 MB: photos 102.3 MB (400 pixels,
average 26 KB), species data 17.4 MB and the photo index 12.3 MB.

What illustrations would add, by average size of display plus thumbnail (arithmetic, not measurements):

| Species illustrated | 50 KB each | 100 KB each | 200 KB each |
|---:|---:|---:|---:|
| 100 | 5 MB | 10 MB | 20 MB |
| 1,000 | 50 MB | 100 MB | 200 MB |
| 4,798 (all, one each) | 240 MB | 480 MB | 960 MB |

*Proposed* working limit: 100 KB average for display plus thumbnail in production; the PNG
test collection is exempt. The total app size
budget **needs owner** ([D-CC-11](../../coordination/DECISIONS.md)). It decides how many
species can be illustrated and whether downloadable packs, a new feature, are needed.

## 9. Records

One file per species per agent, so two agents, or two batches, never edit the same file.

**Production record**, `Records/<speciesID>.json`, written by Codex:

```json
{
  "schemaVersion": 1,
  "speciesID": "00000000-0000-0000-0000-000000000003",
  "scientificName": "Acanthurus coeruleus",
  "commonName": "Atlantic Blue Tang",
  "assets": [
    {
      "assetID": "illus:00000000-0000-0000-0000-000000000003:default:lateral",
      "variant": "default",
      "depicts": "adult",
      "view": "lateral",
      "primary": true,
      "assetVersion": 1,
      "styleVersion": "style-1.0",
      "state": "pending_approval",
      "stateDate": "YYYY-MM-DD",
      "stateReason": null,
      "alternativeText": "Illustration of Atlantic Blue Tang (Acanthurus coeruleus): blue oval body with a yellow spine at the tail.",
      "files": {
        "display": {"fileName": "…-v1.png", "width": 1200, "height": 900, "bytes": 0, "sha256": "…"},
        "thumbnail": {"fileName": "…-v1-thumb.png", "width": 300, "height": 300, "bytes": 0, "sha256": "…"},
        "master": {"location": "…", "sha256": "…"}
      },
      "provenance": {
        "generatedBy": "tool, model and version",
        "generatedDate": "YYYY-MM-DD",
        "promptFile": "Styles/…",
        "promptSHA256": "…",
        "seed": null,
        "inputImages": [],
        "edits": ["background removed", "colour corrected"],
        "termsURL": "https://…"
      },
      "research": [
        {"trait": "yellow spine at the tail base", "sourceURL": "https://…", "accessedDate": "YYYY-MM-DD"}
      ],
      "checks": {"automated": "passed", "anatomy": "passed", "consistency": "passed", "notes": ""},
      "approval": null
    }
  ]
}
```

- `inputImages` lists every image given to the generator, with its source and licence. An
  empty list is a statement that none was used.
- `approval`, once given: `approvedBy`, `approvedDate`, `decisionFile`, `manifestSHA256`
  and `fingerprint`. The review tool writes it.
- Older versions stay in the file as history.

**Integration record**, `Integration/<speciesID>.json`, written by Claude Code: `assetID`,
`assetVersion`, `state` (`integrated`, `verified` or `blocked`), date, app version and
build, how it was verified, and the reason if blocked.

**Versions.** `assetVersion` is a whole number that rises whenever the pixels change.
`styleVersion` is `style-<major>.<minor>`: major when old and new images would look
inconsistent side by side, minor otherwise. The app version and `packVersion` are separate.

## 10. Combined manifest

`Illustrations.json` is **generated** by Claude Code's integration tool from approved
production records. Nobody edits it by hand, so it has no merge conflicts to resolve:
rerun the tool. Sorted, fixed key order, so the same inputs give the same bytes.

```json
{
  "schemaVersion": 1,
  "packID": "global",
  "illustrations": [
    {
      "assetID": "illus:…:default:lateral",
      "speciesID": "…", "variant": "default", "view": "lateral", "primary": true,
      "assetVersion": 1, "styleVersion": "style-1.0",
      "alternativeText": "Illustration of …",
      "display": {"fileName": "…", "width": 1200, "height": 900, "sha256": "…"},
      "thumbnail": {"fileName": "…", "width": 300, "height": 300, "sha256": "…"}
    }
  ]
}
```

Prompts, research and approvals stay in the repository and don't ship.

## 11. In the app (for CC-003)

**Which image is shown**

1. The approved illustration, if there is one and it loads.
2. Otherwise the approved photo, as today.
3. Otherwise the placeholder symbol, as today.

A missing or damaged illustration, or a missing `Illustrations.json`, falls through to the
next step and never stops the catalogue loading or a search.

**Both kinds together.** The species page can show the illustration first and the photo
beside or below it, each labelled. The photo and its credit stay available even where the
illustration leads: a photo shows real variation, and its licence requires the credit.
Photo-identification results keep showing the reference photo that matched, because that is
the evidence. Whether illustrations lead everywhere **needs owner**
([D-CC-10](../../coordination/DECISIONS.md)).

**Labelling.** Alternative text starts "Illustration of", never "Photo of". The app says
plainly that illustrations are AI-generated and are not identification evidence; wording is
settled in CC-003.

**Backwards compatibility**

- `Creatures.json`, `bundledImage`, `imageAssetName` (unused, always null) and the
  record approvals don't change.
- Saved sightings, exports and backups store a copy of the species with its photo. The app
  looks illustrations up by species ID when it draws, so old sightings gain them and no
  saved file changes format.
- An unknown `schemaVersion` means "no illustrations", not an error.

## 12. Provenance, licence and approval

- Species text comes from FishBase and SeaLifeBase under CC BY-NC 4.0. Facts may guide a
  drawing; list the sources in `research`.
- **Reference photos may be looked at, but not used as generator input**, until the owner
  decides otherwise ([D-CC-09](../../coordination/DECISIONS.md)). Their licences
  (3,477 CC BY-NC, 400 CC BY, 49 CC0) were accepted for display with credit. An image derived
  from one could owe the photographer credit and carry the non-commercial condition.
  FishBase and SeaLifeBase photos may not be used as input at all without written permission.
- Never prompt with a living artist's or a publisher's name or style, or copy a field
  guide's plate.
- How generated images are credited and licensed **needs owner** (D-CC-09), once Codex has
  quoted the generator's terms.

**Approval** follows photo review (`Tools/CatalogReview/photo_batches.py`):

1. Codex's tool writes a manifest that fingerprints each image's bytes and metadata, and a
   page showing it beside the reference photo, names and distinguishing features.
2. The owner replies with a decision naming the manifest's hash.
3. The tool stores that reply verbatim. It approves nothing on its own.

If the bytes, variant, view or alternative text change, the approval no longer applies.

## 13. Validation

| Check | When | Built by |
|---|---|---|
| Species and variant exist in `Creatures.json`; IDs and names agree | Before review, and at integration | Codex, Claude Code |
| File name, format, dimensions, byte limit, colour space, alpha present, clear margin | Before review | Codex |
| No halo on the four test backgrounds; thumbnail readable at 44 pt | Before review | Codex |
| Anatomy: fin number and position, body shape, mouth, tail, limb and gill counts, markings; each trait sourced | Before review | Codex |
| Separable from the species in `similarSpecies` | Before review | Codex |
| Style consistency with the approved set | Before review | Codex |
| Approval matches the file's SHA-256; exactly one `primary` per species | At integration, and in CI | Claude Code |
| No file in the pack without a manifest entry, and the reverse | In CI | Claude Code |
| No `-illus-` file in `bundledImage` or the photo index | In CI | Claude Code |
| Shown correctly on a simulator or iPhone; memory and scrolling acceptable | Before `verified` | Claude Code |

**What the records can't tell an illustrator.** 1,803 of 4,798 species have neither a colour
nor a marking recorded, and 478 of those have no photo either. They need outside sources, or
stay `blocked`. Don't fill the gap by guessing.
