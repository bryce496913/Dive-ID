# Species illustration asset contract

**Version 1.0 with CX-006-R1 amendment (2026-12-27).** The runtime schema
remains version 1. Production tools must support the amendment before
accepting a native exception. See [D-CX-04](../../coordination/DECISIONS.md).

Codex produces illustrations and their production records. Claude Code integrates approved
ones and shows them in the app. This file is the interface between them.

| Also | |
|---|---|
| Exact field shapes | [`Tools/AssetContract/schemas/`](../../Tools/AssetContract/schemas) (JSON Schema). Where prose and schema differ, the schema wins |
| Examples with real species | [`Tools/AssetContract/examples/`](../../Tools/AssetContract/examples) |
| How the app uses images today | [APP_IMAGE_AUDIT.md](APP_IMAGE_AUDIT.md) |
| Sizes, formats and delivery | [OFFLINE_STORAGE.md](OFFLINE_STORAGE.md) |

**Summary for a producer**

| | |
|---|---|
| Display image | WebP, longest edge exactly 1,024 px, real transparency, sRGB, target 100 KB, limit 300,000 bytes |
| Thumbnail | WebP, longest edge exactly 256 px, same shape, real transparency, target 14 KB, limit 40,000 bytes |
| Master | Lossless PNG, 2,048 px preferred on the long edge, smaller only under section 6, transparent, sRGB, never in the app |
| Name | `display/<speciesID>-illus-<variant key>-<view>-r<revision>.webp` |
| Before review | `python3 Tools/AssetContract/contract.py records --files Data/SpeciesIllustrations/Candidates --state pending_approval` |

## 1. Three separate image categories

| | A. Generated illustrations | B. Reference photography | C. Photo-identification datasets |
|---|---|---|---|
| Purpose | Show what the animal looks like, in one style | Real photos, shown to divers and matched against | Building, tuning and measuring photo identification |
| Stored | `Data/SpeciesIllustrations/`; approved copies in the Global pack | `Data/SpeciesPhotos/`; approved copies in `Global/Images/` | `Data/PhotoIndex/`, `Data/PhotoEvaluation/`; `Global/PhotoIndex.bin` |
| Referenced by | `IllustrationManifest.json`, by species ID | `bundledImage` in `Creatures.json` | Their own manifests |
| Consumed by | The illustration loader (CC-003) | `BundleSpeciesImageLoader`, `SpeciesThumbnailCache` | `Tools/PhotoIndex`, the photo recognizer |
| Today | 0 | 3,926 of 4,798 species | One index entry per bundled photo |
| Owner | Codex | Claude Code | Claude Code |

**An illustration must never be written to `bundledImage`.** The app treats any JPEG or PNG
there as a photograph, so it would become a photo-identification reference, be credited as
a photo, count as "Has photo", need a photo licence it can't have, and make the photo index
stale. A missing file there also stops the whole catalogue from loading.

- An illustration never enters training, evaluation or calibration data by any route.
- A diver's own photos are theirs. Nothing about an illustration reads, replaces or deletes
  one. The app matches a chosen photo and doesn't use it as a species image.
- An illustration is never evidence. If it and a record disagree, the drawing is wrong or
  the record needs a sourced correction.

## 2. Identifiers

| Identifier | Rule |
|---|---|
| Species ID | `id` in `Creatures.json`: a lowercase UUID, and the only key. Not all are version 5. Swift prints uppercase, so the app compares without regard to case |
| Asset ID | `illus:<speciesID>:<variant key>:<view>`. One subject in one view. Never changes |
| Variant key | Built from the attributes in section 3, never invented |
| Revision | Whole number from 1. Rises whenever the pixels, or anything else the owner approved, change |
| Style version | `<style name>-<major>.<minor>`. Codex names the style. Major rises when old and new look wrong side by side; one manifest holds one major version |
| Asset pack ID and version | Which set of illustrations, and a number that rises with each change to it. Separate from the catalogue's `packVersion` |

How that handles change:

- **Renamed or corrected species:** the ID stays, so nothing moves. `scientificName` in a
  record is a snapshot for people; a stale one gives a warning, not an error.
- **Synonyms and several common names:** stay in the species record. Illustrations carry neither as a key.
- **A species split or merged:** the new ID needs its own asset and approval. Don't
  re-point an old illustration; what it shows may no longer be that species.
- **Regions:** they reuse Global's records, so one file serves every region. No copies.
- **A species not in the catalogue:** send a request. Don't invent an ID.

## 3. Variants

A variant is a set of attributes, because life stage, sex and colour phase combine.

| Field | Values |
|---|---|
| `lifeStage` | `adult`, `subadult`, `juvenile`. Required. For a species drawn once, `adult` |
| `sex` | `male`, `female`, or null for not specific to a sex, or not known |
| `phase` | `initial`, `terminal` or null |
| `breeding` | true or false |
| `morph` | A colour morph's short name, such as `golden`, or null |
| `regionalForm` | A regional form's short name, or null |
| `description` | What a diver should read. Required for breeding, morph and regional forms |
| `catalogueVariantID` | The matching `appearanceVariants` id, or null if the record has none |
| `regions` | Region pack IDs where this appearance occurs. Empty means not known to be limited |

The **variant key** joins what is set, in that order: `adult`, `adult_male_terminal`,
`juvenile`, `adult_breeding`, `adult_morph-golden`, `adult_form-<name>`. "Other" forms use
`morph` with a description.

- Only an adult can have a phase or breeding coloration. A terminal-phase animal is male.
- `catalogueVariantID` must agree with the attributes: a `juvenile` entry can't be linked to an adult.
- If the record lacks a variant you can source, use null and send a request. Codex doesn't edit records.
- Every variant has its own evidence, checks and approval. Approving the adult approves nothing else.
- Most species need only the adult. 711 species list 894 variants in the catalogue.

**Primary.** Each species has at most one primary image, shown wherever there is room for
one. It must be an adult, not limited to a region and not a detail view. If a suitable
adult exists, one must be primary. For a species with phases, pick the form divers see most.

**A missing variant.** The app says what it is showing. Where a juvenile is described and
only the adult is drawn, it shows the adult labelled "Adult", or no illustration. It never
presents an adult as a juvenile, or one sex, phase or morph as another. A species with one
image and no variants needs nothing extra.

**View:** `lateral` (most fish), `dorsal` (rays, flat animals), `ventral`, `frontal`, `oblique`, `detail`.

## 4. Files and names

```text
display/5cc1021f-8f93-5324-91d2-97e94ced46ae-illus-juvenile-lateral-r1.webp
thumbnails/5cc1021f-8f93-5324-91d2-97e94ced46ae-illus-juvenile-lateral-r1-thumb.webp
```

- Lowercase `a-z`, `0-9`, `-`, `_`, one dot. Nothing else, so case-insensitive Macs and case-sensitive Linux agree.
- Paths are relative to the folder holding the manifest, always `display/…` or
  `thumbnails/…`. No absolute paths, `..`, backslashes or links.
- The name follows from the identity, so two different assets can't collide. A second file
  for the same name is an error, never overwritten: raise the revision.
- `-illus-` keeps these apart from photos (`-inat-`). Read the manifest; don't parse names.

## 5. Directories

```text
Data/SpeciesIllustrations/
  Records/<speciesID>.json      Codex        production records
  Styles/                       Codex        style versions, prompts, templates
  Approved/display, thumbnails  Codex        every approved revision; kept for rollback
  Candidates/display, thumbnails  Codex      not in Git
  Masters/                      Codex        not in Git
  Integration/<pass>.json       Claude Code  integration records
Data/CatalogReview/IllustrationBatches/      the owner's decisions, stored verbatim
Reports/IllustrationReview/     Codex        review pages
Tools/SpeciesIllustrations/     Codex        production tooling
Tools/AssetContract/            Claude Code  schemas, validator, examples, fixtures
DiveID/Resources/IdentificationPacks/Global/Illustrations/
  IllustrationManifest.json     generated by Claude Code's tool (CC-005)
  display/, thumbnails/         copies of the current approved files
```

- **Nothing unapproved goes under `DiveID/`.** Xcode ships that whole folder.
- An approved file is in both `Approved/` and the pack. Git stores identical files once, so
  this costs working-tree space but not repository history.
- `Candidates/` and `Masters/` are lost when a cloud session ends unless stored elsewhere.
  Where is for the owner ([D-CC-12](../../coordination/DECISIONS.md)).

## 6. Image specification

| | Master | Display | Thumbnail |
|---|---|---|---|
| Longest edge | 2,048 px preferred, exception below | Exactly 1,024 px | Exactly 256 px |
| Shortest edge | – | 256 px or more | Follows the display image, within 1 px |
| Format | PNG, lossless | WebP, lossy, Q90 standard | WebP, lossy, Q90 standard |
| Colour | sRGB, 8-bit | sRGB, 8-bit, converted before export; don't rely on an embedded profile | Same |
| Transparency | Real alpha | Real alpha | Real alpha |
| Size target / limit | – | 100 KB average *provisional* / 300,000 bytes | 14 KB average *provisional* / 40,000 bytes |

Q80 is conditional on visual review of the exact compressed output for
diagnostic clarity, including at row size. Q90 remains standard. A 512 px
rendition is experimental only. Keep it out of production and runtime files.

### Native resolution exceptions

The master is the original native PNG. Record its actual dimensions and
SHA-256 before processing. Enlarging, padding or super-resolution cannot
establish native detail. Record edits truthfully. Never substitute an
enlarged file for the native source. Check the archived original against
generation evidence. Metadata checks cannot detect an undisclosed resize.

A longest edge below 2,048 requires an individual owner decision before
`pending_approval` and throughout approval. There is no alternate minimum.
The CX-006 review queue confers no exception. Record only on the exact
production revision, using the [record schema](../../Tools/AssetContract/schemas/illustration-record.schema.json).

* Record `provenance.nativeSource` with width, height, sha256 and upscaled
  false. Required for an exception. Where present it must match the master
  at any size. Existing preferred-size records retain their original shape.
* Include `nativeException` with decision `approved_native_exception`,
  reviewerRole `human_owner`, named reviewedBy, reviewedDate and decisionFile
  naming a JSON file directly inside `Data/CatalogReview/IllustrationBatches/`.
  Save the owner's verbatim response in ownerReply. The retained decision
  file must contain the complete nativeException object, including the file
  name and findings, with no wrapper. Use one regular file per exception.
  The validator compares the parsed contents exactly. The human must confirm the
  attached findings after generation and candidate creation, by entry into
  pending_approval. The separate final approval is still required.
  Bind assetID, revision, native (the same nativeSource values), displaySHA256
  and thumbnailSHA256. New source or output bytes require new evidence.
* Include passed detailReview with findings on the diagnostic anatomy at
  native size, and passed deviceReview with physical device, OS and findings
  on the exact pair at row and page sizes. Retain the observation and original
  decision for human audit. A simulated plate alone is insufficient.
* This waives only the native-size preference. Keep all scientific evidence,
  anatomy, consistency, technical, colour, file and final approval gates.
  The record approval fingerprint also covers the entire exception object.
  The manifest carries no decision data. Production validates the record
  first and compares its runtime fields separately. Unexcepted fingerprints
  and historical processing identities are unchanged.

Why WebP and why these sizes: [OFFLINE_STORAGE.md](OFFLINE_STORAGE.md). WebP must be shown
to decode correctly on an iPhone before the first production batch; HEIC is the fallback.
Changing format changes the bytes, so it would need new approvals. That is why the test
collection comes first.

## 7. Composition and display

The canvas follows the animal. There is no fixed aspect ratio.

| `presentationGroup` | For | Width ÷ height |
|---|---|---|
| `landscape` | Most fish, turtles, sharks from the side | 1.1–3.0 |
| `elongated` | Eels, pipefish, barracuda | 2.5–4.0 |
| `upright` | Seahorses and others that hold themselves upright | 0.25–0.9 |
| `square` | Round or disc-shaped animals from the side | 0.8–1.25 |
| `dorsal` | Rays, flatfish and others drawn from above | Any |
| `complex` | Octopus, lobster, jellyfish: limbs or tentacles spread out | Any |

Pilot 09 adult lateral spotfin frogfish uses **landscape** for presentation.
Its anatomical group remains irregular. This rule is specific to that view.

**In the image**

- One whole animal. No text, border, scenery, baked-in background, or shadow outside the animal.
- Clear margin of 3–6% of the longest edge on every side, measured to the outermost fin,
  spine, antenna or tentacle. Trim the canvas to that, so animals look about the same size in a list.
- An animal longer than 4:1 is posed in a natural curve. A straight eel is unreadable at row size.
- Lateral views face left.
- No halo, fringe, or grey left from a removed background. Translucent animals keep partial alpha.
- **Check on `#000000`, `#1F0A33`, `#2E1445` and white.** The app is always dark. A black
  species must keep its outline through natural rim light, and a white or reflective one its
  detail. Never change a species' colours to gain contrast: if it can't be read, record that
  and Claude Code will give it a lighter plate in the app.

**In the app (CC-003)**

| Surface | Frame | Behaviour |
|---|---|---|
| Lists and dive rows | 44–72 pt square | Whole animal fitted and centred, 2–4 pt padding, thumbnail |
| Top result | 96 pt square | Same. Uses the display image above 256 px |
| Species page | About 361–408 pt wide, 280 pt high or more | Fitted, 16 pt padding, name below rather than over the animal |
| Comparisons (new) | Equal frames | Fitted, both at the same frame size; not to scale, and it says so |

Always aspect fit, never stretched or cropped. Today's photo views crop to fill; photos keep that.

## 8. Records and the runtime manifest

| | 1. Production record | 2. Approved production asset | 3. Runtime manifest | 4. Integration record |
|---|---|---|---|---|
| What | Full history of a species' illustrations | A revision in (1) whose state is `approved`, with its approval | What the app reads | What was put in the app and seen working |
| Where | `Records/<speciesID>.json` | Same file; no copy | `IllustrationManifest.json` | `Integration/<pass>.json` |
| Written by | Codex | The review tool, from the owner's decision | Generated by Claude Code | Claude Code |
| Schema | `illustration-record` | same | `illustration-manifest` | `integration-record` |

Nothing is copied by hand. The manifest is rebuilt from (1), and the validator recomputes
the approval, so an entry that differs from what was approved is refused.

**Manifest:** `schemaVersion` (1), `purpose`, `assetPackID`, `assetPackVersion`,
`catalogue` (pack ID, minimum and optional maximum `packVersion`), `styleVersion`, `assets`.

**Each asset:** `assetID`, `speciesID`, `scientificName` (snapshot), `assetType`, `variant`,
`primary`, `view`, `presentationGroup`, `styleVersion`, `revision`, `alternativeText`,
`display` and `thumbnail` (each `path`, `width`, `height`, `format`, `bytes`, `hasAlpha`,
`sha256`), `productionEligible`. Prompts, research, history and approver names don't ship.

- Entries are sorted by asset ID with fixed key order, so the same inputs give the same bytes.
- **`purpose`** is `production` or `example`. A production check rejects `example`
  documents, and a test fails if one is ever found under `DiveID/`.
- **Integrity:** each file's SHA-256. A bundled manifest is covered by the app's code
  signature; a downloaded one would need its own signed digest (not designed yet).
- **Alternative text** starts "Illustration of", gives the common name, and names a juvenile
  or subadult as one. The app also states that illustrations are AI-generated.
- **Schema version** changes only if an old reader would misread the file.

## 9. Lifecycle

| State | Meaning | Set by | To enter it |
|---|---|---|---|
| `requested` | Wanted, not started | Either agent or the owner, written by Codex | Species is in the catalogue |
| `researching` | Collecting sourced traits | Codex | – |
| `generating` | Producing images | Codex | Traits sourced |
| `candidate` | An image exists, checks unfinished | Codex | – |
| `revision_required` | Rejected by a check or the owner | Codex, or the owner's decision | A reason |
| `pending_approval` | Waiting for the owner | Codex | Every field filled, all three checks passed, validator clean |
| `approved` | A recorded human approval covers these exact bytes | The owner's decision, through the review tool | An approval |
| `integrated` | In the app's manifest | Claude Code, in (4) | Production check passes |
| `verified` | Seen correct in a built app | Claude Code, in (4) | Evidence: device, screens |
| `blocked` | Can't proceed | Either agent, in its own record | A reason |

```text
requested → researching → generating → candidate → pending_approval → approved → integrated → verified
                 ↑             ↑            │               │
                 └─────────────┴── revision_required ←──────┘
```

- A blocked revision resumes at the state it left. `approved` is final for that revision.
- **Rejection** returns the same revision to work. It was never approved, so its number is reused.
- **Replacement** starts a new revision at `generating`. The approved one stays approved,
  and in the app, until the new one has its own approval and is integrated.
- **Rollback:** the manifest is rebuilt from an earlier approved revision, still in
  `Approved/`. No new approval is needed because the bytes are the same.
- **A fault found in the app:** Claude Code records `blocked`, removes the entry if it
  misleads, and sends a request. It never edits a production record.

**Approval.** Only the owner approves; agents can't, and the validator rejects an agent's
name. Codex's tool writes a batch file with each image's fingerprint and a page showing it
beside the reference photo and distinguishing features. The owner replies naming the batch;
the tool stores that reply verbatim. The fingerprint covers the asset ID, variant, view,
revision, alternative text and both files' SHA-256. Change any and the approval no longer applies.

The owner also has the final say on art direction and on any exception to this contract.

## 10. Failures and fallback

Order for a species image: **approved illustration, then approved photo, then placeholder.**
A failure affects one image, never the catalogue, search or identification.

| Failure | The app | Diagnostic (Debug and Internal) |
|---|---|---|
| No illustration, or no manifest entry | Photo, else placeholder | None: normal |
| No manifest, or it can't be read | No illustrations | `manifestMissing`, `manifestInvalid` |
| Unknown `schemaVersion`, or catalogue out of range | No illustrations from that pack | `packIncompatible` |
| Entry for an unknown species, or a malformed entry | Skip that entry, keep the rest | `entryInvalid` |
| Not production eligible | Skip. The build check should have stopped it | `entryNotEligible` |
| Thumbnail missing or damaged | Scale the display image down | `thumbnailUnavailable` |
| Display image missing, damaged, unsupported or the wrong size | Photo, else placeholder | `imageUnavailable` |
| Variant not drawn | Primary with its true label, or nothing (section 3) | None: normal |
| Older revision than the catalogue expects | Show it: it is still approved | None |
| Optional pack not installed | Photo, else placeholder | None: normal |
| Update interrupted | Keep the previous complete pack; discard the partial one | `updateIncomplete` |

- Never show a photo as an illustration, an illustration as a photo, or a similar species as a stand-in.
- Illustration loading stays outside `BundleMarineSpeciesCatalogRepository.validate`, whose
  strictness protects required data. A missing `bundledImage` file still fails there, as
  now: that is a build error in required data, not optional art.
- Diagnostics are logged, without personal data, and never shown to divers.
- The build is strict where the app is tolerant: section 11's production check fails on any of these.

## 11. Validation

```bash
# Codex, before asking for approval: records, plus the candidate files
python3 Tools/AssetContract/contract.py records --files Data/SpeciesIllustrations/Candidates --state pending_approval
# Codex, before handing over: approved records and files
python3 Tools/AssetContract/contract.py records --files Data/SpeciesIllustrations/Approved
# Claude Code, before a build
python3 Tools/AssetContract/contract.py manifest DiveID/Resources/IdentificationPacks/Global/Illustrations/IllustrationManifest.json \
  --files DiveID/Resources/IdentificationPacks/Global/Illustrations --production --records Data/SpeciesIllustrations/Records
```

It needs only Python 3 and never changes a file. [Its README](../../Tools/AssetContract/README.md) lists the checks.

It can't judge a picture. Codex's own checks, recorded as `technical`, `anatomy` and
`consistency`, cover: the image decodes; colour space; clear margin; halo on the four
backgrounds; readable at 44 pt; fin, limb and marking counts against sources; separable from
species in `similarSpecies`; consistent with the approved set.

## 12. Compatibility

- `Creatures.json`, `bundledImage`, `imageAssetName` and record approvals don't change.
- Saved sightings, exports and backups don't change format. The app looks illustrations up
  by species ID as it draws, so old sightings gain them.
- An app without illustration support ignores the new folder.

## 13. Provenance and licence

- Species text comes from FishBase and SeaLifeBase under CC BY-NC 4.0. Facts may guide a
  drawing; list each source in `evidence`.
- **Photos may be looked at but not given to the generator**, until the owner decides
  otherwise ([D-CC-09](../../coordination/DECISIONS.md)). The validator refuses a record that lists one.
- `inputImages` lists every image given to the generator. An empty list states that none was.
- Never prompt with a living artist's or publisher's name or style, or copy a field guide's plate.
- 1,803 species have neither a colour nor a marking recorded, and 478 of those have no photo
  either. They need outside sources, or stay `blocked`. Don't guess.

## 14. Provisional until the test collection

| Value | Confirmed by | How |
|---|---|---|
| WebP decodes with correct colour and edges on iOS 18 | CC-003 | One licensed test drawing on an iPhone |
| 100 KB and 14 KB average size targets at standard Q90 | CX-005, CC-004 | Measured on about 12 approved illustrations |
| 1,024 px is sharp enough on the species page | CC-004 | Side by side on a 3x iPhone |
| 256 px thumbnails, 3–6% margin, group ratios | CC-004 | Lists at default and largest text size |
| Bundled count and later download packs | Owner, D-CC-11 | [OFFLINE_STORAGE.md](OFFLINE_STORAGE.md) |

**Changing this contract.** Codex proposes with a request. Claude Code edits this file, the
schemas and the validator together, and notes it below.

| Version | Change |
|---|---|
| 1.0 amendment, CX-006-R1 | Individual native exceptions under D-CX-04, compression roles and pilot 09 presentation |
| 1.0, CC-002 | Attribute variants instead of one name; `r` revisions; natural shapes instead of 4:3 and a square thumbnail; WebP; schemas and validator; integration records per pass; failure table |
| 0.1, CC-001 | First draft |
