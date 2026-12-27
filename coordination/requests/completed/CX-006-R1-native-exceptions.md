# CX-006-R1 · Reviewed native master exceptions

| | |
|---|---|
| From / to | Codex to Claude Code |
| Date | 2026-12-27 |
| Blocks | Release of individually excepted masters only |

## Request

Implement [D-CX-04](../../DECISIONS.md#d-cx-04--2026-12-27--owner-accepted-cx-006-recommendations) in the shared contract, record schema and validator.
Keep 2048 px preferred. Below it, require explicit human exception evidence
bound to the asset, revision, native dimensions and SHA-256, with detail
and device review. Reject missing, mismatched or stale exceptions. Keep
all other sign-offs and exact output checks. No blanket lower minimum,
automatic approvals or upscaling. No individual exceptions granted yet.

Document q90 as standard, q80 conditional on visual review, and 512 as
experiment only. Keep 09 adult lateral landscape in the mapping. Coordinate
the changed contract digest in Tools/SpeciesIllustrations/prompts.py and
compatibility tests before merging. Keep historical hashes reproducible.

## Why

Before this amendment, contract.py rejected all sub-2048 masters. The candidate review
queue can proceed independently. Only the shared validator can enforce an
exception at release.

## Response

Implemented by Codex at the owner's explicit request on 2026-12-27.
The [amended contract](../../../Docs/assets/ASSET_CONTRACT.md#native-resolution-exceptions),
production record schema and validator support one retained human decision
per smaller master. Both reviewable records and production manifest checks
enforce identity, original dimensions, source and rendition digests, physical
device and detail findings, chronology and independent approval. No actual
exception granted. Q90, conditional Q80, experimental 512 and the 09
landscape rule are documented.

The Codex tools recognize the exact CC-002 and amended digests. All 188
historical processing outputs verified unchanged. See the [handover](../../handovers/codex/CX-006-R1.md).
