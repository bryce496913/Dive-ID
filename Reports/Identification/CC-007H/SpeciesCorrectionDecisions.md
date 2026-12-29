# Species corrections waiting for your decision

Codex's requests CX-008-R2 to R28, checked on 2026-12-29: 62 questions about 61 species. **Nothing in the catalogue has been changed**, and no artwork is made invalid by this list.
Every value questioned here is the same in FishBase, the catalogue's source. So these are its errors or gaps, not the import's.

All fields, with full species IDs: [SpeciesCorrectionDecisions.csv](SpeciesCorrectionDecisions.csv).

## What to answer

Copy this, change what you want, and paste it back:

```text
A: approve all            (or: all except …)
B: approve all            (or: all except …)
C: take the number out    (or: leave it)
F: drop "Atlantic"        (or: leave it)
```

D, E, G and H need no answer now.

## A. Ten corrections with good evidence

**Approve all, or name the ones you don't.**

| Request | Species | Now | Proposed | Evidence | Doubt | Effect on search | Class |
|---|---|---|---|---|---|---|---|
| R9 | Four-banded butterflyfish, *Chaetodon hoefleri*, `472746b8` | Dorsal fin: 11 spines, 1–24 soft rays | 11 spines, 21–24 soft rays | [Wikipedia](https://en.wikipedia.org/wiki/Chaetodon_hoefleri) gives 21–24; a first digit is missing. FishBase has the same value as the record | Low | None: the search doesn't compare spine and ray counts | Clear transcription error |
| R12 | Spotfin hogfish, *Bodianus pulchellus*, `783760fb` | Dorsal fin: 9 spines | 11 or 12 spines | [Fishes of Texas](https://fishesoftexas.org/taxa/bodianus-pulchellus): 11 or 12, usually 12. An FAO key: 11 | Low that 9 is wrong; the range covers both sources | None: the search doesn't compare spine and ray counts | Description correction |
| R12 | Harlequin tuskfish, *Choerodon fasciatus*, `cbe71b88` | Mentions barbels | Take "barbels" out | FishBase's own marking field says it. No source was found that describes them, and barbels aren't a wrasse feature | Low; no description of the species was read in full | Small: a diver's "whiskers" would fit it by mistake | Description correction |
| R13 | Joan's fairy-warsse, *Cirrhilabrus joanallenae*, `4255dcd1` | Joan's fairy-warsse | Joan's fairy-wrasse | A letter swap, in FishBase itself. [Pierre Wildlife](https://www.pierrewildlife.com/searchspecies/fishes/perchlike-fishes/wrasses/cirrhilabrusjoanallenae/) writes "fairy wrasse" | None | **A search for the right spelling depends on typo help** | Common-name correction |
| R16 | Triplespot wrasse, *Halichoeres trispilus*, `cba847ac` | Dorsal 21 spines and 12 rays; anal 15 spines and 12 rays | Dorsal 9 spines, 12 rays; anal 3 spines, 12 rays | 21 = 9 + 12 and 15 = 3 + 12: the totals are in the spine fields. IX and III are usual in *Halichoeres* | Low | None: the search doesn't compare spine and ray counts | Clear transcription error |
| R18 | Blue parrotfish, *Scarus coeruleus*, `2fa29148` | Anal fin: 2 spines, 9 rays | 3 spines, 9 rays | [Reef Fishes of the Greater Caribbean](https://coralreeffish.com/scaridae.html): every Caribbean parrotfish has D IX,10 and A III,9 | Low | None: the search doesn't compare spine and ray counts | Description correction |
| R19 | Greenblotch parrotfish, *Sparisoma atomarium*, `e7b86872` | Anal fin: 2 spines, 9 rays | 3 spines, 9 rays | [Reef Fishes of the Greater Caribbean](https://coralreeffish.com/scaridae.html): every Caribbean parrotfish has D IX,10 and A III,9 | Low | None: the search doesn't compare spine and ray counts | Description correction |
| R21 | Monrovia doctorfish, *Acanthurus monroviae*, `ee7bb8e1` | Anal fin: 6 spines, 24–26 rays | 3 spines, 23–26 rays | [Naturalis, Fishes of the NE Atlantic and Mediterranean](https://fishes-fnam.linnaeus.naturalis.nl/linnaeus_ng/app/views/species/taxon.php?id=109319), page read. FishBase and Wikipedia say VI | Low: surgeonfishes have III | None: the search doesn't compare spine and ray counts | Description correction |
| R22 | Bignose unicornfish, *Naso vlamingii*, `fea77130` | Anal fin: 3 spines | 2 spines | [Wikipedia](https://en.wikipedia.org/wiki/Naso_vlamingii) gives 2, as for the whole genus | Low | None: the search doesn't compare spine and ray counts | Description correction |
| R22 | Yellowfin hind, *Cephalopholis hemistiktos*, `8775da1c` | Dorsal 9 spines, 8–10 rays; tail "truncate" | Dorsal 9 spines, 14 (rarely 15) rays; tail rounded | [FAO Groupers of the World](https://www.fao.org/docrep/pdf/009/t0540e/t0540e07.pdf), read: IX,14; III,8–10; "caudal fin well rounded" | Very low | The tail matters: "rounded tail" should fit it | Description correction |

## B. Five ranges that put a species in the wrong region

**Approve all, or name the ones you don't. These change what a regional search shows.**

| Request | Species | Now | Proposed | Evidence | Doubt | Effect on search | Class |
|---|---|---|---|---|---|---|---|
| R10 | Cherubfish, *Centropyge argi*, `e2b25593` | Atlantic and Pacific; in the Indo-Pacific region | Atlantic only | FishBase lists area 71 (Western Central Pacific) as native; every description read gives the western Atlantic | Low to medium: no paper on the Pacific entry was found | **In the Indo-Pacific search by mistake** | Description correction |
| R14 | Mediterranean rainbow wrasse, *Coris julis*, `1a2db6db` | Atlantic, Pacific, Mediterranean; in the Indo-Pacific region | Atlantic and Mediterranean | FishBase lists area 71 as native; [Wikipedia](https://en.wikipedia.org/wiki/Mediterranean_rainbow_wrasse) gives the Mediterranean and eastern Atlantic | Low | **In the Indo-Pacific search by mistake** | Description correction |
| R14 | Red hogfish, *Decodon puellaris*, `a72027cd` | Atlantic and Pacific; in the Pacific Coast region | Western Atlantic | FishBase lists area 87 (Southeast Pacific); [Wikipedia](https://en.wikipedia.org/wiki/Decodon_puellaris) gives the western Atlantic | Low to medium | **In the Pacific Coast search by mistake** | Description correction |
| R20 | Whitespotted surgeonfish, *Acanthurus guttatus*, `4f2f87f1` | Atlantic, Indian and Pacific; in the Tropical Atlantic region | Indian and Pacific Oceans | FishBase marks area 31 (Western Central Atlantic) as **introduced**, not native | Whether a population lives there | **In the Tropical Atlantic search because of an introduction** | Description correction |
| R23 | Atlantic goliath grouper, *Epinephelus itajara*, `59e8568d` | Atlantic and Pacific; in the Pacific Coast region | Atlantic only; the Pacific fish is *E. quinquefasciatus* | The [Pacific goliath grouper](https://en.wikipedia.org/wiki/Pacific_Goliath_grouper) was split off as its own species. FishBase still lists areas 77 and 87 | Low. *E. quinquefasciatus* isn't in the catalogue, so Pacific divers would lose the nearest match | **In the Pacific Coast search as the wrong species** | Taxonomic correction |

## C. One impossible number

**Take the number out until the description is read?**

| Request | Species | Now | Proposed | Evidence | Doubt | Effect on search | Class |
|---|---|---|---|---|---|---|---|
| R3 | Banggai damselfish, *Amblypomacentrus clarus*, `5444daae` | Anal fin: 2 spines, 12–2 soft rays | Take the soft-ray range out until the original description is read | A range can't fall from 12 to 2. FishBase has the same value as the record | The right upper number isn't known. The original description (Allen & Adrim 2000) wasn't read | None: the search doesn't compare spine and ray counts | Clear transcription error |

## D. Seven counts or splits that need a page read first

**Nothing to approve yet. Recommended: let the next data pass read the named descriptions.**

| Request | Species | Now | Proposed | Evidence | Doubt | Effect on search | Class |
|---|---|---|---|---|---|---|---|
| R4 | Silver demoiselle, *Neopomacentrus anabatoides*, `e06021d8` | Dorsal fin: 2 spines | Probably 13 (XIII is usual in the family) | FishBase has the same value as the record. It equals the anal count, which suggests a field copied twice | No description of this species was read | None: the search doesn't compare spine and ray counts | Insufficient evidence |
| R4 | Big-scale parma, *Parma oligolepis*, `bea3a66c` | Dorsal fin: 2 spines | Probably 13 (XIII is usual in the family) | FishBase has the same value as the record. It equals the anal count, which suggests a field copied twice | No description of this species was read | None: the search doesn't compare spine and ray counts | Insufficient evidence |
| R5 | Brown damsel, *Pomacentrus opisthostigma*, `8ec65769` | Anal fin: 14 spines | Probably 14 soft rays, in the wrong field | Damselfishes have 2 anal spines. FishBase has the same value as the record | The number of soft rays isn't confirmed for the species | None: the search doesn't compare spine and ray counts | Insufficient evidence |
| R6 | Orange spotted damselfish, *Pomacentrus spilotoceps*, `65b348e5` | Dorsal fin: 8 spines, 14–15 soft rays | Probably 13 spines | FishBase has the same value as the record. 61 of 63 *Pomacentrus* records have 13 or 14; one other also has 8 | The original description (Randall 2002, aqua 5(4)) wasn't read | None: the search doesn't compare spine and ray counts | Insufficient evidence |
| R17 | Labropsis polynesica, *Labropsis polynesica*, `016e4ddd` | Dorsal 8–10 spines; anal 2 spines | Not known; IX and III are usual in the family | FishBase has the same value as the record | The original description (Randall 1981, Micronesica) wasn't read | None: the search doesn't compare spine and ray counts | Insufficient evidence |
| R23 | Saddletail grouper, *Epinephelus daemelii*, `80491e55` | Dorsal 9 spines, 14 rays | 11 spines, 14 rays | A search excerpt of the FAO grouper guide says XI,14; the page itself couldn't be opened | The page wasn't read. All other *Epinephelus* here have 11 | None: the search doesn't compare spine and ray counts | Insufficient evidence |
| R26 | Whitecap goby, *Lotilia graciliosa*, `98c8f995` | Anal 1–9 spines, 9 rays; Indian and Pacific Oceans | 1 spine, 9 rays; Red Sea and western Indian Ocean | The count reads as I,9. [A 2012 revision](https://publication.plazi.org/GgServer/html/03E57B22457CFFB0FF75B196C1D7CB7B) (Zootaxa 3362: 54–64) gives the western Pacific fish a name of its own, *L. klausewitzi* | The count is likely; the split needs a decision on which name the record means | Pacific divers would lose the match unless the second species is added | Scientifically disputed |

**A pattern worth knowing:** eight more damselfishes have 7 or 8 dorsal spines recorded where 13 is usual (VIII for XIII, by the look of it): *Abudefduf bengalensis, A. conformis, Amblyglyphidodon indicus, A. orbicularis, Chrysiptera giti, Neopomacentrus aquadulcis, Plectroglyphidodon sagmarius, Pomacentrus microspilus*. Codex didn't ask about them. They belong with group D.

## E. Colours without a place or form

**Nothing to approve yet. Each needs a source that says which part, form or age.**

| Request | Species | Now | Proposed | Evidence | Doubt | Effect on search | Class |
|---|---|---|---|---|---|---|---|
| R4 | Regal demoiselle, *Neopomacentrus cyanomos*, `6de2af00` | Yellow tail / White tail | Say which part or population is which | The record has no part or phase for either colour. FishBase has the same value as the record | Which text goes with which population | Small: a diver's yellow or white tail both fit it | Description correction |
| R10 | Cocos-Keeling angelfish, *Centropyge colini*, `29dae23e` | Colours: yellow | Add blue or violet on the back | Codex reports a violet back in the photo; no text read says where it starts | A photo alone is one animal | Small: a diver's "yellow and blue" fits it less well than it should | Description correction |
| R11 | Orange angelfish, *Centropyge fisheri*, `9dd85b0c` | Yellow tail / Blue tail / Orange tail | Say which form or part has which | FishBase has the same value as the record, without parts | Colour forms differ by place | Small: three tail colours all fit it | Description correction |
| R11 | Conspicuous angelfish, *Chaetodontoplus conspicillatus*, `dd55dd5f` | Yellow and black pectoral fins and tail | Say which part of each fin is black | FishBase gives both without the part | The order of the two colours | Small | Description correction |
| R14 | Yellowtail tubelip, *Diproctacanthus xanthurus*, `68577542` | Black tail; name means yellow tail | Yellow tail, if the black is the stripe running up to it | The scientific and common names both say yellow tail; the photo agrees | The young have other colours | A diver's "yellow tail" counts against it | Anatomical inconsistency |
| R15 | Halichoeres socialis, *Halichoeres socialis*, `82b40c2d` | Black tail | Dark spot at the tail base | The photo shows a dark spot at the base and clear rays | One photo | Small | Description correction |

## F. "Atlantic" because of South Africa

**One rule for all: drop "Atlantic" from the text when area 47 is the only Atlantic area and the species is otherwise Indo-Pacific? Recommended: yes. It changes words only.**

Evidence: FishBase lists it as native in area 47 (Southeast Atlantic), with South Africa. The coast there turns from Indian to Atlantic Ocean. No regional search uses that area, so matches don't change.

Nebulous wrasse (*Halichoeres nebulosus*, R15), Bluestreak cleaner wrasse (*Labroides dimidiatus*, R16), Marbled parrotfish (*Leptoscarus vaigiensis*, R17), Cutribbon wrasse (*Stethojulis interrupta*, R19), Three-ribbon wrasse (*Stethojulis strigiventer*, R19), Blunthead wrasse (*Thalassoma amblycephalum*, R19), Sixbar wrasse (*Thalassoma hardwicke*, R20), Moon wrasse (*Thalassoma lunare*, R20), Surge wrasse (*Thalassoma purpureum*, R20), Fivestripe wrasse (*Thalassoma quinquevittatum*, R20), Christmas wrasse (*Thalassoma trilobatum*, R20), Eyestripe surgeonfish (*Acanthurus dussumieri*, R20), Brown surgeonfish (*Acanthurus nigrofuscus*, R21), Convict surgeonfish (*Acanthurus triostegus*, R21).

## G. Reference photos that can't be used

No record is in question. These wait for a verified adult photo, so their class is *Insufficient evidence*. What each photo shows is Codex's description; I didn't open them:

Tomtate grunt (*Haemulon aurolineatum*, R2: shows water, rocks and palms, no fish that can be made out); Piked dogfish (*Squalus acanthias*, R7: shows herring from a dogfish's stomach); Cuckoo ray (*Leucoraja naevus*, R8: seems to show egg cases or another life stage); Thornback ray (*Raja clavata*, R8: seems to show egg cases or another life stage); Yellownose skate (*Zearaja chilensis*, R8: seems to show egg cases or another life stage); Threebanded butterflyfish (*Chaetodon humeralis*, R9: shows a seabird); Rusty angelfish (*Centropyge ferrugata*, R10: has several animals and the target isn't clear); Brown surgeonfish (*Acanthurus nigrofuscus*, R21: shows an orange fish whose age and name aren't sure); Red grouper (*Epinephelus morio*, R24: shows a bird with a small fish); Knysna seahorse (*Hippocampus capensis*, R27: shows a swimming bird); Lined seahorse (*Hippocampus erectus*, R27: shows a bird with prey); Long-snouted seahorse (*Hippocampus guttulatus*, R28: is hidden by a gull); Pacific seahorse (*Hippocampus ingens*, R28: is half under water with a bird).

## H. Already solved

5 snappers with a "truncate" tail (R25): *Lutjanus boutton*, *Lutjanus coeruleolineatus*, *Lutjanus dodecacanthoides*, *Lutjanus ehrenbergii*, *Lutjanus quinquelineatus*. The word is set aside for every species since this pass (D-CC-46). Their records stay as they are.

*Bodianus parrae* (R12): the record already lists *Clepticus parrae*, and either name finds the Creole wrasse.

## Effect on artwork

- Artwork to draw again: **none for certain**. Codex should check that the draft of *Bodianus pulchellus* doesn't show nine spines.
- *Cephalopholis hemistiktos* needs a **rounded** tail when it is drawn.
- The other species are on hold, or the correction is only about words or range.

## How far the evidence goes

- Read in full: the FAO grouper chapter for *C. hemistiktos* and the Naturalis page for *A. monroviae*. FishBase values come from its pinned tables.
- The other links were read as search summaries or encyclopedia articles, by an agent. That is enough to propose a correction, not to call it verified.
- Not reached: Allen & Adrim 2000, Randall 1981, Randall 2002, and the FAO page for *E. daemelii*.

## By class

| Class | Questions |
|---|---:|
| Insufficient evidence | 19 |
| Description correction | 16 |
| Scientifically disputed | 15 |
| Duplicate or already resolved | 6 |
| Clear transcription error | 3 |
| Common-name correction | 1 |
| Anatomical inconsistency | 1 |
| Taxonomic correction | 1 |

After your answer, the approved rows become reviewed corrections in a later pass, and the export tells Codex which species changed.
