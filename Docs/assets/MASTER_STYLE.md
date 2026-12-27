# Dive-ID hybrid reference system

**Active direction** — Hybrid, D-CX-02. Use CX-003 B alone as image input.
The [four originals](../../Reports/IllustrationReview/CX-004/source-inventory.json)
remain immutable. See [review and evidence](../../Reports/IllustrationReview/CX-004/).

## Reading B

B uses a continuous silhouette without an ink outline. Thin dark edges
belong to pigment. Preserve transitions from firm bar boundaries to softer
cheek shading. Fine overlapping brush marks follow the flank, soften on
the face and yield to tapered radial strokes on membranes. Keep broad
planes readable before adding scales. Diffuse upper-left light rounds the
back into a gently shaded belly. Use local reflected colour in shadows,
a small glint over a dark pupil and a narrow iris where appropriate.
Reserve peak contrast for identifying marks. The forward saddle, nape
band, tail collar, orange fan and copper iris belong to this individual.
At 64 px the three bars carry identification while fine rays disappear.

Use C for textual guidance on pigment variation and light passing through
thin fins, A for sparse natural-history brushwork and D for clean edges
and mass separation. Never trace the pale fin rim around another animal.
Test on black and white before deciding that a pale edge is an artifact.

## Versions and reference custody

The active study reference is
[marine-naturalist-1.0/r1](../../Data/SpeciesIllustrations/Styles/marine-naturalist-1.0/r1/)
using CC-002 syntax. Production clearance remains open.
Use master-reference.json for the exact selection, immutable repository
path, digest and measured finish. Preserve the selected native bytes
unchanged. Pin the existing original when identical, or add a separate
lossless master for new artwork. Inspect at native resolution. Record in
reference-history.md the owner's exact wording, date, source, SHA-256,
revision, analysis and change rationale. Never rewrite a populated revision.
Keep technical derivatives separate and show visible changes to the owner.

Track the collection version, reference revision, prompt revision, processing
revision and each species asset revision independently. A corrected species
does not change the collection. A changed reference needs a new r directory.
Incompatible appearance requires an owner-selected major version. Retain
earlier packets, prompts and approval records.

## Authority and generation

Owner direction governs artistic decisions. The selected master governs
finish. Approved group examples support only pose and material presentation.
Verified species evidence controls all biological facts, overriding style,
group and prior candidate constraints. A revision source preserves only
features already checked. Never transfer the original fish's colour,
pattern, shape, eye size, mouth, rays or tail. No automatic promotion.

From repository root run the following with Python 3.10 or later.

```sh
python3 -B Tools/SpeciesIllustrations/reference_prompt.py --dry-run Reports/IllustrationReview/CX-004/reef.json
```

Use tang.json and shark.json for the other controls. Exit 1 returns a
blocked packet, 2 rejects malformed inputs and 0 permits a study only.
The [ten-section template](../../Data/SpeciesIllustrations/Styles/marine-naturalist-1.0/r1/master-prompt.md)
is shared across species. The assembler combines CC-002A identity, description,
variant, evidence IDs, reviewed diagnostics, group, reference roles, output
rules and revision instructions. Resolve study uncertainties before citing reviewEvidence. Keep outstanding
production checks in productionHolds. These remain visible in packet warnings. Verify human decisions independently. A string is not proof.
Record a separate input packet before changing any research. Save exact
expanded text, input hashes and actual outputs. Historical CX-002 prompt
tools only replay the old PNG proposal.

The native image tool accepts text and ordered local images, including
an earlier candidate for editing, and a transparency request. Inspect each
input and pass verified paths in packet order with explicit roles. Supply
species evidence as text only under D-CC-09. Never submit photographs,
including archived ones. Only cleared illustration inputs with recorded
permission may be used. Optional groupReference needs group, decision,
source, sha256, kind and rightsEvidence. revisionSource needs the same
file and rights information plus speciesId and a separate correction.
No verified fixed seed, reference weights, model pin or guaranteed size.
Stop if a reference cannot be supplied. No silent text-only substitute.

## Geometry and material

Use [group rules](../../Data/SpeciesIllustrations/Styles/marine-naturalist-1.0/r1/composition-rules.json)
with [named templates](../../Data/SpeciesIllustrations/Styles/groups-v1.csv).
The canvas follows the silhouette. Center the visible bounds with 3–6%
of the longest dimension clear on each side, giving 88–94% occupancy on
the long axis. Measure all nonzero alpha and compare with alpha ≥ 8/255 to
diagnose stray pixels. Never erase translucent structures based on threshold
or colour. Follow the contract for WebP derivatives, which must also clear
the safe area. Inspect on black, #1F0A33, #2E1445, white and a transparency grid.

Level lateral fish and sharks face left. Tall fish need height for full fins.
Elongated animals may curve without crossing. Eels must not inherit reef
fish fins. Rays need dorsal disc and tail. Keep seahorses upright and
flatfish on their actual ocular side. Use elevated views for nudibranchs,
octopuses and turtles, preserving gills or cerata, arm paths and shell marks.
Keep claws, antennae, tentacles and tail streamers intact. Never mirror
laterality. Document evidence for any exception.

Use local contrast within pigment. Lift black detail through gentle reflected
light and preserve detail in white and pale tissue through value differences.
For silver use restricted directional reflections. Keep bright reef species
within observed chroma. Preserve transparent shrimp joints and background
transmission. Keep real camouflage boundaries even when faint. Limit
iridescence to observed regions. Never invent a rim or change pigmentation
for a dark display. Group material treatments are provisional until CX-005.

## Assessment and model changes

Use visual-qa.json alongside the CX-002 science and visual forms. Record
each category per candidate, identifying the observation, scale, source
and reviewer. Different materials or anatomically necessary differences
are not drift. Compare the same regions at native size and 64, 128 and
256 px with identical framing. Flag caricature, photographic drift, smooth
plastic, inconsistent eyes, deep shadows, saturation creep, line weight,
specular intensity, texture density and inherited anatomy. A critical
failure is never averaged away. Hold uncertain cases for owner review.

For any model change repeat the same three controls with the frozen packet
and identical export process. Log available model and tool information,
prompt differences, alpha and size checks, drift and independent scientific
review. Change one instruction at a time, preferring target-local fixes.
Require explicit owner confirmation before replacing the prior workflow.
No group example supersedes the collection master.

## CX-008 acceptance

[D-CX-05](../../coordination/DECISIONS.md#d-cx-05--cx-008-owner-decision--2026-12-27)
retains all 20 current pilots including Red Lionfish r3. Keep the default
row size, picture and app plate, including current Mandarinfish and Spotted
Seahorse positioning. The original B reference remains primary. The matching
accepted pilot may guide group presentation. Never transfer its biology.
