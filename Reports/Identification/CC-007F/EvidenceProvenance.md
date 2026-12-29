# Where the identification evidence comes from

Made by `Tools/Identification/evidence_audit.py`. The same fact in two sources counts as two observations. **None of this is a claim that a fact is right**: it says who said it and who looked.

**121,743 observations; the app uses 118,730.** 0 have no source. 339 disagree with another. 105 are used but marked as unconfirmed: they help to rank and never make a match look sure.

| Class | Observations | Used |
|---|---:|---:|
| Structured data of FishBase or SeaLifeBase in a species record the owner approved | 74,985 | 74,985 |
| Coded fields of FishBase or SeaLifeBase, beside the record | 2,680 | 2,680 |
| Read by a program from a description in FishBase or SeaLifeBase | 19,254 | 18,870 |
| Read by a program from an identification key in FishBase | 4,532 | 3,836 |
| Read by a program from a Wikipedia article | 8,835 | 8,623 |
| Read by a program from a Wikipedia article in another language | 7,676 | 7,055 |
| An agent opened the page and wrote the fact down | 929 | 921 |
| Found in a search excerpt; its own source was then read and says it | 174 | 172 |
| Found in a search excerpt; another source that was read says it | 246 | 243 |
| Found in a search excerpt; the source says something else, and the correction is used | 32 | 32 |
| Found in a search excerpt; what was read contradicts it or puts it on another form | 21 | 0 |
| Found in a search excerpt; nobody could check it | 156 | 105 |
| An agent looked at one licensed photograph of the species | 2,223 | 1,208 |
| No source is named | 0 | 0 |

Not used means set aside: a source with less standing said something else, two sources clash, a photo repeats what a text says, or the fact failed its check.

**Reviewed by a person:** the 4,798 species records, which the owner approved in batches. Nothing beside them has been (D-CC-43).

## Species whose looks rest on little

| | Species |
|---|---:|
| Only Wikipedia or a photograph | 289 |
| Only one photograph | 35 |
| Only unconfirmed excerpts | 7 |

## The 629 facts found in search excerpts

| Outcome | Used before CC-007F | Withheld before CC-007F | Settled in CC-007E |
|---|---:|---:|---:|
| `INDEPENDENTLY_CORROBORATED` | 192 | 54 | 0 |
| `SOURCE_CONFIRMED` | 167 | 7 | 21 |
| `SOURCE_UNAVAILABLE` | 94 | 48 | 0 |
| `PARTIALLY_SUPPORTED` | 36 | 5 | 0 |
| `CONFLICTING_EVIDENCE` | 12 | 5 | 0 |
| `INCORRECT_EXTRACTION` | 4 | 0 | 7 |
| `INSUFFICIENT_EVIDENCE` | 3 | 0 | 0 |
| `WRONG_VARIANT` | 2 | 0 | 0 |
| **All** | **510** | **119** | **28** |

What the app may do with them: used before CC-007F: eligible 359, unresolved 106, corrected 29, withheld 16; withheld before CC-007F: eligible 61, unresolved 50, withheld 5, corrected 3. Unresolved facts are "supporting" for now ([D-CC-62](../../../coordination/DECISIONS.md)).
