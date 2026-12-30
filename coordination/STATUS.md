# Project status

What is happening now. Each agent edits only its own section, at the start and end of a
pass. Plans are in the [roadmap](../Docs/PROJECT_ROADMAP.md); open questions are in
[DECISIONS.md](DECISIONS.md).

## Claude Code: application

_Updated 2026-12-29 by CC-007H._

| | |
|---|---|
| Current pass | CC-005 to CC-007G are merged. [CC-007H](../Reports/Identification/CC-007H.md) fixes ten faults, carries out five owner decisions, adds a Debug health report and a one-command Mac check. In [PR 213](https://github.com/bryce496913/Dive-ID/pull/213), not merged. No species record changed |
| Illustrations | Debug shows 512 of 4,798 species: 20 pilots and 492 candidates from batches 001 to 073. **None approved, none in Release or Internal.** Batches 074 on are not authorized |
| Waiting for the owner | The Mac check and the [15-step phone test](../Reports/Identification/CC-007H/QuickDeviceAcceptance.md). Then [four answers on species corrections](../Reports/Identification/CC-007H/SpeciesCorrectionDecisions.md) |
| Next pass | The owner chooses: faults from the phone test first, then [missing animals](../Reports/Identification/CC-007H/CatalogueExpansionPlan.md) or CC-008 (approved art) |
| Latest handover | [CC-007H](handovers/claude/CC-007H.md) |
| Blockers | [CC-002A-R1](requests/pending/CC-002A-R1-contract-photo-wording.md) and [CC-003-R1](requests/pending/CC-003-R1-contract-runtime-behaviour.md) wait for Codex, before CC-008. CC-002A to CC-007H have not been built in Xcode by an agent. The new engine has not been timed on an iPhone |

**Application:** version 0.5, build 3, iPhone, iOS 18+. 4,798 approved species, none with an
approved image. Photo identification is off in Release.

## Codex: visual assets

[CX-005B](handovers/codex/CX-005B.md) presentation closed by D-CX-05. [CX-008](handovers/codex/CX-008-evidence.md) underway, 691 new candidates through batch 104 including evidence follow-up through 101. Release holds remain.

[CX-006](handovers/codex/CX-006.md) offline processing complete. All 20
processed, 188 trial files verified, none approved. CC-004A device results,
source colour evidence pending, framing accepted. CX-007 not started.
[Owner decisions applied](handovers/codex/CX-006-decisions.md). [CX-006-R1](handovers/codex/CX-006-R1.md)
implements shared native exception support. No individual exception granted.
