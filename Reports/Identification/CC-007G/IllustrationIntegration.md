# The CX-008 illustrations in the app

CC-007G, 2026-12-29. [Counts and every disposition](IllustrationInventory.md) · [speed and memory](IllustrationPerformance.md) · [storage](IllustrationStorage.md)
· [what to look at on the phone](IllustrationDeviceReview.md) · [how it works, step by step](../../../Docs/assets/ILLUSTRATION_INTEGRATION.md)

**478 of 4,798 species have an illustration in Debug builds: the 20 pilots, and 458 new ones from batches 003 to 073.** Every one the owner allowed is in.
None is in a Release or Internal build. None is approved, and no person has reviewed the science. **Not built in Xcode and not seen on an iPhone.**

## What was found

| | |
|---|---|
| Species with finished art in batches 001 to 073 | 492 |
| Allowed by the owner (003 to 073) | 458, all integrated |
| Not named in the owner's words (001 and 002) | 34, left out until [D-CC-69](../../../coordination/DECISIONS.md) is answered |
| Left out for a fault | **0** |
| Older revisions | 69, of which 3 are originals Codex rejected |

For each of the 458 the identity, both files, both checksums, the sizes, the transparency and Codex's own technical checks were tested, and Codex's register names the same revision.
Every file is a byte-for-byte copy.

## How it was done

| Part | Change |
|---|---|
| Importer | `Tools/PilotIllustrations` now finds every CX-008 batch by itself. `authorised.json` pins each allowed revision by checksum. Finding never means allowing |
| Debug folder | `Data/SpeciesIllustrations/Integration/PilotIllustrations/Candidates/`, beside the pilots. It is inside the folder Xcode already copies into Debug builds, so the project file didn't change |
| App | The illustration store reads approved art first, then pilots, then candidates. A species ID is the only key |
| Screens | No screen was rebuilt. All draw through one view, and the locked row size, picture size and background are as they were |
| Gallery | **Illustration Review (Debug)**: coverage, filters, search, load times, notes and export for all 478, and the species without one |

The pilots keep their revisions, notes and place in line: a candidate never replaces one.

## Where they show

Field Guide, Browse All Species, matches from every way to search, comparison and similar-species rows, species pages, the dive log. [The table](../../../Docs/assets/ILLUSTRATION_INTEGRATION.md#where-a-picture-shows).
The app has no favourites and no separate history. A sighting saved before this pass shows the new picture, because it stores the species' ID. A photo the diver took is untouched.

## What an illustration can't do

Neither the ranking, the match labels, the questions, the choices nor the region filter can see whether a species has a picture: none of that code
mentions the illustration store, and a test fails if it ever does. Another runs eleven written searches before and after 478 pictures are opened and loaded, and compares order, strength, reasons and evidence.
The questions and the visual choices rest on the first test alone, and on [T97 to T99](../../../Docs/DEVICE_TESTING.md#phase-o-the-new-illustrations) on the phone.

## Looked at

An agent looked at all 458 as small pictures on the app's plate, and at six up close. That is not a review by a person.

- **Four have a faint glow around the animal** (004-12, 029-23, 030-02, 047-23), and two hardly visible (009-13, 049-01). They are in, because no rule excludes them and the
  animal is right.
- **The great hammerhead** (023-03) doesn't clearly show its hammer.
- No animal is cut off, though 221 rows and 65 page pictures carry Codex's tight-margin hold.

All of it is in the [request to Codex](../../../coordination/requests/pending/CC-007G-R1-illustration-corrections.md). No picture was changed here.

## Kept out of Release

| Barrier | Checked by |
|---|---|
| The folder is outside `DiveID/`, which Xcode bundles whole | A CI test |
| Release and Internal exclude the folder by name | `static_xcode_settings.py`, in CI |
| The code that reads it is compiled only in Debug | Swift tests in both configurations |
| The production reader refuses a manifest that says pilot, and any entry not approved | Swift tests |
| A built Release app is searched for the pictures | `Tools/CI/local_xcode_checks.sh` on a Mac, lines `pilots-release` and `pilots-internal`: **not run yet** |

## Limits

- Not compiled by Xcode, and the system's own WebP decoder hasn't opened the 916 new files. Pillow decoded all of them.
- The two gallery screens that changed were type-checked against a small stand-in for SwiftUI. That isn't a build. The interface tests haven't run.
- One picture per species: no young, female or other forms yet.
