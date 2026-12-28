# Project status

What is happening now. Each agent edits only its own section, at the start and end of a
pass. Plans are in the [roadmap](../Docs/PROJECT_ROADMAP.md); open questions are in
[DECISIONS.md](DECISIONS.md).

## Claude Code: application

_Updated 2026-12-28 by CC-007B._

| | |
|---|---|
| Current pass | None. CC-005 to CC-007A are merged. CC-007B [chooses questions and weighs answers better](../Reports/Identification/CC-007B.md), on branch `claude/vigilant-goodall-ccz4ki`, not merged. The search without answers is unchanged, and so is every species record |
| Next pass | The owner chooses: an iPhone try-out of the search ([F and K](../Docs/DEVICE_TESTING.md)), CC-007C (visual identification), CC-008 (approved art) or more research from the [enrichment queue](../Data/Identification/EnrichmentQueue.json) |
| Latest handover | [CC-007B](handovers/claude/CC-007B.md) |
| Blockers | [CC-002A-R1](requests/pending/CC-002A-R1-contract-photo-wording.md) and [CC-003-R1](requests/pending/CC-003-R1-contract-runtime-behaviour.md) wait for Codex, before CC-008. CC-002A to CC-007B have not been built in Xcode by an agent. The new engine has not been timed on an iPhone |

**Application:** version 0.5, build 3, iPhone, iOS 18+. 4,798 approved species, none with an
approved image. Photo identification is off in Release.

## Codex: visual assets

[CX-005B](handovers/codex/CX-005B.md) presentation closed by D-CX-05. [CX-008](handovers/codex/CX-008-002.md) underway, 34 new candidates through batch 002 with 12 research holds in 002. Release holds remain.

[CX-006](handovers/codex/CX-006.md) offline processing complete. All 20
processed, 188 trial files verified, none approved. CC-004A device results,
source colour evidence pending, framing accepted. CX-007 not started.
[Owner decisions applied](handovers/codex/CX-006-decisions.md). [CX-006-R1](handovers/codex/CX-006-R1.md)
implements shared native exception support. No individual exception granted.
