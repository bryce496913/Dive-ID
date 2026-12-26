# CX-005A · Scientific review · 26 December 2026

**Owner decision requested for 08 only.** Keep r2 in Debug while reviewing
r3. The new shaft restores the intended visible count. Red contrast increased
and small spot and membrane details shifted. Judge the colour change on the
plate before authorizing any later switch. All drafts need human accessibility
review. No scientific or production approvals were granted.

![Original and proposed lionfish on CC-004 plate](plate.png)

[White comparison](light.png) · [r2 original](../CX-005/08/native.png) ·
[r3 native](08/r3/native.png) · [r3 display](08/r3/display/00000000-0000-0000-0000-000000000006-illus-adult-lateral-r3.webp) ·
[r3 thumbnail](08/r3/thumbnails/00000000-0000-0000-0000-000000000006-illus-adult-lateral-r3-thumb.webp) ·
[Instructions and hashes](08/r3/revision.json)

## Count and limits

![Dorsal crops at native pixel scale with external tip markers](dorsal.png)

**A for the depicted count.** In the left lateral r2 image, follow each
pointed, red-banded support down to the back. Exclude the branched head
tentacles, the foreground pectoral fan and the rounded spotted soft dorsal.
The last two short tips are easiest to separate by tracing inward from the
right. Twelve separate shafts are visible. There is no visible continuation
that demonstrates an obscured thirteenth. A projection cannot exclude a
perfectly superposed structure. The correction targets what the drawing
shows. The base of the final element and exact soft-ray total remain open.

The comparison target is the usual XIII spiny portion for adult *Pterois
volitans*, as specified in CC-004-R1 and the pilot brief. The local
[FishBase mapping](../../../Data/GlobalMarine/FishBase/NameResolution.csv)
identifies 5195, also listed in the [reef crosswalk](../../../Data/GlobalMarine/Sources/reef.csv).
The local Caribbean summary omits the count. Neither the crosswalk nor the
three photos establishes a meristic formula. The side photo 552844590
shows separated spines and a spotted soft portion. The frontal 38564617
and small, differently coloured 574042798 are poor count or adult pigment
controls. The export for *P. miles* lists 13 spines too. Counting these
cannot resolve the species. For independent follow-up check
[FishBase 5195](https://www.fishbase.se/summary/Pterois-volitans.html)
and Schultz (1986), *Pterois volitans and Pterois miles: Two Valid Species*,
Copeia, 686–690. These are verification targets, not newly retrieved sources.

One image_gen edit of the existing r2 illustration added a spine in the
gap between the former second and third. Thirteen distinct tips and shafts
are now visible. The entire left-facing animal retains B r1 modeling,
the eye and head filaments, broad striped fan, alternating trunk bands,
spotted hind fins and complete tail. No obvious extra limb, clipping or
background on either proof. The brighter red, altered small markings and
crowded last spines warrant fresh review. No second generation attempted.

## Scope and evidence

[All findings](findings.md) · [Structured register](scientific-register.json) ·
[Draft alt text](alternative-text.json) · [CX-005B handover](../../../coordination/handovers/codex/CX-005A.md)

Codex compared the CX-005 human rows, UUIDs, variants, descriptions,
research, QA and original images with CC-004-R1. Native files were decoded
at full resolution, with 1:1 detail checks and whole-animal comparison.
The [pinned name resolution](../../../Data/GlobalMarine/FishBase/README.md)
supports 20 accepted-name mappings, including 07 via *O. cubicus* and 09
via corrected *Antennanius nummifer*. For 16 use SLB 67018 for taxonomy.
Source URLs in the register reproduce original catalogue citations.
[Exported traits and comparators](../../../exports/species/species_master_export.json)
and 23 existing photo files informed the assessments. Each species has one
archive view, with extra views for 08 and 16. The second turtle photo is
distant and frontal. No photos were sent to the model or copied into this
report. Image outputs and the style master supply no biological evidence.

USGS, FishBase, Florida Museum and the pinned morphology download were
unavailable via HTTP 403. The review establishes catalogue identity and
visible agreement only. Age, sex, locality and colour phase are target
attributes unless independently evidenced. Photos from different angles
are unsuitable for precise proportions. Morphological comparisons are
AI-assisted and provisional. Confidence refers to the reported observation,
not the identification of a specimen.

There are 20 supported feature groups, eight view limitations, twelve
additional-evidence findings and seven specialist referrals. One r2 count
defect has one r3 correction pending review. Counts overlap across animals.
A verified observation never clears other checks. The other 19 have no
confirmed error justifying an edit. All 20 retain technical and release holds.
The alt text export covers the 20 unchanged Debug versions plus the r3
proposal, each bound to three digests. No automatic decision transfer.

## Technical review

The native r3 PNG is 1536 × 1024, untagged and below the 2048 requirement.
Faint alpha reaches the edge. Only its review copies received transparent
padding. Both RGBA WebPs pass dimension, strict nonzero margin and byte
limits (1024 × 709, 230032 bytes and 256 × 177, 23276 bytes). Visible bounds
at alpha ≥8 differ. Check colour and perceived margins on device before
approval. There is no claim of sRGB confirmation or device validation.

Run the tests from the repository root with Python and Pillow.

```sh
python3 -B Tools/PilotIllustrations/import_pilot.py --check
python3 -B -m unittest discover -s Tools/SpeciesIllustrations
python3 -B -m unittest discover -s Tools/AssetContract
python3 -B -m unittest discover -s Tools/PilotIllustrations
python3 -B -m unittest discover -s Tools/CI
```
