# Agent workflow

How Claude Code and Codex work in this repository without colliding. The rules and
ownership are in [AGENTS.md](../AGENTS.md); this page is the practical detail.

## Where things are

| Need | File |
|---|---|
| Rules and ownership | [AGENTS.md](../AGENTS.md) |
| What is planned, and what is finished | [PROJECT_ROADMAP.md](PROJECT_ROADMAP.md) |
| Which pass is running, blockers now | [coordination/STATUS.md](../coordination/STATUS.md) |
| What was decided, and what awaits the owner | [coordination/DECISIONS.md](../coordination/DECISIONS.md) |
| The image interface | [assets/ASSET_CONTRACT.md](assets/ASSET_CONTRACT.md); validator in [Tools/AssetContract](../Tools/AssetContract/README.md) |
| What a pass did | `coordination/handovers/<agent>/<pass>.md` |
| What one agent needs from the other | `coordination/requests/pending/` |

The documentation folder is `Docs/`, capitalised. Never create `docs/`: the two are the
same folder on a Mac and different folders on Linux and GitHub.

## Passes

Claude Code uses `CC-001`, `CC-002`, …; Codex uses `CX-001`, `CX-002`, …. A pass is one
unit of work with one handover. If a pass needs another round, add a letter (`CX-004b`)
rather than reusing the number. Stop at the end of a pass; the owner starts the next one.

1. **Start.** Read what AGENTS.md lists. Set your pass to "in progress" in your section of
   STATUS.md.
2. **Work** on your own branch.
3. **Finish.** Run checks, write the handover from
   [TEMPLATE.md](../coordination/handovers/TEMPLATE.md), update your STATUS.md section and
   your roadmap rows, and open a pull request.

One handover file per pass keeps the two agents out of each other's files. A handover is a
record: correct it with a dated note, don't rewrite it later.

## Branches

- Codex: `codex/cx-001-<topic>`. Claude Code: `claude/<topic>`, or the branch its session assigns.
- Branch from the latest `main`. Merge through pull requests to `main`; the owner merges.
- On one machine, give each agent its own worktree:
  `git worktree add ../Dive-ID-codex -b codex/cx-001-<topic> origin/main`.
- If your push is rejected, fetch and merge. Don't force-push a branch someone else uses.

## Who edits which file

| Path | Editor | Notes |
|---|---|---|
| `DiveID/`, `DiveIDTests/`, `DiveIDUITests/`, `DiveID.xcodeproj/`, `Package.swift` | Claude Code | Anything under `DiveID/` ships in the app |
| `.github/`, `Tools/` (except the Codex row below) | Claude Code | Codex asks for a CI suite with a request |
| `Data/` and `Reports/` (except the rows below) | Claude Code | Generated files change only through their tool |
| `README.md`, `CLAUDE.md` | Claude Code | |
| `AGENTS.md` | Claude Code, after the owner agrees | Codex proposes changes with a request; it may edit "Codex notes" itself |
| `Tools/AssetContract/` | Claude Code | Schemas, validator, examples, fixtures. Codex runs it and asks for changes with a request |
| `Tools/SpeciesExport/`, `exports/species/` | Claude Code | Generated; never edited by hand. Codex reads them and sends data corrections as requests |
| `archive/` | Claude Code | Retired species photos and their credits. Not in the app; don't delete |
| `art-pipeline/` | Codex | CX-001's audit, pilot list and templates |
| `Tools/SpeciesIllustrations/` | Codex | Tooling and its tests |
| `Data/SpeciesIllustrations/` (except `Integration/`) | Codex | Production records (generation progress), prompts, style files. The species export never writes here |
| `Data/SpeciesIllustrations/Integration/` | Claude Code | Integration records: `integrated`, `verified` |
| `Reports/IllustrationReview/` | Codex | Review pages and generation reports |
| `Data/CatalogReview/IllustrationBatches/` | Written only by the review tool | Stores the owner's decision verbatim. Codex builds the tool; neither agent edits a decision |
| `DiveID/Resources/IdentificationPacks/Global/Illustrations/`, with its `IllustrationManifest.json` | Claude Code's integration tool | Generated from approved records; never edited by hand |
| `Docs/assets/ASSET_CONTRACT.md`, `APP_IMAGE_AUDIT.md`, `OFFLINE_STORAGE.md` | Claude Code | Codex proposes changes with a request. A change to the contract needs both agents' agreement, and the owner's where marked |
| `Docs/assets/` art direction and style documents | Codex | |
| `Docs/PROJECT_ROADMAP.md` | Each agent edits its own workstream table | Claude Code edits everything else |
| `coordination/STATUS.md` | Each agent edits its own section | |
| `coordination/DECISIONS.md` | Append only | Claude Code uses `D-CC-nn`, Codex `D-CX-nn` |
| `coordination/handovers/claude/`, `codex/` | The named agent | |
| `coordination/requests/` | The sender writes; the receiver answers and moves it | |
| `.gitignore` | Either agent, for its own paths | Append; don't reorder |

The illustration paths in this table don't exist yet. The pass that first needs one creates it.

## Requests

To ask the other agent for something, copy
[requests/TEMPLATE.md](../coordination/requests/TEMPLATE.md) to
`coordination/requests/pending/<sender pass>-R<n>-<topic>.md`, for example
`CX-002-R1-ci-suite.md`. The receiver fills in the response and moves the file to
`completed/` (`git mv`). A declined request is also completed, with the reason.

## Approvals

| Needs the owner | Doesn't |
|---|---|
| Approving any species record, photo or illustration | Generating candidates and rejecting your own |
| Choosing the art direction and style version | Drafting concepts |
| Any decision marked "needs owner" in DECISIONS.md | Work that doesn't depend on it |
| A new licence, a paid service, a new dependency, more app size than agreed | |
| Merging to `main`; TestFlight and App Store | Opening a pull request |

Record an owner decision with its date and their words, and link where it came from.

## What works where

| Check | Linux or cloud | Mac with Xcode |
|---|---|---|
| Python suites (also in GitHub CI) | Yes | Yes |
| `swift test`, `swift run photo-index` | No: they need Apple frameworks | Yes |
| `Tools/CI/local_xcode_checks.sh` | No | Yes |

GitHub CI runs only Python. A Swift change needs a Mac run before it merges, and the
handover must say whether that happened.
