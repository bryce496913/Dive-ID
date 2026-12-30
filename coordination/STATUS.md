# Project status

What is happening now. Each agent edits only its own section, at the start and end of a
pass. Plans are in the [roadmap](../Docs/PROJECT_ROADMAP.md); open questions are in
[DECISIONS.md](DECISIONS.md).

## Claude Code: application

_Updated 2026-12-30 by CC-007I.1._

| | |
|---|---|
| Current pass | CC-005 to CC-007I are merged. [CC-007I.1](../Reports/Identification/CC-007I.1.md) lets the 165 new species into Debug and Internal, corrects 12 more records and shows batches 074 to 082 in Debug. On `claude/vigilant-goodall-ccz4ki`, [PR 216](https://github.com/bryce496913/Dive-ID/pull/216) |
| New species | 40 sea anemones, 80 sea stars, 35 hermit crabs, 8 sharks, 2 rays. **Drafts nobody has reviewed; Release leaves them out.** [Register](../Reports/Identification/CC-007I.1/ActivationRegister.csv) |
| Illustrations | Debug shows 551 of 4,963 species: 20 pilots and 531 candidates from batches 001 to 082. One is held for a technical fault. **None approved, none in Release or Internal** |
| Waiting for the owner | The Mac check and the [phone test, now with ten minutes for the new animals](../Reports/Identification/CC-007I.1/DeviceAcceptance.md). Then a [few questions](../Reports/Identification/CC-007I.1.md#what-needs-you) |
| Next pass | Faults from the phone test first. Then CC-007J, nudibranchs and mantis shrimps, if the owner agrees, or CC-008 (approved art) |
| Latest handover | [CC-007I.1](handovers/claude/CC-007I.1.md) |
| Blockers | [CC-002A-R1](requests/pending/CC-002A-R1-contract-photo-wording.md) and [CC-003-R1](requests/pending/CC-003-R1-contract-runtime-behaviour.md) wait for Codex, before CC-008. CC-002A to CC-007I.1 have not been built in Xcode by an agent. The new engine has not been timed on an iPhone |

**Application:** version 0.5, build 3, iPhone, iOS 18+. 4,798 approved species, and 165 drafts in
Debug and Internal. None has an approved image. Photo identification is off in Release.

## Codex: visual assets

[CX-005B](handovers/codex/CX-005B.md) presentation closed by D-CX-05. [CX-008](handovers/codex/CX-008-082.md) underway, 532 new candidates through batch 082 with 21 research holds in 082. Release holds remain.

[CX-006](handovers/codex/CX-006.md) offline processing complete. All 20
processed, 188 trial files verified, none approved. CC-004A device results,
source colour evidence pending, framing accepted. CX-007 not started.
[Owner decisions applied](handovers/codex/CX-006-decisions.md). [CX-006-R1](handovers/codex/CX-006-R1.md)
implements shared native exception support. No individual exception granted.
