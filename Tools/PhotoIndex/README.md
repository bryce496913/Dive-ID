# Photo index

Builds the reference index photo identification searches: an Apple Vision feature print
(`VNGenerateImageFeaturePrintRequest`, revision 2) of every approved reference photo. The
photos left the app in CC-002A and are read from
[archive/legacy-species-images](../../archive/legacy-species-images/README.md). It runs on a
Mac, never on the phone.

```sh
swift run -c release photo-index
```

It writes `DiveID/Resources/IdentificationPacks/Global/PhotoIndex.bin` (bundled with the
app) and `Data/PhotoIndex/Global.json` (SHA-256s of the species file, every photo and the
index; not bundled). It fails if an approved photo is missing or its licence isn't in
`Tools/SpeciesPhotos/photo_policy.json`'s allowed list. Rerun it when a reference photo
changes. When only Global's species file changed, run this instead, on any computer:

```sh
python3 Tools/PhotoIndex/restamp.py
```

It writes the new species file's name into the index and leaves the vectors alone, and
refuses if any photo or its species changed. `Tools/CI/test_photo_index.py` fails CI while
the index is stale.

One reference photo stays in the app, in `Global/PhotoRecognition/`: the index's first,
which the check below needs. It is credited in the app and never shown as a species image.

## Photos held back

`Data/PhotoIndex/Quarantine.json` lists photos that may not show the species they are filed under.
The builder leaves them out of the next index, `Tools/SpeciesPhotos` never picks them, and a name
on the list that isn't a reference photo stops the build. The files and their credits stay in the
archive. **Remove an entry and rebuild to bring a photo back.**

**The list alone changes nothing on the phone.** The 15 photos of CC-007J are still in the bundled
index until someone runs the builder on a Mac. That build also replaces the photo of the parity
check, which is one of them, and prints the credit to add to `CatalogueAttribution.swift`.
[What they are](../../Reports/Identification/CC-007J/PhotoReferenceReview.md)

## On the phone

The app loads the index the first time photo identification is used and rejects it, with
"Photo matching is unavailable", when its request revision or catalogue content version
doesn't match the app, or when a reference photo's print computed on the phone differs
from the index by more than the parity tolerance.

## Parity (2026-10-29)

Twelve reference photos, printed where the test ran and compared with the Mac-built index
(`PhotoIndexTests.testFeaturePrintsHereMatchTheIndex`):

| Where | Minimum cosine | Median cosine | Own species first |
|---|---:|---:|---:|
| Mac (host) | 0.99999994 | 1.0 | 12/12 |
| iPhone 14 Pro (Vision's default device) | 0.937 | 0.992 | 12/12 |
| iOS simulator (CPU) | 0.179 | 0.286 | 0/12 |

The phone can't run the request on the CPU (espresso error −2), and building the index on
the Mac's CPU or its default device gave the same phone figures. The owner lowered the
tolerance from 0.995 to a 0.9 minimum and 0.98 median, with every photo's own species
first. The simulator's prints are unrelated and it is refused. The alternative, building
the index on the phone at first launch, was not chosen.
