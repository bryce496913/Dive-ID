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

- Description search over 4,798 approved species (BM25 retrieval, then biological ranking),
  with abstention and capped confidence.
- Add Details: optional questions that refine a search.
- Global and four dive regions; field guide with filters; species pages with sources and credits.
- Dive Log: dives, sightings, editing, CSV and JSON export, backup import.
- "Was this right?" feedback, with consent, shared only by the diver.
- Licensed reference photos for 3,926 species: fetched, reviewed and credited. Shown until
  CC-002A, now archived.
- Export of every species, with one image request each ([exports/species](../exports/species/README.md)).
- Photo identification code (camera, crop, Vision matching) in Debug and Internal builds only.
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
| Photo identification: Release decision | Stays off until the gates pass and the owner agrees | [Plan](PhotoIdentificationPlan.md) |
| Record corrections: 8 carried Caribbean records and several missing traits | Listed for the owner's review | [Records to review](GlobalRankingImprovement.md#catalogue-records-to-review) |
| Three search cases that miss the top ten | Each lacks a trait in its record | [Global evaluation](GlobalPackEvaluation.md) |
| Core ML text search | Experimental, Debug only | [Ranking contract](HybridRankingContract.md) |

## Image direction

**Today:** no species has an image. All 4,798 show a placeholder symbol. The earlier photos
are archived, outside the app.

**Next:** a consistent set of AI-generated natural-history illustrations becomes the
species image, species by species. Photos stay in the archive as reference and as
identification data. The two never share a record field or a folder. See the
[asset contract](assets/ASSET_CONTRACT.md).

## Application workstream (Claude Code)

| Pass | Work | Status | Waits for |
|---|---|---|---|
| CC-001 | Repository audit and collaboration foundation | Complete, merged 2026-12-26 | – |
| CC-002 | Finalize asset contract and application requirements | Complete, merged 2026-12-26. Contract 1.0; Codex's comments partly in | – |
| CC-002A | Remove species photos from the app; export the whole catalogue | Complete, awaiting owner review | – |
| CC-003 | Illustration loading and fallback support | Not started | CC-002A. Can use a test drawing. First step: prove WebP on an iPhone |
| CC-004 | Approved test collection integration | Not started | CC-003, CC-005, and CX-005 approved |
| CC-005 | Manifest generation and integration | Not started | CC-002. The validator exists; the tool that builds the manifest and copies files does not |
| CC-006 | Offline storage and image performance review | Not started | CC-004 for real measurements |

CC-005 is needed before CC-004: the test collection enters the app through its tool.

## Visual asset workstream (Codex)

| Pass | Work | Status | Waits for |
|---|---|---|---|
| CX-001 | Image pipeline and art direction foundation | Complete | Nothing |
| CX-002 | Generation templates and visual QA framework | Partial, dry runs only | CX-001 |
| CX-003 | Initial art direction concepts | Hybrid direction selected | CX-002; owner: reference-photo use (D-CC-09), storage (D-CC-12) |
| CX-004 | Selected art direction refinement | Hybrid B r1 and three studies reviewed | Technical and scientific holds remain |
| CX-005 | Representative species test collection | 20 review candidates, technical and scientific holds | CX-004, CC-002; owner: approver (D-CC-08), species (D-CC-13) |
| CX-006 | Production processing pipeline | Not started | CC-002 |
| CX-007 | Asset validation tooling: picture checks (margin, halo, readability) | Not started | CC-002. Contract checks already exist in `Tools/AssetContract` |
| CX-008 | First production batch | Not started | CX-005 to CX-007, CC-004, CC-006; owner: species without evidence (D-CC-14) |

## What can run at the same time

- **Now:** Codex's work, starting from `exports/species/`. It needs nothing else from the application. Any outstanding
  application work above can run beside them.
- **After CC-002 merges:** CC-003 and CC-005 (with fixtures) beside CX-003, CX-004, CX-006 and CX-007.
- **Meeting points:** CC-002 (contract agreed), CC-004 (first approved art in the app) and
  CX-008 (mass production starts only after the test collection works in the app).

## Known technical debt

| Item | Effect |
|---|---|
| GitHub CI runs no Swift | Swift failures are caught only if someone runs the Mac checks |
| A changed reference photo needs the photo index rebuilt on a Mac | A change to species data alone doesn't: `restamp.py` handles it |
| `Tools/SpeciesPhotos/README.md` links to `Docs/SpeciesPhotos.md` and names `Reports/SpeciesPhotoSizeProjection.json`; neither was ever committed | Dead references |
| Some photo-identification documents still describe 1,934 bundled photos | The gallery is now 3,926, so thresholds measured on the old one need recalibrating |
| The species page and result cards crop images to fill their frame, and result cards decode the full image | Fine for 400-pixel photos; both must change for illustrations (CC-003) |
| The Git history is about 129 MB with no large-file storage | Limits how many images can be committed |
| An image that isn't SVG counts as a photo | The reason illustrations need their own manifest |
| Photo code paths (loader, thumbnail cache, "Has photo" filters) have nothing to show | Kept for CC-003 to reuse or remove |
