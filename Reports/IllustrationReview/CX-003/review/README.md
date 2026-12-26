# CX-003 · One species, four treatments
**Owner update · D-CX-01** — Hybrid selected for refinement. The exact blend remains open. The scores and recommendation below are the original assessment.

![Black app background](comparison-dark.png)

[Purple card](comparison-card.png) · [White](comparison-light.png) · [Alpha grid](comparison-alpha.png) · [64 / 128 / 256 px](comparison-thumbnails.png)

**Owner review only.** Four separate AI-generated images. None is a photograph, scientific reference, style anchor or production asset. All approvals are null.

|Concept and native PNG|Display proof|Metadata|QA|
|---|---|---|---|
|[A · Traditional natural history](A/master.png)|[WebP](A/display.webp)|[Generation](A/generation-record.json)|[Checks](A/qa-report.json)|
|[B · Modern premium field guide](B/master.png)|[WebP](B/display.webp)|[Generation](B/generation-record.json)|[Checks](B/qa-report.json)|
|[C · Photorealistic specimen](C/master.png)|[WebP](C/display.webp)|[Generation](C/generation-record.json)|[Checks](C/qa-report.json)|
|[D · Refined stylized realism](D/master.png)|[WebP](D/display.webp)|[Generation](D/generation-record.json)|[Checks](D/qa-report.json)|

## Recommendation

**Consider B for refinement.** Its pale saddle remains clear behind the pectoral at small sizes. The scale texture becomes visible as the image grows without dominating the face. Retain that hierarchy and soften the bright fin rims. D has the strongest graphic identity, but its curved shading could suggest additional markings. A is a convincing book plate with unusually coarse texture on the cheek. C gives the best sense of living tissue but loses pelvic contrast on black.

![Mobile comparison](comparison-thumbnails.png)

## Source and limits

The [source snapshot](catalogue-source.json) comes from Global/Creatures.json at 76647d6. The CC-002A handover, master export and generation queue were absent. No new species or queue entries were created. Clown anemonefish (Ocellaris Clownfish), *Amphiprion ocellaris*, Pomacentridae, UUID 7ebe7f91-c40d-5a59-9ba7-ae78b9f3b207. The approved project account describes an Indo-Pacific reef fish to 11 cm at 1–15 m. Its review is for catalogue data alone.

[Research](species-research.json) separates the target from verification. FishBase 6509 as summarized by Global supports a compressed body, terminal mouth, orange and white, bands and fin edging. The bundled [iNaturalist view](https://www.inaturalist.org/photos/6466409) is frontal, partly occluded and watermarked. A second manifest entry 105406742 was metadata only. External reference requests returned 403. No photograph was submitted to the model. The owner requested an exploratory study. It proceeded with provisional lateral assumptions despite the earlier evidence hold. It is unsuitable for teaching fine identification pending independent review.

All four show a nape bar, projecting middle saddle and peduncle collar. No obvious missing major near-side fin. Check dorsal height and spine spacing, body depth, mouth angle, iris, paired-fin positions and pale rims with an adult lateral voucher. The visible peaks do not establish the catalogue's 10–11 dorsal spines, 13–17 soft rays or anal counts. Do not identify against A. percula by edging alone. No sex-specific depiction, melanistic form or designer pattern intended.

## Comparison

Creative scores out of ten. Higher is more favourable, including ease of correction. First twelve rows are subjective readings of these files. Last three are forecasts. No total can clear a scientific issue.

|Criterion|A|B|C|D|Reason|
|---|---:|---:|---:|---:|---|
|Clownfish recognition|9|9|9|9|All retain the three-bar arrangement.|
|Apparent anatomy|7|8|7|6|B has clear insertions. A has an anal edge spur, C overlapping pelvic lobes and D diagrammatic rays.|
|Marking clarity|8|9|8|8|B separates bars from orange cleanly. D adds shading bands.|
|Natural coloration|7|8|9|6|C has the most varied pigment. A is warm and D highly saturated.|
|Appeal|9|9|8|8|A rewards close viewing, B combines form and legibility.|
|Premium finish|9|9|8|8|A and B show controlled texture at two scales.|
|Thumbnail readability|8|9|7|9|B and D preserve boundaries. Fine edging fades at 64 px in all four.|
|Full detail|9|9|9|7|A brushwork, B scales and C glints carry detail. D simplifies.|
|Dark compatibility|8|9|7|9|C loses the dark pelvic tip, B and D retain pale edges.|
|Light compatibility|8|8|9|8|C retains a darker contour. Pale rims recede elsewhere.|
|Distinctive identity|9|8|7|10|D has the clearest graphic language.|
|Educational suitability|7|9|7|6|B has the clearest visual hierarchy. C risks confusion with evidence.|
|Batch consistency potential|6|8|6|8|Texture density and specular light may drift more than controlled paint.|
|Other body plans|7|9|8|6|B can vary material without relying on bands or contour planes.|
|Ease of revision|6|8|5|8|C would require matching complex optical texture. D has larger editable regions.|

## Technical notes

Seven image_gen.imagegen calls. No model identifier or seed exposed. A and B retained after inspection. C was regenerated for more convincing skin reflections. D was edited twice using only its own previous generated attempts, first to separate its style from B and then to remove decorative crescents. Each generation record captures the exact instructions and prior digests. Earlier attempts stay outside this review. No app code, data, asset assignment, training, approval or evaluation input was changed.

Native 1536 × 1024 RGBA PNG files are unmodified. Untagged colour assumed sRGB, confirmation pending. **P1** all are below the 2048 px master minimum. Native framing was tight. Technical proofs use the same 1024 × 600 frame and 256 × 150 thumbnail. Each was fitted independently with no stretching. Alpha ≥ 8/255 defines the measurement box only. No white removal or membrane filtering. Visible occupancy 89.7–89.9%, visible clearances 3.7–5.4% of width. **P1** very faint nonzero alpha beyond the visible fish means strict empty margins fail. Check any future cleanup against the original membranes. No obvious baked checker, environmental shadow or external scene. Bright trailing edges warrant review against true fin colour.

|WebP bytes|Display Q80|Display Q90|Thumb Q80|Thumb Q90|
|---|---:|---:|---:|---:|
|A|127648|179468|11690|14922|
|B|94062|136058|11222|14108|
|C|107590|151874|10452|13322|
|D|64896|89864|10340|12978|

Q90 retained, Q80 measurement only. All within 300000/40000 hard limits. Q90 averages 139316 and 13832.5 bytes, exceeding the display target. Proof names are local to concepts, outside the production manifest. Four candidates share one subject key. No style version is locked.

Sheets use actual Q90 proofs, black appBackground, the AppTheme.swift card gradient from #2E1445 to #1F0A33, white and a checkerboard. Labels are outside the images. AI-assisted inspection only. Real device, 44 pt, colour calibration, specialist review, owner approval, long-term storage and licensing remain open. Confirm the hybrid characteristics before CX-004.
