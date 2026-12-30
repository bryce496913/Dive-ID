# Fifteen questioned reference photos

2026-12-30. Codex asked in CX-008-R29 to R36 whether these photos show what they are filed under. They serve photo identification only. No species record or illustration rests on them.

## Where this stands

- **They are still in the app's photo index.** It holds 3,926 photos, these 15 among them. Rebuilding it needs a Mac, so that didn't happen.
- **They can't get into the next index.** A list keeps them out: [Quarantine.json](../../../Data/PhotoIndex/Quarantine.json). The builder skips them, and the photo picker never picks them again. Tests cover both.
- **Release doesn't use photo identification,** so nobody sees a wrong match from them there.
- **Nothing is deleted.** Each photo, its credit and its species stay in `archive/legacy-species-images`. Taking an entry off the list brings the photo back.
- **The list says "questioned", not "wrong".** No person has judged them.

## The photos

| Species | Codex's concern | Kind | Request |
|---|---|---|---|
| *Acanthurus coeruleus* | Yellow young fish, not the blue adult | Life stage | R29 |
| *Bothus ocellatus* | See-through early stage | Life stage | R32 |
| *Trachinotus falcatus* | Tiny early stage | Life stage | R34 |
| *Coryphaena hippurus* | Small barred young fish | Life stage | R35 |
| *Uraspis helvola* | Young fish under a jellyfish | Life stage | R35 |
| *Anomalops katoptron* | Pale red-striped school, not a dark flashlight fish | **May be another species** | R29 |
| *Caprodon longimanus* | Yellow and magenta blotches | **May be another species or phase** | R29 |
| *Pseudocaranx dentex* | School with strong yellow stripes | **May be another species or phase** | R33 |
| *Turrum coeruleopinnatum* | Next to a larger fish, tail hidden | Subject unclear | R35 |
| *Luzonichthys whitleyi* | Reef close-up without a clear fish | Subject unclear | R30 |
| *Balistes vetula* | A ray fills the picture | Subject unclear | R31 |
| *Alepes djedaba* | A jellyfish fills the picture | Subject unclear | R32 |
| *Decapterus macarellus* | A shark fills the picture | Subject unclear | R33 |
| *Diodon hystrix* | A bird stands on an inflated fish | Subject unclear | R36 |
| *Sardinella gibbosa* | A bucket hides the fish | Subject unclear | R36 |

**A thought before you decide:** the five young fish may be filed correctly. For photo identification a young fish is useful, as divers photograph those too. They could come back, marked as young. The three that may be another species matter most.

## Rebuilding on your Mac

In the project folder, on the branch with this change:

```bash
swift run -c release photo-index
```

```bash
python3 -m unittest discover -s Tools/CI -p 'test_photo_index.py'
```

It should report **3,911 photos**. One thing changes with it: the app keeps one photo to check that your phone reads pictures as the Mac does, the first of the index. That is the questioned *Acanthurus coeruleus*. The builder swaps in the next one and **prints a credit line, which must be added to `DiveID/Core/Models/CatalogueAttribution.swift`** before you build. Then run the photo tests on the phone, as [the index's page](../../../Tools/PhotoIndex/README.md) says.

**Each is the only photo of its species.** Without it, these 15 species can't be found by photo until a better one is chosen. They stay findable by description.
