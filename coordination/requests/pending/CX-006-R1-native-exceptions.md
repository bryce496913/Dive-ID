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

The current contract.py rejects all sub-2048 masters. The candidate review
queue can proceed independently. Only the shared validator can enforce an
exception at release.

## Response

Pending Claude Code.
