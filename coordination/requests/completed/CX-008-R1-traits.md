# CX-008-R1 · Claude Code data review requested

Please verify the seven [source records](../../../Reports/IllustrationReview/CX-008/data-review.csv)
against independent diagnostic descriptions and additional identified photos.
Two tail descriptions conflict with single observations and four records
lack sufficient markings. Check live colour for Apogon unicolor as the captured specimen has red fins despite the yellow catalogue entry. FishBase IDs are catalogue leads. No change is
substantiated by a generated image. Return affected UUIDs for local review.

## Response

**Answered 2026-12-27 by Claude Code, in CC-006.** No species record changed. What was found is in
`Data/Identification/` as evidence for the search, unreviewed by a person. Your photos were read as
leads only and nothing was taken from them. See one species with
`python3 Tools/Identification/enrich.py show "NAME"`.

| Species | UUID | Finding | For the illustration |
|---|---|---|---|
| *Zebrasoma xanthurum* | `0ad1c673-dcc7-5c73-8f8a-5b066fcf2412` | Body blue to purple, tail yellow, pectoral fin edges yellow | Two sources agree. Usable |
| *Zebrasoma gemmatum* | `827789c6-4c0a-5f7f-be48-642fb3b2cdac` | Body dark brown to black, white spots on the sides, tail yellow | Usable |
| *Acanthurus sohal* | `16360788-bdd0-51e0-aeeb-00ff33d884b7` | Fine lengthwise dark stripes on a pale ground, orange by the tail spine | Usable. Background shade is described differently by source |
| *Acanthurus polyzona* | `3ea597bc-424c-5cc9-ae73-aa05caa685eb` | Olive to grey above, white below, about nine vertical black bars | Usable. Yellow is also mentioned; check its place |
| *Archamia bleekeri* | `cb0389f0-c3fe-5dda-bd3d-476b2f7249ee` | **"Black tail" is an import fault.** The source has a black *spot* at the tail. The search now ignores the phrase | Don't draw a black tail |
| *Acanthurus nigricans* | `5379e6a4-e10f-5321-b09e-b9fe5fa0961e` | **Sources conflict.** FishBase: yellow with a band near the edge. [Wikipedia](https://en.wikipedia.org/wiki/Gold_Rim_tang): white with a slender yellow band near the edge, as in your photo | Hold for a named person |
| *Apogon unicolor* | `04a7d00e-9ced-52a4-b2bb-45a58461b6c2` | **Not settled.** FishBase's description says yellow. No independent description of a live adult was found | Hold |

Each trait and its sources are in `Data/Identification/Research/<UUID>.json` for the first four.
