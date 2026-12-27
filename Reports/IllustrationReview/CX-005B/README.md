# CX-005B · Presentation trials

**Offline review in progress.** These are simulated layouts, not screenshots.
The proofs use the owner's preferred 08 r3. Debug still uses r2. All other
images match the CC-004 selection. No source, approval, app or queue changes.

[All detail pages](pages.png) · [All rows on three backgrounds](rows.png) ·
[Contrast](contrast.png) · [Position trials](alignment.png) · [Measurements](measurements.json)

![Row file and size comparisons](detail-trial.png)

## What to check on the iPhone

* 02 and 12 retain more dark fin detail on the current plate than on black.
  Check whether the fin edges remain distinct at normal brightness.
* 03 filament, 14 tail and 18 antennae get faint at the ends. The middle
  column changes only the rendition. The right column also increases the
  row height. Larger presentation helps more than replacing every thumbnail.
  Check the standard 64 pt rows against the 96 pt spotlight and full page.
* 05 display has 108/66 px horizontal margins at alpha ≥8. Its thumbnail
  already has 22/21 px. Trial a display-only shift left 21 and down 4 source
  pixels. 15 display has 107/147 px and thumbnail 21/37 px. Compare a 20 px
  display shift right. The [comparison](alignment.png) moves the rendered
  image only, preserving even faint pixels. No change has been selected.
* 07 and 19 have approximately 68% and 69% vertical fill in display files.
  11 fills 51% with equal 97 px vertical margins. Its 64 pt row at 3× has
  a 214 × 49 px visible animal. Width limits enlargement. 14 uses 71% of
  its display width and is height-limited. Avoid forcing equal fill.

Use the [device checklist](../../../Docs/assets/PILOT_DEVICE_CHECKLIST.md).
Record model, iOS, text size, pilot ID, screen, missing feature and screenshot
when possible. Distinguish 08 r2 in Debug from r3 in these comparisons.
Wait for observations before fixing final margins or requesting layout changes.

## File checks

All 20 selected displays and 17 thumbnails meet 3–6% margins measured
to any nonzero alpha. Thumbnails 05, 07 and 19 remain outside that range.
Only five displays meet it when ignoring alpha below 8. This difference
explains why an apparently uneven image can pass automated checks.
Measurements report left, top, right and bottom at alpha ≥1, ≥8 and ≥128.
Thresholds measure coverage only. Never discard a filament by threshold.

Only 11–13 reach 2048 native pixels. Pillow exposed no ICC, sRGB, gamma
or chromaticity tags in the 60 selected files. Original colour space remains
unverified. Establish the generator's colour specification or obtain tagged
masters before conversion. Attaching an assumed profile cannot verify it.
Selected WebPs total 2,892,700 display bytes and 303,824 thumbnail bytes.
These totals include r3 and exclude the Debug r2 lionfish.

## Reproduce

Run `python3 -B Tools/SpeciesIllustrations/presentation.py` from the root
with Pillow 13 and DejaVu Sans. It verifies source hashes and the original
Debug copies before rendering. Inputs come from CX-005 and CX-005A.
The JSON contains 200 simulated layouts covering 2× and 3× at 64, 72,
96 and 108 pt plus 361 pt pages. Row proofs use 3× and page overviews
use 1× for compactness. Medium previews approximate a 512 px decode.
The vertical plate uses #5A4870 to #4A3A60. Geometry follows
SpeciesIllustrationView.swift and SpeciesIllustration.swift including
padding, aspect fit and the page ratio floor. Pillow interpolation, square
proof corners and unmanaged colour can differ from SwiftUI and ImageIO.
No iPhone rendering, speed, memory or accessibility claim follows from these proofs.
