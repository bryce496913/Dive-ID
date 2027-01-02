# Project status

What is happening now. Each agent edits only its own section, at the start and end of a
pass. Plans are in the [roadmap](../Docs/PROJECT_ROADMAP.md); open questions are in
[DECISIONS.md](DECISIONS.md).

## Claude Code: application

_Updated 2026-12-30 by CC-007K._

| | |
|---|---|
| Current pass | CC-005 to CC-007J are merged. [CC-007K](handovers/claude/CC-007K.md) puts every picture, photo identification, the illustration review and the health report in the production app (D-CC-86). On `claude/vigilant-goodall-ccz4ki`, [PR 220](https://github.com/bryce496913/Dive-ID/pull/220) |
| New species | Set 1, 165 sea stars, sea anemones, hermit crabs, sharks and rays: **drafts nobody has reviewed; Release leaves them out.** Set 2, 65: **staged, not in the app** ([plan](../Reports/Identification/CC-007J/ActivationPlan.md)) |
| Illustrations | **Every build, Release too, shows 736 species:** 20 pilots and 716 candidates from batches 001 to 104. **None is approved**, and the app says so. [Rules](../Docs/assets/PILOT_ILLUSTRATIONS.md) |
| Waiting for the owner | The Mac check and the phone test, now on the production app. Whether the 165 drafts join it. Then [set 2, five corrections, two missing species and 15 photos](../Reports/Identification/CC-007J.md#what-needs-you) |
| Next pass | Faults from the phone test first. Then set 2, if the owner agrees, or CC-008 (approved art) |
| Latest handover | [CC-007K](handovers/claude/CC-007K.md) |
| Blockers | [CC-002A-R1](requests/pending/CC-002A-R1-contract-photo-wording.md) and [CC-003-R1](requests/pending/CC-003-R1-contract-runtime-behaviour.md) wait for Codex, before CC-008. CC-002A to CC-007K have not been built in Xcode by an agent. The new engine has not been timed on an iPhone. The photo index needs a rebuild on a Mac |

**Application:** version 0.5, build 3, iPhone, iOS 18+. 4,798 approved species, and 165 drafts in
Debug and Internal. None has an approved image. Photo identification is in every build.

## Codex: visual assets

[CX-005B](handovers/codex/CX-005B.md) presentation closed by D-CX-05. [CX-008](handovers/codex/CX-008-evidence.md) underway, 946 new candidates through batch 104 including evidence follow-up through 104. Release holds remain.

[CX-006](handovers/codex/CX-006.md) offline processing complete. All 20
processed, 188 trial files verified, none approved. CC-004A device results,
source colour evidence pending, framing accepted. CX-007 not started.
[Owner decisions applied](handovers/codex/CX-006-decisions.md). [CX-006-R1](handovers/codex/CX-006-R1.md)
implements shared native exception support. No individual exception granted.
