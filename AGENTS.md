# Dive ID: shared agent agreement

This file is the canonical agreement for both agents, Claude Code and OpenAI Codex.
`CLAUDE.md` imports it and adds only Claude-specific notes. Process detail is in
[Docs/AGENT_WORKFLOW.md](Docs/AGENT_WORKFLOW.md); the image interface is in
[Docs/assets/ASSET_CONTRACT.md](Docs/assets/ASSET_CONTRACT.md).

## Project objective

- Maintain a high-quality, offline marine species identification app for iPhone.
- Preserve scientific accuracy and identification usefulness.
- Support consistent, professionally designed species imagery.
- Keep the existing offline behaviour and performance goals.
- Preserve data provenance and attribution.

Bryce is the owner. Only a named human approves species records, photos or
illustrations; an agent never does, and never infers an approval.

## Ownership

**Claude Code: the application**

- Application architecture, source code, UI and UX.
- Species database architecture, species data, importers and migrations.
- Search, filtering, identification algorithms and identification functionality.
- Application-side image loading, caching, manifest consumption and offline behaviour.
- Performance, application tests, builds and release preparation.
- The authoritative species export and the initial image request data
  (`Tools/SpeciesExport`, `exports/species`), with their quality reports.
- Integration of approved visual assets.
- The existing reference-photo pipeline and photo-identification datasets
  (`Tools/SpeciesPhotos`, `Tools/PhotoIndex`, `Tools/PhotoModels`, `Data/SpeciesPhotos`,
  `Data/PhotoIndex`, `Data/PhotoEvaluation`). They are identification data, not illustrations.

**Codex: the species illustrations**

- AI-generated species illustrations, visual style and art direction documentation.
- Research for each illustration, generation progress, candidates and revisions.
- Species illustration prompts and image generation templates.
- Illustration processing: background transparency, composition, optimization, export, thumbnails.
- Visual consistency checks and anatomical illustration checks.
- Illustration production metadata, generation reports and production tooling.

**Shared: agree before changing**

- The asset contract and the species-to-asset mapping.
- Project decisions, cross-agent dependencies and integration acceptance criteria.
- Project status.

"Shared" never means both agents edit the same lines. Every shared file has one editor
per section, listed in
[AGENT_WORKFLOW.md](Docs/AGENT_WORKFLOW.md#who-edits-which-file). A path no one owns there
belongs to Claude Code until a decision says otherwise.

`Data/GlobalMarine/Codex_Expansion4000_Processing_Prompt.md` is a historical prompt from
before this agreement. It does not give Codex ownership of species data.

## Working rules for both agents

Before starting:

1. Read this file, and any `AGENTS.md` or `CLAUDE.md` nested in the directories you will touch.
2. Read `README.md` and the documentation relevant to the task.
3. Read [coordination/STATUS.md](coordination/STATUS.md), the other agent's latest handover
   and the requests addressed to you in `coordination/requests/pending/`.
4. Check the working tree and current branch. Uncommitted changes you didn't make belong
   to someone else: leave them alone.

While working:

- Work within your ownership. Don't edit the other agent's files unless the owner
  authorizes it or an agreed handover requires it. Otherwise write a request.
- Preserve unrelated user and agent changes. Never discard another agent's uncommitted work.
- Avoid destructive Git operations: no force-push to shared branches, no `reset --hard`,
  `clean` or `checkout` over work that isn't yours.
- Stage files by name. Never stage unrelated changes. Avoid broad formatting changes.
- Use a separate branch, and a separate worktree when both agents run on one machine.
- Prefer small, targeted changes. Keep public interfaces and backwards compatibility where practical.
- Don't add dependencies, change production infrastructure or touch secrets without
  explicit authorization.
- Record cross-agent dependencies in a handover or request file. Neither agent can see the
  other's conversation: if it isn't in the repository, it wasn't communicated.
- Report blockers, failures and unresolved issues accurately. Never claim a test or review
  that didn't happen; say what couldn't be run and why.

Before finishing:

- Run the relevant checks. Portable ones are in `README.md` under "Required portable checks".
- Update your own section of `coordination/STATUS.md` and write a handover for the pass
  from [the template](coordination/handovers/TEMPLATE.md).
- Do the cleanup pass below and include its report.

## Illustration assets

| | |
|---|---|
| Contract, version 1.0 | [Docs/assets/ASSET_CONTRACT.md](Docs/assets/ASSET_CONTRACT.md). Read it before touching an illustration |
| Schemas, examples, validator | `Tools/AssetContract/` (Claude Code) |
| Production records and approved files | `Data/SpeciesIllustrations/Records/` and `Approved/` (Codex) |
| Runtime manifest and packaged files | `DiveID/Resources/IdentificationPacks/Global/Illustrations/`, generated by Claude Code's tool, never by hand |
| Integration records | `Data/SpeciesIllustrations/Integration/` (Claude Code) |

- **Approval:** each revision needs its own recorded human approval, covering its exact bytes.
  An approved revision stays in use until its replacement is approved.
- **Before a batch is handed over,** Codex runs
  `python3 Tools/AssetContract/contract.py records --files Data/SpeciesIllustrations/Approved`
  with no errors, and the handover lists the asset IDs and revisions, the validator's output
  and the decision file.

## Species export and image requests

`exports/species/` holds every species in the app, one primary image request each, and the
known gaps in the data. [Its README](exports/species/README.md) explains the files.

- **Codex starts from these files** and may consult other reliable sources. It doesn't edit
  them or the species database. A wrong or missing fact becomes a request to Claude Code
  (see [Requests](Docs/AGENT_WORKFLOW.md#requests)), with its source.
- **The queue is input, not progress.** Progress lives only in
  `Data/SpeciesIllustrations/Records/`. The export never writes there, and Claude Code never
  resets it.
- **After any change to the species data,** Claude Code runs
  `python3 Tools/SpeciesExport/export_species.py`. It lists new, changed and removed species,
  and illustrations whose species changed. Put that list in the handover.
- **No species record gets an image.** Every `bundledImage` stays null: the publishing tool
  and CI refuse one. Don't bring back the photos in `archive/legacy-species-images/`, and
  don't move them into `DiveID/`.

## Rules that protect identification

- An illustration is never a source of truth for a species' characteristics. Facts flow
  from sourced records to illustrations, never back.
- Illustrations never enter `bundledImage`, the photo index, reference photos, training
  photos or evaluation sets. The
  [contract](Docs/assets/ASSET_CONTRACT.md#1-three-separate-image-categories) explains what breaks if they do.
- No photo, attribution record or source record is destroyed to make room for an
  illustration. The owner had the species photos removed from the app on 2026-12-26
  (CC-002A); the files and their credits are in `archive/legacy-species-images/`.
- Only an illustration with a recorded human approval may enter the app. Candidates stay
  outside `DiveID/`, because Xcode bundles everything in that folder.
- One exception, for the owner's own testing: candidates the owner has authorized may show in
  **Debug** builds through [Tools/PilotIllustrations](Docs/assets/PILOT_ILLUSTRATIONS.md). They
  stay unapproved. Release and Internal must never contain them.
  - Authorized so far: the 20 pilots, and CX-008 batches 001 to 073 as merged by PR 203
    ([D-CC-68 and D-CC-69](coordination/DECISIONS.md)). Nothing else: a new batch, or a new revision of an
    authorized species, needs the owner's word first.
  - An authorization is for looking at. It approves no science, no artwork, no technical
    exception and no release, and it changes no review outcome.
  - Codex delivers in `Reports/IllustrationReview/CX-008/` and keeps every production record.
    Claude Code imports the exact bytes and never edits, recompresses or makes a file.
    [The whole path, step by step](Docs/assets/ILLUSTRATION_INTEGRATION.md).

## Codex notes
For illustration work read Docs/assets/MASTER_STYLE.md and art-pipeline/AGENTS.md. Preserve the owner-selected hybrid direction and inspect the designated master before generation.

For every code change, push a review branch and open or update a GitHub pull request targeting `main` for owner review. Leave merging to the owner.

Codex reads this file directly, so its own guidance is here.

Codex's primary role is the illustration pipeline above. It may still be asked to debug,
test or review application code. When it is:

- For a review-only request, change no files. Report concrete issues with file references,
  put correctness and security above style, and separate confirmed defects from possible risks.
- Review Claude Code's work independently rather than assuming it is correct. Don't undo an
  architectural decision because you prefer another; flag the concern and the tradeoffs.
- For an authorized fix, reproduce the bug first when possible, keep the fix minimal, add a
  regression test where practical, and don't rewrite working modules or propose refactors
  without demonstrated value.
- A finding in code Codex wasn't asked to fix goes into a request to Claude Code.

A completion report covers: bugs or risks found, changes made, tests run and their
outcomes, remaining failures, and recommended next steps.

# Mandatory Agent Cleanup Policy

## Objective

Keep the local development environment clean, efficient, and storage-conscious, especially on macOS Apple Silicon.

All coding agents (Codex, Claude Code, and other automated developers) must follow this policy.

## 1. Cleanup After Every Task

After completing coding, building, debugging, or testing, perform a cleanup pass before providing the final task summary.

Remove temporary artifacts created during the task when they are no longer required, including:

- Temporary scripts and debugging files.
- Temporary logs and diagnostic output.
- Disposable test databases and test fixtures.
- Temporary screenshots and generated test media not required for review.
- Temporary downloaded files and extracted archives.
- Disposable simulator or testing artifacts.
- Task-specific temporary build directories.
- Python `__pycache__` directories and `.pytest_cache` when safe.
- Other clearly identified disposable files generated during the task.

Only remove files when their purpose, ownership, and disposability are established.

## 2. Protect Important Files

NEVER automatically delete:

- Source code or application assets.
- `.env` files, credentials, certificates, or provisioning profiles.
- Dependencies or package directories required for development.
- Package lockfiles.
- Production or development databases containing persistent information.
- User-generated files.
- Git repositories, branches, commits, or stashes.
- Test results required to diagnose unresolved failures.
- Shared caches, environments, or build outputs potentially being used by another process or agent.

Never use broad, unverified recursive deletion commands.

Do not delete files merely because Git ignores them.

## 3. macOS and Xcode Cleanup

For Swift, SwiftUI, or Xcode projects:

- Identify task-specific DerivedData directories.
- Remove only disposable build outputs created for the task that are no longer in use.
- Preserve active Xcode simulator environments.
- Do not delete simulators, runtimes, signing assets, or archives automatically.
- Do not erase global Xcode caches.
- Avoid leaving unnecessary `.xcresult` bundles or test recordings.
- Preserve diagnostic artifacts associated with unresolved issues.

For Node.js, Python, and web projects:

- Remove disposable test outputs and temporary build artifacts.
- Preserve active virtual environments and installed dependencies.
- Do not automatically delete `node_modules`, `.venv`, or global package caches.
- Preserve generated files required by the development workflow.

## 4. Process and Environment Safety

Before cleanup:

1. Identify files created during the current task.
2. Confirm they are no longer needed.
3. Check that another agent, build, test, or application process is not using them.
4. Prefer targeted deletion rather than broad directory cleanup.
5. Avoid deleting files outside the current project or explicitly designated temporary workspace.

When file ownership or safety is uncertain, leave the file intact and report it.

## 5. Storage Efficiency

During development:

- Prefer reusing existing build and dependency environments.
- Store temporary artifacts in clearly identified task-specific directories.
- Avoid creating unnecessary duplicate project copies.
- Avoid repeatedly downloading the same dependencies.
- Avoid accumulating redundant screenshots, logs, archives, or build results.
- Use appropriate project ignore rules to prevent temporary artifacts from entering version control.

## 6. Final Cleanup Report

At the end of every task, include a short cleanup summary:

**Cleanup Report**
- Removed: temporary files and directories cleaned up.
- Preserved: important build artifacts, test evidence, or environments.
- Disk space recovered: measured amount, if available.
- Remaining cleanup opportunities: anything requiring user approval.

If no cleanup was necessary, report "No disposable artifacts found."

## 7. Mandatory Completion Requirement

A task is not considered complete until:

- Implementation is finished.
- Required tests have been performed.
- Temporary task artifacts have been reviewed.
- Safe cleanup has been performed.
- A cleanup summary has been provided.

Cleanup must never compromise project integrity, reproducibility, active development processes, or the ability to investigate unresolved defects.

## Species illustrations
Codex owns visual production, art direction, processing tools and visual QA.
Claude Code owns application architecture, database, identification and integration.
Follow the agreed asset contract and art-pipeline/AGENTS.md. Until a contract
is agreed, keep candidates separate from approved work and production.
Preserve stable species IDs, reference photographs and scientific sources.
Distinguish generated art from photography, retain provenance and generation
and revision history, and maintain consistent styling. Flag uncertain anatomy.
Never invent traits or claim human approval without recorded evidence.
Keep generated art out of identification indexes, training and evaluation.
Provide Claude Code a handover for every integration.
