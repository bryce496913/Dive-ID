# Project status

What is happening now. Each agent edits only its own section, at the start and end of a
pass. Plans are in the [roadmap](../Docs/PROJECT_ROADMAP.md); open questions are in
[DECISIONS.md](DECISIONS.md).

## Claude Code: application

_Updated 2026-12-29 by CC-007G._

| | |
|---|---|
| Current pass | None. CC-005 to CC-007F are merged. CC-007G [put 458 of Codex's CX-008 candidates into Debug builds](../Reports/Identification/CC-007G/IllustrationIntegration.md), [made the first search faster and corrected about 100 facts](../Reports/Identification/CC-007G.md), in [PR 212](https://github.com/bryce496913/Dive-ID/pull/212), not merged. No species record changed |
| Illustrations | Debug shows 478 of 4,798 species: 20 pilots and 458 candidates from batches 003 to 073. **None approved, none in Release or Internal.** 34 from batches 001 and 002 wait for [D-CC-69](DECISIONS.md) |
| Next pass | The owner chooses: first the Xcode build and the [device test](../Docs/DEVICE_TESTING.md), which nothing since CC-004B has had. Then CC-008 (approved art), or records for animals the catalogue lacks ([D-CC-60](DECISIONS.md)) |
| Latest handover | [CC-007G](handovers/claude/CC-007G.md) |
| Blockers | [CC-002A-R1](requests/pending/CC-002A-R1-contract-photo-wording.md) and [CC-003-R1](requests/pending/CC-003-R1-contract-runtime-behaviour.md) wait for Codex, before CC-008. CC-002A to CC-007G have not been built in Xcode by an agent. The new engine has not been timed on an iPhone |

**Application:** version 0.5, build 3, iPhone, iOS 18+. 4,798 approved species, none with an
approved image. Photo identification is off in Release.

## Codex: visual assets

[CX-005B](handovers/codex/CX-005B.md) presentation closed by D-CX-05. [CX-008](handovers/codex/CX-008-082.md) underway, 532 new candidates through batch 082 with 21 research holds in 082. Release holds remain.

[CX-006](handovers/codex/CX-006.md) offline processing complete. All 20
processed, 188 trial files verified, none approved. CC-004A device results,
source colour evidence pending, framing accepted. CX-007 not started.
[Owner decisions applied](handovers/codex/CX-006-decisions.md). [CX-006-R1](handovers/codex/CX-006-R1.md)
implements shared native exception support. No individual exception granted.
