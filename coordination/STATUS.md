# Project status

What is happening now. Each agent edits only its own section, at the start and end of a
pass. Plans are in the [roadmap](../Docs/PROJECT_ROADMAP.md); open questions are in
[DECISIONS.md](DECISIONS.md).

## Claude Code: application

_Updated 2026-12-27 by CC-006._

| | |
|---|---|
| Current pass | None. CC-005 rebuilt the [description search](../Docs/IDENTIFICATION_ENGINE.md) and CC-006 gave it [evidence for 3,975 species](../Docs/SPECIES_ENRICHMENT.md). Both are on branch `claude/vigilant-goodall-ccz4ki`, pull request 202, not merged. No species record changed |
| Next pass | The owner chooses: CC-007 (follow-up questions on screen), CC-008 (approved art) or more research from the [enrichment queue](../Data/Identification/EnrichmentQueue.json) |
| Latest handover | [CC-006](handovers/claude/CC-006.md) |
| Blockers | [CC-002A-R1](requests/pending/CC-002A-R1-contract-photo-wording.md) and [CC-003-R1](requests/pending/CC-003-R1-contract-runtime-behaviour.md) wait for Codex, before CC-008. CC-002A to CC-006 have not been built in Xcode by an agent. The new engine has not been timed on an iPhone |

**Application:** version 0.5, build 3, iPhone, iOS 18+. 4,798 approved species, none with an
approved image. Photo identification is off in Release.

## Codex: visual assets

[CX-005B](handovers/codex/CX-005B.md) presentation closed by D-CX-05. [CX-008](handovers/codex/CX-008-002.md) underway, 34 new candidates through batch 002 with 12 research holds in 002. Release holds remain.

[CX-006](handovers/codex/CX-006.md) offline processing complete. All 20
processed, 188 trial files verified, none approved. CC-004A device results,
source colour evidence pending, framing accepted. CX-007 not started.
[Owner decisions applied](handovers/codex/CX-006-decisions.md). [CX-006-R1](handovers/codex/CX-006-R1.md)
implements shared native exception support. No individual exception granted.
