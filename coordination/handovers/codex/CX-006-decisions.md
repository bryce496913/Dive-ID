# CX-006 · Owner decisions

Codex · 2026-12-27 · codex/cx-006-decisions · Candidate policy applied

## Objective and changes

Apply [D-CX-04](../../DECISIONS.md) following the merges of #196 and #197.
See [the pilot review list](../../../Reports/IllustrationReview/CX-006/decisions.md).
Tools/SpeciesIllustrations now applies review_policy.json when reporting
results, independently of the frozen encoding parameters. Added tests and
updated the operator guide and coordination records. No candidate, artwork,
contract, app file or release decision changed.

## Tests

All 12 portable Python suites and SpeciesIllustrations completed with 503
passing and two skipped. CI passed on rerun after restoring the tracked
evaluation baseline removed by run_v05.py. Import check passed for 20
including 08 r3. Current file verification and 100 q90/q80/medium candidates
passed. Linux Swift 6.0.3 cannot build the unchanged app sources, including
security-scoped URL access in DiveLogImport.swift, actor isolation in
DiveLogScreens.swift and type checking in SpeciesSearchDocument.swift.
No iOS or device results.

## Dependencies and next action

[CX-006-R1](../../requests/completed/CX-006-R1-native-exceptions.md) requests
the shared contract and validator changes from Claude Code. No individual
exception is in force. Collect matching device evidence and verified colour
specifications. Keep all production holds. CX-007 has not started.
