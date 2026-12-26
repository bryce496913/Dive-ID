# Candidate to handover
For CX-004 onward use [the reference workflow](MASTER_STYLE.md). The sections below document earlier passes.

**CX-002 update.** Use [the current workflow](CX-002.md) for all new
work. The paths, budgets, approval sequence and commands below are
historical CX-001 proposals. Draft 0.1 requires approval on exact exports.

CX-001 establishes a review workflow only. This Codex session exposes
image_gen.imagegen for prompt-based generation, transparent output and
reference edits. No generation was attempted. There is no established
repository API, batch runner, pinned model, reproducible seed or guarantee
of anatomical accuracy. Recheck availability per session. If absent, stop
with the prompt and evidence packet. Never substitute a drawing or placeholder.

1. Look up one UUID in DiveID/Resources/IdentificationPacks/Global/Creatures.json.
   Copy art-pipeline/templates/revision.json into a new candidates/ revision folder.
2. Confirm accepted taxonomy, region and one observable variant. Record
   stage, sex and phase separately. Request missing variant IDs from Claude.
3. Read dataSources and join PhotoManifest by speciesID and photoID. Log
   scientific authority, access date, creator, observation ID, source URL,
   licence and permission scope. Obtain independent diagnostic literature
   and complementary views. Do not upload or derive from uncleared photos.
4. Complete the expected side of SPECIES_ACCURACY_CHECKLIST.md. Map diagnostic
   landmarks, lookalikes and conflicts. Block if essential evidence is missing.
5. Select the group view in ART_DIRECTION.md and document any exception.
6. Fill art-pipeline/prompts/base.md with supported observations. Omit the
   anchor clause during exploration. Retain exact final text and commit.
7. Generate a limited candidate when commissioned. Save original bytes,
   SHA-256, input IDs, operator, UTC time, tool and exposed settings. Record
   unavailable parameters as unavailable. Store each attempt separately.
8. Review anatomy, colour and markings independently against cited evidence.
9. Compare full size and 64 px against the style rules and approved anchors.
10. Record failures and parent digest. Change one diagnosed issue per revision,
    repeat checks and preserve rejected history. Never promote a blocked asset.
11. Present the exact master, comparisons, gaps, rights and review results.
    Record human identity, date, decision text, evidence link and digest.
    Style and specimen approvals are independent. Keep unsigned work pending.
12. Archive signed master and record in approved/ with an owner-managed backup.
    Work on copies. Convert to sRGB, resample premultiplied alpha with Lanczos,
    restore straight alpha and optimize losslessly. Return retouching to review.
13. Export both sizes from master locally. Run preflight.py on each, adding
    --thumbnail for the small one. Inspect both per acceptance checklist.
14. Record dimensions, bytes, encoder/version, digest and path for each export.
    Append decisions and supersession history. Never edit old approval evidence.
15. Hand Claude Code the approved mapping, files, metadata, checks, exclusions,
    fallback and rollback revision. Only Claude integrates after contract agreement.

## Proposed specifications for CC-002 discussion

Local stem `<speciesUUID>__<variantID>__marine-naturalist-v1__r001` with
lowercase canonical UUID, agreed unambiguous slug and incrementing revision.
Use suffixes .master.png, .display.png, .thumb.png and .json. Preserve native
master, aim for ≥ 2048 px long edge without upscaling. Single-frame sRGB
RGBA PNG, native proportions, display 1280 px long edge ≤ 600 KiB, thumbnail
320 px ≤ 80 KiB. Square, landscape or portrait as indicated. Compare byte
sizes on real samples before locking. Avoid lossy fine-edge damage.
These are review targets only. No agreed production path or app fields exist.

From repo root with Python 3 and Pillow (see Tools/SpeciesPhotos/requirements.txt)
run `python3 art-pipeline/scripts/audit.py` and
`python3 art-pipeline/scripts/preflight.py PATH`. Preflight checks file
properties and alpha bounds only. Manual mapping, profile, metadata and
sign-off checks remain necessary. Do not run photo publication for artwork.
