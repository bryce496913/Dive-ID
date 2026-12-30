# Project roadmap

The only roadmap for Dive ID, first written in CC-001 (2026-12-26) by collecting what was
spread over `README.md`, `Docs/` and `Reports/`. Those files keep the detail; this one says
what is done, what is next and what depends on what.
[STATUS.md](../coordination/STATUS.md) has the current pass, and
[DECISIONS.md](../coordination/DECISIONS.md) the open questions.

## Where the project stands

Version 0.5 (build 3): an offline iPhone app for iOS 18 and later. It is ready for a small
TestFlight group; nothing in the repository records an upload.

**Finished**

- Description search over 4,798 approved species (and 165 drafts in Debug and Internal) (BM25 retrieval, then biological ranking),
  with abstention and capped confidence.
- Add Details: optional questions that refine a search. Since CC-007, one follow-up question at a time as well.
- Visual description, since CC-007C: choices of animal, shape, colours, markings and more, without typing.
- Global and four dive regions; field guide with filters; species pages with sources and credits.
- Dive Log: dives, sightings, editing, CSV and JSON export, backup import.
- "Was this right?" feedback, with consent, shared only by the diver.
- Licensed reference photos for 3,926 species: fetched, reviewed and credited. Shown until
  CC-002A, now archived.
- Export of every species, with one image request each ([exports/species](../exports/species/README.md)).
- Photo identification code (camera, crop, Vision matching) in every build since D-CC-86.
- Batch review with fingerprints, for records and photos.
- Physical iPhone validation of an earlier 0.5 build (2026-10-25).

## Outstanding application work

These predate the two-agent structure and are still wanted. They have no pass number yet;
the owner chooses the order. All belong to Claude Code unless marked.

| Work | State | Detail |
|---|---|---|
| Independent diver pilot | 0 of 12 accounts collected. Needs the owner to invite divers | [Collection](../Data/Evaluation/IndependentDiverCollection.md) |
| TestFlight upload and invitations | Prepared; owner's action | [TestFlight](TestFlight.md) |
| Device validation of the current regions and of builds since 2026-10-25 | Not run | [Device validation](DeviceValidation-2026-10-25.md) |
| Photo identification: select and freeze the evaluation photos, calibrate, run the held-out test, choose a model | The photo fetch it waited for has finished; both splits still have no species photos | [Model selection](PhotoModelSelection.md) |
| Photo identification: accuracy | **In Release since D-CC-86, for the owner's test.** Its gates haven't passed. Decide again before anyone else gets a build | [Plan](PhotoIdentificationPlan.md) |
| Record corrections: 8 carried Caribbean records and several missing traits | Listed for the owner's review | [Records to review](GlobalRankingImprovement.md#catalogue-records-to-review) |
| Two search cases that miss the top ten | Each lacks a trait in its record | [Global evaluation](GlobalPackEvaluation.md) |
| Core ML text search | Experimental, Debug only | [Ranking contract](HybridRankingContract.md) |

## Image direction

**Today:** no species has an image, so lists and pages are text. The app can show
illustrations as soon as approved ones exist. The earlier photos are archived, outside the app.

**Next:** a consistent set of AI-generated natural-history illustrations becomes the
species image, species by species. Photos stay in the archive as reference and as
identification data. The two never share a record field or a folder. See the
[asset contract](assets/ASSET_CONTRACT.md).

## Application workstream (Claude Code)

| Pass | Work | Status | Waits for |
|---|---|---|---|
| CC-001 | Repository audit and collaboration foundation | Complete, merged 2026-12-26 | – |
| CC-002 | Finalize asset contract and application requirements | Complete, merged 2026-12-26. Contract 1.0; Codex's comments partly in | – |
| CC-002A | Remove species photos from the app; export the whole catalogue | Complete, merged 2026-12-26 | – |
| CC-003 | Illustration loading and fallback support | Merged 2026-12-26. The Mac and iPhone checks, including WebP, are still to run, with CC-004's | – |
| CC-004 | Pilot collection in Debug builds, for the owner's device test. Unapproved: the art keeps its holds | Merged 2026-12-26. Mac and iPhone checks are still to run, with CC-004A's | – |
| CC-004A | Lionfish r3 in the pilot, and presentation trials, notes and export in the gallery | Merged 2026-12-27. Awaiting the owner's [iPhone review](assets/PILOT_REVIEW.md) | – |
| CC-004B | Stability review before the owner's device test: fixes, [testing guide](DEVICE_TESTING.md), [export format](assets/PILOT_REVIEW_EXPORT.md) | Merged 2026-12-27. The owner accepted the 20 pilots and the app's presentation (D-CC-37) | – |
| CC-005 | [Identification engine](IDENTIFICATION_ENGINE.md) rebuilt; what the catalogue lacks measured and ranked | Merged 2026-12-27. Tested on Linux. Not yet built in Xcode or timed on an iPhone | – |
| CC-006 | [Species evidence](SPECIES_ENRICHMENT.md) from FishBase, Wikipedia and hand research beside the records, for the search | Merged 2026-12-27. Tested on Linux. Nobody has reviewed the evidence | – |
| CC-007 | [Follow-up questions](GUIDED_IDENTIFICATION.md) on the results screen | Merged 2026-12-27. Not yet built in Xcode or tried on an iPhone | – |
| CC-007A | [More evidence](../Reports/Identification/CC-007A.md) for the search and the questions | Merged 2026-12-28. Accuracy targets not met | – |
| CC-007B | [Better questions, better use of the answers](../Reports/Identification/CC-007B.md) | Merged 2026-12-28. In use in the app. Two of the four targets met | – |
| CC-007C | [Visual description](VISUAL_IDENTIFICATION.md): identify by tapping colours, shapes and markings | Merged 2026-12-28. Not yet built in Xcode or tried on an iPhone | – |
| CC-007D | [Colour by body part](../Reports/Identification/CC-007D.md): more colour evidence, and better use of it, for all three ways to identify | Merged 2026-12-28. Not yet built in Xcode or tried on an iPhone | – |
| CC-007E | [Sharks, rays and invertebrates](../Reports/Identification/CC-007E.md): traits, questions and sourced evidence that tell them apart | Merged 2026-12-28. Not yet built in Xcode or tried on an iPhone | – |
| CC-007F | [Evidence checked, matches made stricter](../Reports/Identification/CC-007F.md), and one [device test plan](DEVICE_TESTING.md) for everything since CC-004B | Merged 2026-12-29. Not yet built in Xcode or tried on an iPhone | – |
| CC-007G | Debug candidates 003 to 073 and faster first use | Merged 2026-12-29. Not yet built in Xcode or tried on an iPhone | – |
| CC-007H | [Stabilisation](../Reports/Identification/CC-007H.md), a one-command Mac check and a short phone test | Merged 2026-12-29. **The Mac check and the phone test are the owner's next step** | – |
| CC-007I | [Corrections, and 165 staged invertebrates, sharks and rays](../Reports/Identification/CC-007I.md) | Merged 2026-12-29 | – |
| CC-007I.1 | [The 165 species in Debug and Internal](../Reports/Identification/CC-007I.1.md), identification checked with them, Codex batches 074 to 082 | Merged 2026-12-30. Not built in Xcode | The Mac check and the phone test |
| CC-007J | [25 mantis shrimps and 40 nudibranchs staged](../Reports/Identification/CC-007J.md), and the search that reads them | Merged 2026-12-30. **Not active** | The owner's decision on set 2 |
| CC-007K | [Every picture and tested feature in the production app](../coordination/handovers/claude/CC-007K.md) | Done on Linux, in review. Not built in Xcode | The Mac check and the phone test |
| CC-007L | Suggested: faults from the phone test, then set 2 into Debug and Internal, and the five answered corrections | Not started | Results from the Mac and the iPhone |
| CC-008 | Manifest generation and integration of **approved** art (planned as CC-005 until 2026-12-27) | Not started | Approved records from Codex. The validator exists; the tool that builds the manifest and copies files does not |
| CC-010 | Offline storage and image performance review (planned as CC-006 until 2026-12-27) | Not started | CC-004 for real measurements |
| CC-009 | Add accepted traits to the catalogue, in batches, and measure again | Not started | Research on the [enrichment queue](../Data/Identification/EnrichmentQueue.json), and the owner's acceptance of each trait |

The owner brought CC-004 forward as a development-only pilot, so it has its own importer. Approved
art will enter through CC-008's tool.

## Visual asset workstream (Codex)

| Pass | Work | Status | Waits for |
|---|---|---|---|
| CX-001 | Image pipeline and art direction foundation | Complete | Nothing |
| CX-002 | Generation templates and visual QA framework | Partial, dry runs only | CX-001 |
| CX-003 | Initial art direction concepts | Hybrid direction selected | CX-002; owner: reference-photo use (D-CC-09), storage (D-CC-12) |
| CX-004 | Selected art direction refinement | Hybrid B r1 and three studies reviewed | Technical and scientific holds remain |
| CX-005 | Representative species test collection | 20 review candidates, technical and scientific holds | CX-004, CC-002; owner: approver (D-CC-08), species (D-CC-13) |
| CX-005A | Pilot scientific review | 20 reviewed, 08 r3 visually selected | Human and specialist review pending, technical work deferred to CX-005B |
| CX-005B | Pilot presentation and technical review | Defaults accepted under D-CX-05 | Release holds remain |
| CX-006 | Production processing pipeline | Offline candidate pipeline tested on 20 pilots | CC-002, device and owner decisions pending |
| CX-007 | Asset validation tooling: picture checks (margin, halo, readability) | Not started | CC-002. Contract checks already exist in `Tools/AssetContract` |
| CX-008 | Catalogue illustrations | Underway, 20 accepted pilots and 715 new candidates | Scientific and technical review, CX-007 |

## What can run at the same time

- **Now:** Codex's work, starting from `exports/species/`. It needs nothing else from the application. Any outstanding
  application work above can run beside them.
- **After CC-002 merges:** CC-003 and CC-008 (with fixtures) beside CX-003, CX-004, CX-006 and CX-007.
- **Meeting points:** CC-002 (contract agreed), CC-004 (pilot art in the owner's app) and
  CX-008 (mass production starts only after the test collection works in the app).

## Known technical debt

| Item | Effect |
|---|---|
| GitHub CI runs no Swift | Swift failures are caught only if someone runs the Mac checks |
| A changed reference photo needs the photo index rebuilt on a Mac | A change to species data alone doesn't: `restamp.py` handles it |
| `Tools/SpeciesPhotos/README.md` links to `Docs/SpeciesPhotos.md` and names `Reports/SpeciesPhotoSizeProjection.json`; neither was ever committed | Dead references |
| Some photo-identification documents still describe 1,934 bundled photos | The gallery is now 3,926, so thresholds measured on the old one need recalibrating |
| The Git history is about 129 MB with no large-file storage | Limits how many images can be committed |
| An image that isn't SVG counts as a photo | The reason illustrations need their own manifest |
| SwiftUI screens compile only on a Mac | Linux tests cover the loading logic, not the views |
