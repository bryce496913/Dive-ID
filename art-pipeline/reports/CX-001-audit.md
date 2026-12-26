# CX-001 · image inventory at edad17c

Reproduce with `python3 art-pipeline/scripts/audit.py`. Global is the active
catalogue. Regional membership reuses Global IDs. Exclude retired test
packs, app branding, staging lists and evaluation observations from coverage.

|Measure|Observed|
|---|---|
|Records / unique UUIDs / unique scientific-name strings|4,798 / 4,798 / 4,798|
|bundledImage / absent / other imageAssetName|3,926 (81.8%) / 872 / 0|
|Global/Images|3,926 decoded JPEGs, 102,308,202 bytes, 223 size pairs|
|Dimensions|400 px long edge throughout. Width 166–400, height 96–400. 400×300 (1,383), 400×267 (850), 400×225 (191).|
|Global/PhotoIndex.bin|12,346,311 bytes. Data/PhotoIndex/Global.json matches all UUID, filename and SHA-256 tuples after normalizing UUID case.|
|Bundled iNaturalist licences|3,477 CC BY-NC 4.0, 400 CC BY 4.0, 49 CC0 1.0|
|PhotoManifest.json|7,560 unique photo IDs across 3,928 species IDs. These are metadata, not 7,560 local originals.|
|Data/SpeciesPhotos/Thumbnails|17 local JPEGs, 467,548 bytes. Eight identical to same-name bundled files. Of 4,050 metadata entries, 4,033 absent here and 115 absent by filename from both directories. Treat as incomplete cache, not broken app links.|

Global uses `<species UUID>-inat-<photo number>.jpg`. No missing, orphan,
reused or byte-duplicate bundled files. All mapped to matching manifest
scientific names and photo IDs. Creator, licence name/URL, observation ID,
source name and photo URL matched. No metadata indication of misassignment.
Visual misidentification, near duplicates and remote availability remain
unverified. Eight Caribbean and four PartialApproval SVGs are test fixtures.
The sampled Atlantic Blue Tang SVG uses a dark decorative background.

All intake rows say pending. Separate Data/CatalogReview/PhotoBatches decisions
govern publication. PhotoChoices records preferences. Keep attribution and
fingerprints intact. Check commercial restrictions and derivative/input
rights independently. FishBase/SeaLifeBase intake supplies scientific data.
Photo tooling also screens picture metadata. No local high-resolution set
was established. Exclude Data/PhotoEvaluation and holdouts from art sourcing.

Five visual spot checks by iNaturalist photo number only. 6466409 shows a
watermarked frontal clownfish among tentacles. 552844590 shows clear lionfish
bands and overlapping rays with blue cast. 245496765 shows bright ray spots
but poor tail visibility and a watermark. 76659416 blends rough stonefish
skin into reef rubble. 571266187 shows a translucent oblique fish over
clutter with a watermark. Useful context and coarse colour cues, insufficient
for precise counts, uniform profiles or isolated edges. Do not copy marks,
remove credits or infer obscured anatomy.

Existing workflow runs Tools/SpeciesPhotos intake, licences, thumbnails and
size_projection, Tools/CatalogReview/photo_batches.py, FishBaseIntake
publish_global.py and Mac-only Tools/PhotoIndex. Keep illustration work
outside these processes, including holdout.py and identification evaluation.
