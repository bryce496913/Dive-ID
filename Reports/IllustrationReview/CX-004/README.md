# CX-004 · Hybrid reference review

**Art direction selected · studies only · no production approvals**

![Application background](dark.png)

[White](light.png) · [True black](black.png) · [Alpha grid](grid.png) · [64, 128 and 256 pixels](thumbnails.png)

|Role|Native artwork|Pixels|Prompt and review|
|---|---|---|---|
|Master · CX-003 B|[Clown anemonefish](../../../Data/SpeciesIllustrations/Styles/marine-naturalist-1.0/r1/master-reference.png)|1536 × 1024|[Origin](../CX-003/review/B/generation-record.json) · [QA](master/)|
|A · fresh adult|[Clown anemonefish](reef/native.png)|1536 × 1024|[Prompt](reef/packet.json) · [QA](reef/)|
|B · colour|[Palette surgeonfish](tang/native.png)|1774 × 887|[Prompt](tang/packet.json) · [QA](tang/)|
|C · structure|[Blacktip reef shark](shark/native.png)|2172 × 724|[Prompt](shark/packet.json) · [QA](shark/)|

## Decision and repeatability

D-CX-02 activates [marine-naturalist-1.0/r1](../../../Data/SpeciesIllustrations/Styles/marine-naturalist-1.0/r1/).
The selected B is byte-identical to the original. A, C and D inform the
written finish only. Follow the [analysis and workflow](../../../Docs/assets/MASTER_STYLE.md).
The [final template](../../../Data/SpeciesIllustrations/Styles/marine-naturalist-1.0/r1/master-prompt.md)
separates collection technique, material and target anatomy. Each packet
contains the exact expanded prompt and single image input for a fresh
transparent image_gen request. Model, seed and weight controls were
unavailable. Reproduce the procedure without expecting identical pixels.

Codex AI-assisted review, 2026-12-26. Each folder contains ten ratings
in visual-review.json and a targeted CX-002 qa-report.json. Untested
checks remain open. See also [earlier B review](../CX-003/review/B/qa-report.json).

* **Master and A** share warm modeled planes, narrow dark pigment edges,
  small reflected eye highlights and a broad, balanced profile. A lowers
  the near fin, whitens its tips and makes the diamond scale pattern more
  regular on the saddle. At 64 px the bars remain separate. At 128–256 px
  the pectoral and rim differences become clearer. Check for exaggerated
  white edging before any species use.
* **B test** keeps directional rays, a graded yellow-tipped pectoral and
  small eye reflection. The blue is unusually intense and the black dorsal
  edge merges with black at small sizes. The yellow wedge and palette
  remain clear. For a revision, constrain chroma against a colour reference
  and depict the peduncular spine at verified resting size.
* **C test** shifts appropriately to finer skin grain, a small lateral eye
  and longer horizontal shading. The warmer flank and bright dorsal band
  need comparison under neutral light. At 64 px the asymmetric tail still
  reads, but black tips recede and gills cannot be counted. Inspect on
  white before judging the tips. Preserve true pigment on dark displays.

Neither transfer inherits orange bars, spots, rounded clownfish tail,
deep clownfish proportions or the original fin arrangement. No systematic
style drift identified. Keep the three controls unchanged for comparison.
The prompt explicitly limits the reference to finish and excludes borrowed
traits. Resolve local anatomy and colour questions before targeted revisions.
Three fish tests cannot establish performance on other groups.

## Biology

The catalogue and queue agree on UUID, adult variant and names. Linked
FishBase identifiers refer to exported claims. Archived photos were used
for visual checks only. No photo was sent to the generator. These checks
do not establish an independent specialist identification.

|Target|Evidence and observed agreement|Outstanding checks|
|---|---|---|
|Amphiprion ocellaris · master and A|6509 and photo 6466409 support orange and white, terminal mouth and banded appearance. Both drawings show three dark-edged bars including a forward middle bulge and caudal collar, continuous two-part dorsal and rounded tail.|Frontal occluded photo cannot establish full lateral pattern. Exclude A. percula, verify iris, bar borders, fin positions, dorsal 10–11 spines and 13–17 soft rays, anal 2 and 11–13. Export warns of incomplete tail transcription.|
|Paracanthurus hepatus|6017 and photo 608063078 support a compressed blue body, black palette enclosing blue and yellow tail. A single near-side spine is depicted.|Verify blade size, pelvic visibility and counts against adult vouchers. Dorsal 9 and 19–20, anal 3 and 18–19.|
|Carcharhinus melanopterus|877 and photo 608947383 support torpedo form, pale underside, capped first dorsal and asymmetric tail. Drawing shows five gill slits, smaller second dorsal and extended upper lobe.|Oblique photo limits proportional checks. Compare snout, paired fins, black tip distribution and pale band with lateral adult and similar blacktip species.|

## Technical disposition

All four 8-bit RGBA originals lack embedded ICC. Assume sRGB for previews
only. Native visible widths at alpha ≥ 8 are 97.5%, 95.2%, 92.2% and
98.3% respectively. Every original misses at least one safe margin.
The shark retains 19 px to the right at this threshold. No obvious cut
through a major structure. Inspect faint residue and the fine tips by hand.

Rebuild with `python3 -B Tools/SpeciesIllustrations/reference_sheets.py`
using Pillow and DejaVu Sans. Review copies frame alpha ≥ 8 bounds with
approximately 5% transparent space per side, then resample proportionally
to 1024 and 256 WebP at quality 90. No colour key or alpha threshold
is applied to the retained pixels. Decoded files meet byte caps. Strict
nonzero alpha reaches into the safe area on all three bony fish displays
and both new bony fish thumbnails. See generation-record.json in each
folder for both bounds, sizes and hashes. No enlargement to claim native
compliance. Review proofs follow CX-003. Arrange owner storage under
D-CC-12 before production archiving.

## Acceptance

|Requirement|Result|
|---|---|
|Selection, preservation, versioning and history|PASS|
|Prompt assembly, reference separation, composition and materials|PASS for study workflow|
|Three independent generations, comparison sheets and drift review|PASS|
|Technical review|PASS for inspection · PARTIAL for compliance, only shark meets native size|
|Scientific review|PARTIAL · evidence checked, specialist verification outstanding|
|Agent guidance, handover and unchanged application|PASS|
|[15-species pilot plan](CX-005-pilot.json)|PASS for planning · 14 ready for research, Octopus vulgaris needs description review|
|Production release|BLOCKED · no approvals or integration. CX-005 has not started.|
