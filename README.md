# Dive ID — v0.5 candidate

An iPhone prototype for offline written-description search, region selection,
results/species details, and persistent saved identifications. Requires **iOS 18+**.
The candidate uses marketing version **0.5**, build **2**. Build 2 exceeds the
previous repository build (1); TestFlight/App Store Connect distribution history
is unavailable and must be checked before any future distribution. Nothing is
submitted or published by this repository workflow.

**Working on this repository:** two AI agents share it. Start with the
[agent agreement](AGENTS.md), then the [roadmap](Docs/PROJECT_ROADMAP.md) and
[current status](coordination/STATUS.md).

## Current catalogue and availability

| Pack | Version | Bundled records | Human-reviewed | Publication-eligible | V05 gates (development, top10) |
| --- | ---: | ---: | ---: | ---: | --- |
| Caribbean | 3 | 8 | 2 | 2 | pass (16/16); retired region, development fixture only |
| Tropical Pacific (Experimental) | 3 | 1000 | 0 | 0 | pass (18/18); retired region, development fixture only |
| Global | 29 | 4963 | 4798 | 4798 | pass, opt-in (33/34; one positive case misses the top ten) |
| Tropical Atlantic Regions | 1 | 1094 | 1038 | 1038 | drawn from Global |
| Indo-Pacific Regions | 1 | 3670 | 3590 | 3590 | drawn from Global |
| Pacific Coast Regions | 1 | 604 | 564 | 564 | drawn from Global |
| Mediterranean | 1 | 361 | 330 | 330 | drawn from Global |

**Dive regions (owner decision, 2026-10-26).** The app offers Global and four regions
drawn from it: Tropical Atlantic Regions, Indo-Pacific Regions, Pacific Coast Regions and
Mediterranean. Each region lists Global record IDs (`Members.json`), so its records,
review status and search data are Global's, unchanged; Release shows only their approved
records, and a species that occurs in several regions is in each. Membership comes from
each record's FAO areas plus FishBase's country records, which split the Eastern Central
Pacific between Hawaii/Polynesia (Indo-Pacific) and the Americas' Pacific coast
(`Tools/FishBaseIntake/derive_regions.py`; rerun it after `publish_global.py`). Species
recorded only outside all four (for example the temperate North Atlantic) are in Global
alone. Caribbean and Tropical Pacific are **retired**: no build lists or opens them, and
their records are no longer in the app. They are development evaluation fixtures in
`DiveIDTests/Fixtures/IdentificationPacks/`, the source the catalogue tools read and write
(`Tools/CI/test_retired_packs.py` fails if either returns to the app). An install whose
stored region is retired sees "Dive region unavailable" with a one-tap suggestion
(Caribbean → Tropical Atlantic Regions, Tropical Pacific → Indo-Pacific Regions); nothing
changes until the person chooses. Saved identifications made in those regions keep
opening from their own snapshots.

**Global is the default for new installs and is available in Release** (owner decision,
2026-10-23), after every record it then had was approved in batch review. Those 4,798 are
what Release shows. **165 more are drafts** (sea stars, sea anemones, hermit crabs, ten sharks and
rays; owner decision, 2026-12-30): Debug and Internal only, until [batch 22](Reports/GlobalReview/batch-22-g1-df0e0406c991.html)
is approved. Its latest opt-in evaluation, with the evidence engine (2026-12-28), runs the 34 positive V05 cases against all 4,798 records
([report](Docs/GlobalPackEvaluation.md#caribbean-species-in-global-2026-10-23),
[raw results](Reports/GlobalPackEvaluation.json)):

| Global, 4,798 records | Candidate recall | First | Top three | Top ten | No-match | Confidence compliance |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| As written | 34/34 | 27/34 | 31/34 | 33/34 | 6/6 | 46/46 |

All applicable aggregate gates pass (region conflict does not apply to a single
worldwide pack). One positive description still misses the top ten, because the
record lacks the described trait (listed for review in
[GlobalRankingImprovement.md](Docs/GlobalRankingImprovement.md#catalogue-records-to-review)):
`v05-05-paraphrase` (Red Lionfish, Caribbean).

On all 116 development cases (the V05 cases plus the benchmark's development split),
the previous engine puts the expected species first in 69 of 90 identification
cases on Global (the evidence engine: 74 in CC-005, 78 in CC-006, 77 since CC-007A), up from 52 before the 2026-10-27 changes
([GlobalRankingImprovement.md](Docs/GlobalRankingImprovement.md),
[raw results](Reports/GlobalProductionRankingDevelopment.json)). Those changes were made
while looking at these cases, so the independent diver pilot remains the real test.

**Independent diver pilot: 0 collected / 0 curated / 0 evaluated** (target 12 Global
accounts). *Collected* counts qualifying submissions imported by
`Tools/Evaluation/import_feedback.py` into the private holdout; *curated* counts those
with a curator label from independent evidence; *evaluated* counts those in a frozen
evaluation run. Update these numbers by hand from the importer's counts and the
custodian's records; never from engine results. In-app collection is described in
[IndependentDiverCollection.md](Data/Evaluation/IndependentDiverCollection.md#in-app-collection-revision-2026-10-28).

> **These results are not independent evidence and not publication approval.**
> The 34 cases are development cases that influenced the implementation, not a
> holdout; independent diver testing is still needed. Passing the search gates
> approves no record; Global's records are approved by the recorded batch decisions.

To test the app on an iPhone, follow [the testing guide](Docs/DEVICE_TESTING.md). The older Release checklist is in [V05CandidateValidation.md](Docs/V05CandidateValidation.md#release-device-checklist-prepared-2026-10-22-unexecuted).

- **Caribbean:** Bryce approved Atlantic Blue Tang and Queen Angelfish on October 12, 2026.
- **Global:** Bryce approved all 20
  [current-content batches](Docs/GlobalBatchReview.md#current-content-review-2026-10-23)
  on October 23, 2026, all recorded as individually reviewed on Bryce's statement that
  he reviewed every entry (`--all-individually-reviewed`). 4,792 of those approvals
  still hold; the other two, Graceful shark and Silky shark, lapsed when their wrong
  "Grey/Gray reef shark" aliases were removed, and he approved them again on October 26,
  2026 in [batch-18-rereview](Docs/GlobalBatchReview.md#owner-additions-2026-10-23),
  individually reviewed. He approved the four sharks and rays he asked for (Whitetip reef shark,
  Grey reef shark, Zebra shark, Reef manta ray;
  [batch-21](Docs/GlobalBatchReview.md#owner-additions-2026-10-23)) the same day, each
  individually reviewed. Approval of the Global copies does not carry over to the
  regional packs.
- **Release** exposes 4,798 records, all of Global's approved ones; the four regions show subsets of
  them. Tropical Pacific and Caribbean are retired regions. Bryce opened Global's
  pack-level Release gate (`GlobalRegion.swift`) on October 23, 2026. New installs start
  in Global; a stored region selection is kept, and a retired one is offered its
  replacement.
- **Debug** permits all 4,963 development records: Global's, with its 165 drafts,
  listed in Global and its regions. Only tests open the retired Caribbean (8) and
  Tropical Pacific (1,000) packs, from their fixtures; no build lists or bundles them.

Saved identifications remain accessible independently of search access.
Global species text comes from FishBase and SeaLifeBase (release v26.06, CC BY-NC 4.0).
The app credits both on its Data Sources and Credits screen and links each species
to its source page. The description search also uses facts from Wikipedia in five languages (CC BY-SA 3.0),
credited there too.
Do not add `DEBUG` to Release, promote synthetic fixtures, or treat search quality
as human publication approval.

The production engine is the **evidence engine** (since 2026-12-27): it reads the
description into separate observations, compares them with every species' recorded traits, and
shows at most ten matches, or says when there isn't enough to go on. The engine before it (BM25
retrieval of 50 candidates plus biological ranking) stays in the app as the fallback.
[How it works, how it compares and how to switch back](Docs/IDENTIFICATION_ENGINE.md);
[what the catalogue lacks](Reports/Identification/TraitCoverage.md). Since CC-006 the search also
reads evidence from FishBase, SeaLifeBase and Wikipedia kept beside the records
([how](Docs/SPECIES_ENRICHMENT.md)); it changes no record and nobody has reviewed it species by species.
Scores describe relative
clue similarity, not calibrated probabilities or confirmed identifications. Catalogue
coverage is incomplete; source transcriptions and some biological fields still
need review. See [source review](Docs/CataloguePublicationReview.md).

## Features and limits

- Description search and bundled catalogue access work without a network or account.
- Region selection chooses an available local pack; there are no pack downloads.
- Results/details retain their temporary session during detail/back navigation;
  finished flows release it. Remaining temporary sessions have a hard limit of 16.
- **Add details** (on description results, prominent when results are close, limited or
  empty) asks optional, neutral questions about body shape, markings, size, where it was
  and what it was doing, each with Not sure and Clear. Options are the same fixed list
  for every search, and each one is a word the parser reads as that trait. Questions the
  current candidates differ on come first; ones the description already answers come
  last. The description is never edited: answers are stored separately
  (`IdentificationContext.refinement`) and weighed beside it by the same engine, ranking,
  confidence cap, region and abstention rules. An answer the description already gives
  isn't added again. One that disagrees is used instead of the described clue, flagged, and
  keeps every match at possible. A refined search is a new session. Refining again
  replaces it (the older request is cancelled), and Back returns to the first results.
  Saved sightings keep the refinement, and so do exports (CSV column
  `observation_details_added`) and backups.
- **Guided questions** (on description results, above the matches) ask one short question at
  a time, chosen for the species still in the running, and update the list in place. Always
  optional, with Not sure and Skip; every answer can be changed or removed.
  [How it chooses, and how well it works](Docs/GUIDED_IDENTIFICATION.md).
- **Build a Visual Description** (Home) identifies by tapping: animal, shape, colours, markings, features, size,
  place, behaviour and depth. The choices are evidence for the same engine, never turned into text, and can be
  combined with a written note and follow-up questions. Saved sightings, exports (CSV column `visual_description`)
  and backups keep them. [What each choice means, and its limits](Docs/VISUAL_IDENTIFICATION.md).
- **Dive Log** (Home → Dive Log, formerly Saved Identifications): dives newest first
  (date, site, region, maximum depth, sighting count, first illustration), then unassigned
  sightings. Add or edit a dive; only the date is required, and depth, temperature and
  visibility are entered in metres/°C or feet/°F (a setting that defaults from the
  locale) and stored with their units. Deleting a dive keeps its sightings unassigned
  unless you choose to delete them too. Opening a sighting shows the saved detail.
- **Edit a sighting:** a sighting opened from the Dive Log shows Your sighting (dive,
  depth, notes) with Edit. Change the notes, set or clear the depth (blank is unknown;
  0 is the surface; stored in the units entered), or move it to another dive or to no
  dive. The change is checked and written in one step: a failed save keeps the edits
  on screen, a dive deleted meanwhile is reported, and nothing else about the
  sighting (ID, species snapshot, time, photo references, cautions) changes.
- **Add to dive:** after saving an identification from search or the field guide, add
  it to today's dive, pick another dive, create a new one, or skip.
- **Export** the whole log or one dive through the share sheet, after a preview of the
  row count: CSV with one row per sighting and its dive's fields (RFC 4180 quoting;
  fields that would start a spreadsheet formula get a leading apostrophe) or JSON
  with every field.
- **Import Backup** (Dive Log toolbar) restores a JSON export (format `diveid-dive-log`,
  schema 1). The whole file is checked first (version, fields, IDs, dates, depths, each
  sighting filed under the dive it names, plain picture file names, 50 MB at most);
  any problem imports nothing and says why. A preview lists new dives and sightings,
  records already in the log, and conflicts; nothing is written until Import. Records
  match by ID only: identical ones are skipped, so a repeat import adds nothing; an ID
  already in the log with different details keeps the log's record and is reported,
  and a conflicting dive's sightings are not added. Different IDs are never merged.
  The import is one atomic write. Backups carry no photos: species pictures come from
  the installed app, and photo-search sightings keep only which reference matched.
- **Field Guide:** browse the catalogue by animal group and ocean region, with a name
  filter; saving from a species page needs no search.
- **"Was this right?"** after a search saves the diver's answer on the device, with
  separate optional consents; Share my feedback (Data Sources and Credits) exports
  consented records only. Nothing is sent automatically.
- Saved sightings and dives use one persistent JSON file (schema 3) and include a
  species snapshot. Initialization/write failures expose an error and retry path,
  never a silent memory-only success. Unreadable storage is not automatically reset.
- **Photo identification is unavailable.** The home action is disabled and says
  “Coming later”; image preparation code is not an identification model.
- **Core ML search is experimental** and Debug-only. It is a fallback used only when
  BM25 finds nothing: BM25 results are never changed, and fallback results are
  limited-information similarity matches above a frozen cutoff
  ([calibration](Docs/HybridRankingContract.md#semantic-calibration)). The default
  remains BM25. The Debug strip says whether a search was served by BM25 or by the
  semantic fallback.
- **Species images:** none yet, so lists and species pages are text. The app is ready to
  show illustrations as they are approved ([loader](Docs/assets/ILLUSTRATION_LOADER.md),
  [contract](Docs/assets/ASSET_CONTRACT.md)). The 3,926 photos
  shown before 2026-12-26 are [archived](archive/legacy-species-images/README.md) and still
  serve photo recognition. Every species is exported for illustration in
  [exports/species](exports/species/README.md).

## Build an iPhone app

To send a Release build to testers, see [TestFlight.md](Docs/TestFlight.md).

Open **`DiveID.xcodeproj`**, select the shared **DiveID** scheme and an iOS 18+
iPhone simulator or connected iPhone. Physical installation needs an authorized
development team and provisioning. GitHub CI does not build the app (its hosted Xcode
could not); build and test it locally, and before merging app changes run
`Tools/CI/local_xcode_checks.sh` on a Mac with Xcode. It validates Debug, Release and
Internal settings, runs the unit and UI tests on a simulator, builds Release and
Internal, and checks the instrumentation boundary.

```sh
open DiveID.xcodeproj
xcodebuild -project DiveID.xcodeproj -scheme DiveID -showdestinations
```

**Build configurations.** The shared scheme runs and archives **Release**, and tests **Debug**. Every
build holds 736 [illustrations nobody has approved yet](Docs/assets/PILOT_ILLUSTRATIONS.md) (98 MB), a gallery to
[review them](Docs/assets/PILOT_REVIEW.md), photo identification and the app health report (owner decision, D-CC-86).

| Configuration | Catalogue | Optimized | `DEBUG` | Bundle ID / name |
| --- | --- | --- | --- | --- |
| Debug | all development records | no (`-Onone`) | yes | `com.brycecameron.DiveID` / Dive ID |
| Release | publication-eligible only | `-O`, whole module | no | `com.brycecameron.DiveID` / Dive ID |
| Internal | all development records | `-O`, whole module | no (`DIVEID_INTERNAL`) | `com.brycecameron.DiveID.internal` / Dive ID Internal |

**Internal** is for measuring packs that hold drafts on an iPhone at
Release-like speed. It installs beside the Release app, never replaces it, shows an
"Internal build" banner on every screen, uses the production BM25 engine and has no
Core ML opt-in. It is not a distribution build and its results are not Release
results. Select it with Product → Scheme → Edit Scheme… → Run → Build Configuration,
or `xcodebuild -configuration Internal`. CI checks its settings from the project file
(`Tools/CI/static_xcode_settings.py`); `local_xcode_checks.sh` builds it.

Do not open `Package.swift` expecting an app destination. SwiftPM builds the
portable core and test resources, including the catalogues; it excludes the
SwiftUI application entry point and feature views. A successful SwiftPM build
is not evidence that the iOS app was built, installed or exercised.

See [candidate validation](Docs/V05CandidateValidation.md) for exact simulator,
Release and device checks, independent test stages, and an iPhone measurement
worksheet. No actual iPhone latency or memory measurement is currently available.

## Required portable checks

```sh
python3 -m pip install -r Tools/TropicalPacificWorkbook/requirements.txt \
  -r Tools/CatalogImport/requirements.txt
suite_failures=0
for suite in TropicalPacificWorkbook CatalogImport CatalogReview GlobalMarineImport FishBaseIntake SpeciesPhotos SemanticSearch/tests CI Evaluation AssetContract SpeciesExport PilotIllustrations Identification Expansion; do
  python3 -m unittest discover -s "Tools/$suite" -p 'test_*.py' -v || suite_failures=1
done
test "$suite_failures" = 0
swift test
swift test -c release
python3 Tools/Evaluation/run_v05.py --configuration debug
```

GitHub CI runs only the Python suites (including a project-file check that Release never
defines `DEBUG` or `DIVEID_INTERNAL`) and requires them to succeed. Since 2026-11-04 it
runs no Swift: run `swift test` here and `Tools/CI/local_xcode_checks.sh` on a Mac with
Xcode before merging, since nothing on GitHub will catch a Swift failure. The shell loop runs all thirteen suites and aggregates
their status; every command keeps a nonzero exit status on failure, and
`run_v05.py` returns the evaluation test's status.

The 46-case v0.5 development evaluation (fixture v2) passes every gate on the
regional packs ([report](Reports/V05DevelopmentEvaluation.json), refreshed
2026-12-27 for the evidence engine and CC-006's evidence).
With the production engine:

- **Development (the 8 Caribbean + 1,000 Tropical Pacific fixture records):** candidate recall
  34/34, top1 30/34, top3 33/34, top10 34/34, no-match 6/6, region conflicts 4/4,
  confidence 46/46.
- **Release (each case in its retired region's replacement: Caribbean cases in Tropical
  Atlantic Regions, 1,039 approved records; Tropical Pacific cases in Indo-Pacific Regions,
  3,592):** all 46 cases are eligible, giving candidate recall 34/34, top1 26/34,
  top3 32/34, top10 33/34, no-match 6/6, region conflicts 4/4, confidence 46/46. Release
  asserts the production engine's gates, not each case: one positive case misses its rank
  limit (`v05-10-paraphrase` misses the top ten, as in Global). The structured full-pack
  comparison engine is reported only.

Its descriptions are synthetic and v2 was written after v1 results were seen, so
this is development evidence, not independent diver holdout data or publication
approval. The first run's failures and the remaining limitations are in
[V05DevelopmentEvaluation.md](Docs/V05DevelopmentEvaluation.md). The legacy
100-case benchmark includes an opt-in frozen cohort; routine tests leave it closed.

## Rebuild catalogue data

```sh
python3 Tools/CatalogReview/regenerate_caribbean.py
python3 Tools/CatalogImport/import_tropical_pacific.py
python3 Tools/CatalogReview/prepare_source_review_pass.py
python3 Tools/CatalogReview/prepare_review_batch.py
python3 Tools/CatalogReview/verify_source_review_reproducibility.py
python3 Tools/FishBaseIntake/publish_global.py   # Global: drafts plus recorded batch approvals
python3 Tools/FishBaseIntake/derive_regions.py   # the four regions drawn from Global
python3 Tools/PhotoIndex/restamp.py              # name the new species file in the photo index
python3 Tools/SpeciesExport/export_species.py    # exports/species, for illustration
python3 Tools/Identification/enrich.py build     # the search evidence, for the new records
python3 Tools/Identification/audit_traits.py     # coverage and the research queue
swift run -c release photo-index                 # only if a reference photo changed (Mac only)
```

Global approvals come only from batch decisions recorded with
`Tools/CatalogReview/global_batches.py record` ([batch review](Docs/GlobalBatchReview.md)).
`publish_global.py` marks a record verified only while its content matches the
approved fingerprint.

Use the validated overlay/import inputs rather than editing generated records.
Stable IDs, original provenance and named human review decisions must survive
regeneration. See [Pacific import documentation](Docs/TropicalPacificCatalogue.md)
and [candidate readiness record](Reports/V05CandidateReadiness.json). Publication
approval and on-device readiness are separate from import/build success.
