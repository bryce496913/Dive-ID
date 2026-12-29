# Project status

What is happening now. Each agent edits only its own section, at the start and end of a
pass. Plans are in the [roadmap](../Docs/PROJECT_ROADMAP.md); open questions are in
[DECISIONS.md](DECISIONS.md).

## Claude Code: application

_Updated 2026-12-29 by CC-007I._

| | |
|---|---|
| Current pass | CC-005 to CC-007H are merged. [CC-007I](../Reports/Identification/CC-007I.md) corrects 37 species records and stages 165 new species outside the app. In [PR 215](https://github.com/bryce496913/Dive-ID/pull/215), not merged |
| Staged species | 40 sea anemones, 80 sea stars, 35 hermit crabs, 8 sharks, 2 rays. **Drafts, none active.** [How they would come in](../Reports/Identification/CC-007I/ActivationPlan.md) |
| Illustrations | Debug shows 512 of 4,798 species: 20 pilots and 492 candidates from batches 001 to 073. **None approved, none in Release or Internal.** Batches 074 to 082 are merged but not authorized for Debug |
| Waiting for the owner | The Mac check and the [15-step phone test](../Reports/Identification/CC-007H/QuickDeviceAcceptance.md). Then the [165 species and a few questions](../Reports/Identification/CC-007I.md#what-needs-you) |
| Next pass | Faults from the phone test first. Then letting the staged species in, if the owner agrees, or CC-008 (approved art) |
| Latest handover | [CC-007I](handovers/claude/CC-007I.md) |
| Blockers | [CC-002A-R1](requests/pending/CC-002A-R1-contract-photo-wording.md) and [CC-003-R1](requests/pending/CC-003-R1-contract-runtime-behaviour.md) wait for Codex, before CC-008. CC-002A to CC-007I have not been built in Xcode by an agent. The new engine has not been timed on an iPhone |

**Application:** version 0.5, build 3, iPhone, iOS 18+. 4,798 approved species, none with an
approved image. Photo identification is off in Release.

## Codex: visual assets

[CX-005B](handovers/codex/CX-005B.md) presentation closed by D-CX-05. [CX-008](handovers/codex/CX-008-082.md) underway, 532 new candidates through batch 082 with 21 research holds in 082. Release holds remain.

[CX-006](handovers/codex/CX-006.md) offline processing complete. All 20
processed, 188 trial files verified, none approved. CC-004A device results,
source colour evidence pending, framing accepted. CX-007 not started.
[Owner decisions applied](handovers/codex/CX-006-decisions.md). [CX-006-R1](handovers/codex/CX-006-R1.md)
implements shared native exception support. No individual exception granted.
