# Decisions

Append only. Claude Code adds `D-CC-nn`, Codex adds `D-CX-nn`. To change a decision, add a
new entry that says which one it replaces, and add "Replaced by …" to the old one's status.
Decisions made before 2026-12-26 are in `README.md`, `Docs/` and `Data/CatalogReview/`.

| Status | Meaning |
|---|---|
| Owner decided | Bryce decided it, in the source named |
| In effect | An agent chose it within its ownership; the owner may overrule it |
| **Needs owner** | A recommendation only. Don't act as though it were settled |

## Decided

| ID | Date | Decision | Status |
|---|---|---|---|
| D-CC-01 | 2026-12-26 | Claude Code owns the application; Codex owns the AI-generated illustration pipeline. | Owner decided (CC-001 brief) |
| D-CC-02 | 2026-12-26 | User-facing imagery moves progressively toward one consistent set of AI-generated natural-history illustrations. Photos, identification datasets and attribution stay. Illustrations are never a source of truth. | Owner decided (CC-001 brief). The part keeping photos on display is replaced by D-CC-21 |
| D-CC-03 | 2026-12-26 | `AGENTS.md` is the shared agreement and `CLAUDE.md` imports it. Codex's earlier role as primary debugger and reviewer becomes secondary, on request; its review guidance is kept in "Codex notes". | In effect, following D-CC-01 |
| D-CC-04 | 2026-12-26 | Shared documents use the existing `Docs/` folder, not a new `docs/`, because the two collide on a Mac. | In effect |
| D-CC-05 | 2026-12-26 | Illustrations are keyed by species ID in their own manifest and never use `bundledImage`. Reasons are in the [contract](../Docs/assets/ASSET_CONTRACT.md#1-three-separate-image-categories). | In effect; draft contract |
| D-CC-06 | 2026-12-26 | Illustration files follow the photo pipeline's layout (`Data/`, `Tools/`, `Reports/`, approval batches), with one record file per species and a generated combined manifest. | In effect; draft contract |
| D-CC-07 | 2026-12-26 | The reference-photo pipeline and photo-identification datasets stay with Claude Code, although Codex owns "image processing", because they are identification data. | In effect; the owner may prefer otherwise |
| D-CC-15 | 2026-12-26 | Production illustrations are WebP, 1,024 px and 256 px on the longest edge, in the animal's natural shape. Masters are PNG, 2,048 px or more. [Why](../Docs/assets/OFFLINE_STORAGE.md). | In effect; provisional until the test collection |
| D-CC-16 | 2026-12-26 | A variant is a set of attributes (life stage, sex, phase, breeding, morph, regional form), not one name, because they combine. | In effect; contract 1.0 |
| D-CC-17 | 2026-12-26 | Schemas and a dependency-free validator live in `Tools/AssetContract/`. The runtime manifest is generated from production records; nothing is copied by hand. | In effect |
| D-CC-18 | 2026-12-26 | Illustration failures never affect catalogue loading. The build check is strict; the app is tolerant. Photo validation stays strict. | In effect |
| D-CC-19 | 2026-12-26 | The first release bundles its illustrations. Downloads, if ever needed, use packs that don't overlap. No network feature is approved by this. | In effect; the size limit is D-CC-11 |
| D-CC-20 | 2026-12-26 | Contract 1.0 was issued before Codex answered CC-001-R1, so Codex can start. Its comments can still change it. | In effect |
| D-CC-21 | 2026-12-26 | Species photos are removed from the app and from every species record, and archived with their credits. A species without an approved illustration shows the placeholder. Where contract 1.0 says a photo is the fallback, this applies instead. | Owner decided (CC-002A brief); contract wording in CC-002A-R1 |
| D-CC-22 | 2026-12-26 | The archived photos stay the reference set for photo identification, and one stays in the app for its self-check, because the brief keeps recognition data. The index was renamed for the new species file, not rebuilt; its vectors are unchanged. | In effect |
| D-CC-23 | 2026-12-26 | `exports/species/image_generation_queue.json` is generated input. Codex's progress lives only in its production records, so renewing the export can't reset it. | In effect |
| D-CC-24 | 2026-12-26 | The export never ranks colours or fills a gap. What the catalogue lacks is null and listed as an issue. | In effect |
| D-CC-25 | 2026-12-26 | One service and one view load and draw every species illustration. The photo view, loaders, "Has photo" filters and photo credits on species pages are removed; `bundledImage` stays in the schema and in saved data, but no screen reads it. | In effect (CC-003) |
| D-CC-26 | 2026-12-26 | While no species has an illustration, lists have no image column. Once one does, every row keeps the space. A species page without one starts with the name instead of a large empty frame. | In effect; the owner may prefer a placeholder |
| D-CC-27 | 2026-12-26 | Illustrations sit on a mid-tone plum plate, because the app is almost black. Every species page says "AI-generated illustration" under the picture. | In effect; plate colour to be judged on the first approved art |
| D-CC-28 | 2026-12-26 | A species page never enlarges a thumbnail when the display image is missing; it shows no picture. Rows that need up to 512 px may use the thumbnail. | In effect; wording in CC-003-R1 |
| D-CC-29 | 2026-12-26 | The 20 CX-005 candidates may be shown in Debug builds for device testing. This approves none of them and lifts no hold. | Owner decided (CC-004 brief) |
| D-CC-30 | 2026-12-26 | Pilots are selected by species ID and revision, prepared in `Data/SpeciesIllustrations/Integration/`, and excluded from Release and Internal by an Xcode setting, by compilation and by checks on the built app. Internal is excluded because it can be given to testers. | In effect |
| D-CC-31 | 2026-12-26 | The plate is darker, `#5A4870` to `#4A3A60`, judged on the pilot art: brown and grey animals were washed out on the old one. Black fins are a little weaker. Replaces the colour in D-CC-27. | Accepted by the owner, D-CC-37 |
| D-CC-32 | 2026-12-26 | List pictures are 4:3, not square, and a species page's panel follows the animal's shape. | Accepted by the owner, D-CC-37 |
| D-CC-33 | 2026-12-27 | Debug shows lionfish r3 in place of r2, following D-CX-03. A pilot revision newer than its collection must name its record and the owner's decision. This approves nothing and lifts no hold. | Owner decided (CC-004A brief) |
| D-CC-34 | 2026-12-27 | Row sizes, renditions and backgrounds can be tried in the Debug gallery only. The app's own presentation (D-CC-31, D-CC-32) stays until the owner has judged it on an iPhone. | Settled by D-CC-37: the app's own presentation stays |
| D-CC-35 | 2026-12-27 | A pilot review note belongs to one revision and its checksums, and is never carried to another. It is evidence for a decision, not an approval. | Owner decided (CC-004A brief) |
| D-CC-36 | 2026-12-27 | The pilot review export stays at schema version 1, documented in [PILOT_REVIEW_EXPORT.md](../Docs/assets/PILOT_REVIEW_EXPORT.md) for CX-007. New optional fields keep the version; renaming or removing one makes version 2. | In effect |
| D-CC-37 | 2026-12-27 | All 20 pilot illustrations are correct and visually accepted. Row pictures stay at the app's own size (64 pt high at standard text size, 4:3, growing with text to 108 pt), on the app's own picture setting and its own plate (`#5A4870` to `#4A3A60`), with each picture positioned as it is now. No trial row size or background becomes a default. **This is acceptance of how they look in the app.** It isn't the per-revision approval record the [contract](../Docs/assets/ASSET_CONTRACT.md) needs before an illustration may enter Release, so the pilots stay in Debug. | Owner decided (CC-005 brief) |
| D-CC-38 | 2026-12-27 | Descriptions are identified by the [evidence engine](../Docs/IDENTIFICATION_ENGINE.md). It compares structured observations with every species, not 50 word matches. The previous engine stays in the app unchanged, one constant away. | In effect (CC-005); the owner judges it on an iPhone |
| D-CC-39 | 2026-12-27 | A trait that isn't recorded counts for nothing. A recorded difference counts against a species but never excludes it. No probability is shown. | In effect |
| D-CC-40 | 2026-12-27 | Researched traits come back in one format, with sources, and enter the catalogue only after a named human accepts each one. The search reads nothing but the catalogue, and never an illustration. | In effect |
| D-CC-42 | 2026-12-27 | The search also reads evidence kept beside the records: facts from FishBase, SeaLifeBase and Wikipedia, and hand research that was checked and listed. **No person reviewed them one by one.** They change no record and no species page shows them; the credits say so. Replaces the last sentence of D-CC-40; the catalogue itself still needs a named human. | In effect (the CC-006 brief asked for it); the owner confirms before release, D-CC-43 |
| D-CC-44 | 2026-12-27 | Follow-up answers are kept beside the description and weighed by the same engine. A later answer that contradicts the description replaces that clue, and nothing shows as more than possible until the diver corrects one of them. At most five questions before asking whether to go on. | In effect (the CC-007 brief) |
| D-CC-45 | 2026-12-28 | FishBase's identification keys and Wikipedia in German, French, Spanish and Italian count as second-line evidence: they fill a gap or confirm, and never overrule a plain description or a record. | In effect (the CC-007A brief) |
| D-CC-47 | 2026-12-28 | A follow-up answer counts only as far as it sets a species apart from the other likely ones. A record that is silent, or gives that very answer, never loses by it. "No clear markings" and "No long spines" are kept and count for nothing. The rules of CC-007A stay in the code for comparison (`IdentificationRefinementService.cc007A`). | In effect (the CC-007B brief) |
| D-CC-48 | 2026-12-28 | Visual choices are observations for the one engine and never become text. Several animals count only as what they share. Two colours on a part mean both, unless the diver says it was one of them. A choice that doesn't suit the animal is set aside, not deleted. The builder never says how many species fit. | In effect (the CC-007C brief) |
| D-CC-49 | 2026-12-28 | Colours an agent reads from the project's licensed iNaturalist reference photographs count as second-line, unreviewed evidence: they fill a gap in body, tail and fin colour, never overrule a text or a record, and are marked uncertain. Photographs with a colour cast, and doubtful parts, are left out. No illustration is ever read. | In effect (the CC-007D brief); part of the owner's D-CC-43 |
| D-CC-50 | 2026-12-28 | How many Wikipedias describe a species orders species that fit equally. It is never shown and is no evidence. It stands in for "how likely a diver is to have met it", which only eight records say. | In effect (the CC-007D brief) |
| D-CC-51 | 2026-12-28 | "Completely yellow" and "yellow" are read as different claims, and a described body colour is also compared with the recorded tail, fins and markings. An unrecorded part never counts, either way. | In effect (the CC-007D brief) |
| D-CC-52 | 2026-12-28 | Fin colour is asked about only where records holding 80% of the weight have it, and tips or edges are a question of their own. | In effect (the CC-007D brief) |
| D-CC-53 | 2026-12-28 | A lesser name that only says a colour and a kind of animal ("grey shark") is read as a description, not as that species' name. | In effect (the CC-007D brief) |
| D-CC-54 | 2026-12-28 | An outline whole families share (disc shape, tail length, kind of shell, size of the second back fin, "flat") orders results and never makes one of them certain. | In effect (the CC-007E brief) |
| D-CC-55 | 2026-12-28 | What a family mostly has gives way to what a species' own record says instead. A described outline counts against a species recorded with a different one, never against one whose record is silent. | In effect (the CC-007E brief) |
| D-CC-56 | 2026-12-28 | Twelve questions about rays, sharks, crustaceans, shells and soft-bodied animals are asked only once the diver has said it was one. "Not sure" stays on all of them. | In effect (the CC-007E brief) |
| D-CC-57 | 2026-12-28 | "No markings" counts against a species with markings on its back or sides, and not against one marked only on the belly or mouth. | In effect (the CC-007E brief) |
| D-CC-58 | 2026-12-28 | A mantle or carapace length is the length of a part: an animal that looked longer isn't ruled out by it, and it isn't used to choose the size question. | In effect (the CC-007E brief) |
| D-CC-59 | 2026-12-28 | Each researched trait names the one source it was seen in, not every source looked at. A trait whose source could not be seen is not recorded. | In effect |
| D-CC-61 | 2026-12-28 | A new fact seen only in a search excerpt stays out of the app until its page is read: 8 of 28 checked weren't on the page as written. | In effect for research from CC-007E on |
| D-CC-63 | 2026-12-28 | Every fact first seen in a search excerpt has a row in a [register](../Data/Identification/Verification/) that says what was read since and what came of it. The build refuses one without a row. "Confirmed" means an agent read a page. It is never a person's review, and a page of its own is needed: an excerpt can't confirm an excerpt. | In effect (the CC-007F brief) |
| D-CC-64 | 2026-12-28 | Unconfirmed excerpt facts that the app already used stay as **supporting** evidence: they help to order species, and never make a match good or strong. Facts that a read page contradicts are out or corrected. One word in `Policy.json` takes the unconfirmed ones out altogether, and puts them back. | In effect for testing. **Replaced on 2026-12-29 by D-CC-62**: they are out |
| D-CC-65 | 2026-12-28 | A match is good or strong only if what the diver described fits it clearly better (0.3) than each of its twelve closest rivals. A name made of common words, how widely a species is known, and unconfirmed facts don't count towards that. The order of species is untouched. `ConfidenceRules.cc007E` keeps the old rules for comparison. | In effect (the CC-007F brief) |
| D-CC-66 | 2026-12-28 | An article or page about another species of the catalogue is refused as a source, whatever it links from. | In effect (the CC-007F brief) |
| D-CC-67 | 2026-12-29 | A species' main name that says only one plain colour or marking and a kind of animal ("Brown ray"), and that would suit at least three others of that kind, is read as a description. It still comes first when it is all that was typed, as a possible match with a question. Extends D-CC-53 to main names. | In effect (the CC-007F brief) |
| D-CC-68 | 2026-12-29 | The CX-008 candidate illustrations merged through [PR 203](https://github.com/bryce496913/Dive-ID/pull/203), batches 003–073, may be in **Debug** builds for review on the owner's iPhone. Not a scientific, artwork or production approval, not an approval of technical exceptions, and no change to any review outcome. Release and Internal must not contain them. Taken as the 458 revisions and checksums in `Tools/PilotIllustrations/authorised.json`; a later batch or revision needs a decision of its own. Extends D-CC-29's exception. | Owner decided (CC-007G brief) |
| D-CC-70 | 2026-12-29 | What may show in Debug is a list of species, revisions and checksums, each under the owner's decision that allowed it. Finding new art never allows it, and a new revision needs its own yes. The owner's pilots go before candidates, and approved art before both. | In effect (the CC-007G brief) |
| D-CC-71 | 2026-12-29 | Species documents, the word index and the profiles are prepared on up to six cores, in the same order and with the same results. No new cache, no other engine setting. | In effect (the CC-007G brief) |
| D-CC-43 | 2026-12-29 | Release may use search evidence that a program or an agent read from a source that can be looked up again, under the checks and confidence rules it already has. Its review status stays what it is: **no person has reviewed it**, and the credits say so. | Owner decided (CC-007H brief) |
| D-CC-46 | 2026-12-29 | A record's "truncate" tail is set aside until someone has verified it: it neither helps nor hurts the species. Where another source gives a shape, that one is used. The record itself is unchanged. | Owner decided (CC-007H brief) |
| D-CC-60 | 2026-12-29 | Missing marine animals get a pass of their own. CC-007H prepares it and adds no species. | Owner decided (CC-007H brief) |
| D-CC-62 | 2026-12-29 | Facts found only in search excerpts that nobody could confirm are out of the app. The research register keeps them, and one word in `Policy.json` brings them back. | Owner decided (CC-007H brief) |
| D-CC-69 | 2026-12-29 | CX-008 batches 001 and 002 may be in **Debug** builds for review, on the terms of D-CC-68: not a scientific, artwork or production approval. Batches 074 on are not included. | Owner decided (CC-007H brief) |
| D-CC-72 | 2026-12-29 | An app health report is in **Debug** only. It holds versions, counts, times and error codes, never anything a diver wrote, photographed or logged, and leaves the phone only when the owner shares it. The Mac check fails if Internal or Release contains it. | In effect (the CC-007H brief) |
| D-CC-73 | 2026-12-29 | A dive log that can't be read may be set aside under a new name when the diver asks, so the app works again. It is never deleted or overwritten. A log from a newer app version isn't damaged, and can't be set aside. | In effect |
| D-CC-74 | 2026-12-29 | **The owner authorised the catalogue corrections** of groups A, B, C and F in [the decision file](../Reports/Identification/CC-007H/SpeciesCorrectionDecisions.md), and research into D and E, where a source supports them. They are a layer over the pinned source (`Data/GlobalMarine/Corrections.json`), which stays as it was read. Of 62 questions 37 are corrected, 19 held and 6 closed. | In effect (the CC-007I brief) |
| D-CC-75 | 2026-12-29 | New species are staged outside `DiveID/` as drafts. The catalogue tools read a staged set only when `Activation.json` names the owner's decision and the exact records by their hash. A change afterwards stops publishing. **165 species are staged and none is active.** | In effect (the CC-007I brief). Letting them in is the owner's decision |
| D-CC-76 | 2026-12-29 | A size whose source doesn't say what was measured isn't recorded, and a hermit crab's shell shield is never given as its length. A hermit crab's borrowed shell is never a trait. | In effect |
| D-CC-77 | 2026-12-29 | Questions and visual choices for an animal the catalogue doesn't have stay hidden. Questions look at the catalogue themselves; the visual builder has a list (`VisualTraits.awaited`) that a test compares with it. | In effect |
| D-CC-78 | 2026-12-30 | **The staged species of CC-007I may be active as draft records in Debug and Internal builds.** Any whose identity, name or minimum evidence can't be established stays out. This is no Release approval, and nothing an agent checked counts as reviewed by a person. | Owner decided (CC-007I.1 brief) |
| D-CC-79 | 2026-12-30 | CX-008 batches 074 to 082 may be in **Debug** builds for review, on the terms of D-CC-68: not a scientific, artwork or production approval, and not for Internal or Release. A later batch or revision needs a decision of its own. | Owner decided (CC-007I.1 brief) |
| D-CC-80 | 2026-12-30 | CX-008-R29 to R36 may be investigated. A correction a source proves without doubt is made under the policy of D-CC-74. Anything disputed or uncertain waits for the owner. | Owner decided (CC-007I.1 brief) |
| D-CC-81 | 2026-12-30 | Mantis shrimps and nudibranchs: only what shows that the catalogue can take them. No bulk intake yet. | Owner decided (CC-007I.1 brief) |
| D-CC-82 | 2026-12-30 | 25 mantis shrimps and 40 nudibranchs may be researched and staged as set 2. **Set 2 isn't active, and activating it needs a decision of its own.** No approval for Release, and nothing goes to Codex's production queue. | Owner decided (CC-007J brief) |
| D-CC-83 | 2026-12-30 | The held questions, the *Lotilia* split and *Epinephelus quinquefasciatus* are looked into and end in [recommendations](../Reports/Identification/CC-007J/ScientificCorrections.md). Nothing is applied without the owner. | Owner decided (CC-007J brief) |
| D-CC-84 | 2026-12-30 | The 15 questioned reference photos stay out of the next photo index, by a list that can be undone: `Data/PhotoIndex/Quarantine.json`. No file is deleted. The bundled index changes only when it is rebuilt on a Mac. | Claude Code, within the CC-007J brief. The owner may undo it |
| D-CC-85 | 2026-12-30 | Where the catalogue holds less than a tenth of a group's known species, a match is "good" only with two telling clues of its own. A lesser name that only says a colour or marking and the kind of animal settles nothing. | Claude Code (implementation) |
| D-CC-86 | 2026-12-30 | "Another batch of images have been pushed. Please update the repo to make sure the main app is using all currently generated images, move them into production, not in the debug. Bring all features that were being tested in debug into the production app for on device testing." So **every picture Codex has made (batches 001 to 104 and the 20 pilots) is in every build, Release too,** with photo identification, the illustration review and the app health report. It replaces the "Debug only" of D-CC-29, 68, 69, 72 and 79, and the hold on the Scarlet frogfish. The owner approved no single picture, so each is still recorded and labelled as not approved. A later batch or revision needs a decision of its own. | Owner decided (in conversation) |
| D-CC-87 | 2026-12-30 | How D-CC-86 is done. Four pictures break a rule of the contract that the app doesn't use: three the shape of their presentation group, one the 300,000-byte limit by 1,624 bytes. They are shown unchanged, each with the rule it breaks in `authorised.json`. Xcode's Run button now builds Release. Not moved: the search diagnostics that delete or damage the stored index, the experimental search engines, and the 165 draft species, which are records and wait for the owner's review (D-CC-78). | Claude Code, within D-CC-86. The owner may change it |

## Waiting for the owner

| ID | Question | Recommendation | Needed before |
|---|---|---|---|
| D-CC-08 | Who approves illustrations, and does every one get an individual look? | Bryce approves every one, as with photos. At thousands of images that is a lot of review, so agree the pace before CX-008. | CX-005 |
| D-CC-09 | May licensed reference photos be given to the image generator as input? How are generated images credited and licensed? | No photo input for now; looking at photos is fine. Settle credit and licence once Codex has quoted the generator's terms. This is a legal question worth a professional's view before release. | CX-003 |
| D-CC-10 | Where a species has both, does the illustration lead everywhere, or only in lists? | Illustration leads; the photo stays on the species page with its credit. Photo-identification results keep the photo. | Answered by D-CC-21: no photo is shown, so the illustration leads |
| D-CC-11 | How large may the app grow? | At most 250 MB of packs, against about 132 MB when this was written (about 28 MB since CC-002A). That fits about 1,000 species at the expected 114 KB each. All 4,798 would add about 547 MB. | CX-008 |
| D-CC-12 | Where do masters and candidates live? | Outside Git, in storage the owner controls. Git LFS is the alternative and may cost money. | CX-003 |
| D-CC-13 | Which species come first? | A test set of about 12 covering different body plans, then the most-seen dive species in each region. Codex proposes the test set in CX-002. | CX-005 |
| D-CC-41 | Which engine should the independent diver pilot measure? Its protocol was frozen with the previous engine's name. | Both, on the same frozen cases, decided before the first record arrives. Until then the runner uses the previous engine, as the protocol says, and names the engine in every row. | The first evaluation |
| D-CC-14 | What if a species lacks sourced colours, markings and a photo (478 species)? | Leave it with today's placeholder until sourced. Since CC-002A no species has a photo in the app; 1,803 lack both colours and markings. | CX-008 |

## D-CX-01 · 2026-12-26 · Owner decided

In the CX-003 review, Bryce chose “Hybrid — Combine selected characteristics”.
This selects a direction for CX-004. The precise blend remains open. No
illustration, style anchor or production revision has been approved.

## D-CX-02

2026-12-26 · Owner answered “Yes” to the proposed Hybrid with CX-003 B
as master. B governs rendering and clarity, C natural pigment, eyes and
fin transmission, A restrained painted detail and D crisp edges and
readability. Anatomy follows each species. This selects the art reference
only. No species release or production sign-off.

## D-CX-03

2026-12-26 · Bryce chose “R3 for the lion fish” for pilot 08, Red Lionfish
(*Pterois volitans*). [Revision 3 and file hashes](../Reports/IllustrationReview/CX-005A/08/r3/revision.json)
identify the preferred artwork. Debug retains r2. Scientific, technical,
accessibility and production reviews remain open.

## D-CX-04 · 2026-12-27 · Owner accepted CX-006 recommendations

Bryce supported the [CX-006 recommendations](../Reports/IllustrationReview/CX-006/).
Use q90 as the standard candidate. Consider q80 only after visual review.
Keep 512 files experimental. Prefer 2048 px native masters with individually
reviewed exceptions (option C). Prioritize 1536–2047 for review and assess
14 separately. No specific exception or artwork was approved.

Use landscape for the adult lateral spotfin frogfish, consistent with the
Debug manifest and the measured shape. Keep its anatomical group irregular.
Require documented source colour evidence. Wait for physical-device results
before changing margins or 05/15 positioning. CC-004A has now moved Debug
to 08 r3. [Implementation and review list](../Reports/IllustrationReview/CX-006/decisions.md).

## D-CX-05 · CX-008 owner decision · 2026-12-27

> All 20 pilot illustrations are correct and I am happy
> with them.
> Row Size: App default is good.
> Picture: App default is good.
> Background: App plate is good.

[Selected assets and exact checksums](../Reports/IllustrationReview/CX-008/D-CX-05.json)
include 08 r3. Keep the default row, rendition and #5A4870 to #4A3A60 plate.
Retain 05 and 15 positioning. CX-005B presentation decisions closed.
This is visual acceptance only. No individual technical, accessibility,
scientific or release approval, resolution exception or device measurement.
Preserve D-CX-04. The owner authorized full catalogue candidate generation
using Hybrid and the accepted pilots as style and group references.
