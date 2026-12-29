# Where the identification evidence comes from

Made by `Tools/Identification/evidence_audit.py`. The same fact in two sources counts as two observations. **None of this is a claim that a fact is right**: it says who said it and who looked.

**121,743 observations; the app uses 118,742.** 0 have no source. 330 disagree with another. 32 are used but marked as unconfirmed: they help to rank and never make a match look sure.

| Class | Observations | Used |
|---|---:|---:|
| Structured data of FishBase or SeaLifeBase in a species record the owner approved | 74,985 | 74,985 |
| Coded fields of FishBase or SeaLifeBase, beside the record | 2,680 | 2,680 |
| Read by a program from a description in FishBase or SeaLifeBase | 19,254 | 18,869 |
| Read by a program from an identification key in FishBase | 4,532 | 3,835 |
| Read by a program from a Wikipedia article | 8,835 | 8,623 |
| Read by a program from a Wikipedia article in another language | 7,676 | 7,050 |
| An agent opened the page and wrote the fact down | 929 | 921 |
| Found in a search excerpt; its own source was then read and says it | 287 | 284 |
| Found in a search excerpt; another source that was read says it | 246 | 243 |
| Found in a search excerpt; the source says something else, and the correction is used | 13 | 13 |
| Found in a search excerpt; what was read contradicts it or puts it on another form | 14 | 0 |
| Found in a search excerpt; nobody could check it | 69 | 32 |
| An agent looked at one licensed photograph of the species | 2,223 | 1,207 |
| No source is named | 0 | 0 |

Not used means set aside: a source with less standing said something else, two sources clash, a photo repeats what a text says, or the fact failed its check.

**Reviewed by a person:** the 4,798 species records, which the owner approved in batches. Nothing beside them has been (D-CC-43).

## Species whose looks rest on little

| | Species |
|---|---:|
| Only Wikipedia or a photograph | 288 |
| Only one photograph | 35 |
| Only unconfirmed excerpts | 4 |

## The 629 facts found in search excerpts

| Outcome | Used before CC-007F | Withheld before CC-007F | Settled in CC-007E |
|---|---:|---:|---:|
| `SOURCE_CONFIRMED` | 265 | 22 | 21 |
| `INDEPENDENTLY_CORROBORATED` | 192 | 54 | 0 |
| `SOURCE_UNAVAILABLE` | 24 | 36 | 0 |
| `PARTIALLY_SUPPORTED` | 14 | 3 | 0 |
| `INCORRECT_EXTRACTION` | 6 | 0 | 7 |
| `CONFLICTING_EVIDENCE` | 4 | 4 | 0 |
| `INSUFFICIENT_EVIDENCE` | 3 | 0 | 0 |
| `WRONG_VARIANT` | 2 | 0 | 0 |
| **All** | **510** | **119** | **28** |

What the app may do with them: used before CC-007F: eligible 457, unresolved 32, corrected 11, withheld 10; withheld before CC-007F: eligible 76, unresolved 37, withheld 4, corrected 2. Unresolved facts are "supporting" for now ([D-CC-62](../../../coordination/DECISIONS.md)).
