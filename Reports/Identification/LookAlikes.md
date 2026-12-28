# Telling look-alikes apart

Made by `Tools/Identification/look_alikes.py`; don't edit it by hand. Every pair is in `Data/Identification/Enrichment/Distinctions.jsonl`.

2,935 pairs of similar species have a recorded difference. A trait missing from either is never called one: the other may have it too.
The search gives no pair a bonus. The same traits are compared with what a diver describes. Nobody has reviewed these.

| Group | Species | Pairs told apart | Most often by |
|---|---:|---:|---|
| Surgeonfish and tangs | 80 | 137 | tail colour (69), dorsal fin colour (17), body stripes direction (15), body stripes colour (9) |
| Butterflyfish | 120 | 235 | body stripes count (42), body stripes direction (31), tail colour (24), body colour (21) |
| Bannerfish | 6 | 8 | dorsal fin colour (3), tail colour (3), body stripes count (2), body colour (2) |
| Angelfish | 83 | 155 | tail colour (50), body colour (23), dorsal fin colour (15), head colour (12) |
| Clownfish | 29 | 62 | body stripes count (25), tail colour (18), head stripes colour (5), body stripes direction (4) |
| Wrasses | 459 | 321 | body stripes direction (52), body stripes colour (41), body stripes count (39), body spots colour (36) |
| Parrotfish | 88 | 20 | tail stripes colour (5), body spots colour (3), body colour (3), body stripes colour (3) |
| Triggerfish | 37 | 15 | tail colour (5), body stripes count (3), dorsal fin colour (2), side stripes colour (2) |
| Reef sharks | 39 | 27 | side stripes count (9), fins edge colour (6), tail edge colour (6), pectoralFin edge colour (5) |
| Stingrays | 21 | 0 | – |
| Moray eels | 158 | 113 | body spots colour (54), body colour (26), body stripes direction (13), head colour (6) |
| Crustaceans | 133 | 13 | body colour (3), body stripes colour (3), body stripes count (3), antennae colour (3) |

## Often confused by divers

The 44 pairs in `Data/Identification/ConfusedPairs.txt`, across genera too. An agent chose them; nobody has reviewed the list. Where nothing recorded differs, that is the gap to research.

| Pair | What differs (first / second) | Alike |
|---|---|---|
| Barber surgeonfish (*Acanthurus bahianus*) / Doctorfish (*Acanthurus chirurgus*) | tail: brown and olive / blue | colour, body; colour, dorsalFin edge; stripes colour |
| Atlantic Blue Tang (*Acanthurus coeruleus*) / Palette surgeonfish (*Paracanthurus hepatus*) | stripes colour: gray / black | colour, body |
| Japan surgeonfish (*Acanthurus japonicus*) / Whitecheek surgeonfish (*Acanthurus nigricans*) | dorsalFin edge: orange and red / blue; tail base: yellow / black | colour, body; colour, tail; shape |
| Powderblue surgeonfish (*Acanthurus leucosternon*) / Palette surgeonfish (*Paracanthurus hepatus*) | anal fin: white / blue; dorsal fin: yellow / blue; stripes colour: white / black | colour, body; colour, tail |
| Spotted Eagle Ray (*Aetobatus narinari*) / Ocellated eagle ray (*Aetobatus ocellatus*) | **nothing recorded for both** | colour, belly; spots colour |
| Yellowtail clownfish (*Amphiprion clarkii*) / Tomato clownfish (*Amphiprion frenatus*) | stripes count: 2 and 3 / 1 | colour, tail; shape; stripes colour |
| Clown anemonefish (*Amphiprion ocellaris*) / Orange clownfish (*Amphiprion percula*) | **nothing recorded for both** | colour, body; colour, fins edge; stripes colour |
| False cleanerfish (*Aspidontus taeniatus*) / Bluestreak cleaner wrasse (*Labroides dimidiatus*) | **nothing recorded for both** | colour, body; stripes colour; stripes colour, side |
| Clown triggerfish (*Balistoides conspicillum*) / Titan triggerfish (*Balistoides viridescens*) | **nothing recorded for both** | colour, analFin; colour, body; colour, dorsalFin |
| Green humphead parrotfish (*Bolbometopon muricatum*) / Humphead wrasse (*Cheilinus undulatus*) | **nothing recorded for both** | colour, body |
| Edible crab (*Cancer pagurus*) / Clown crab (*Carpilius maculatus*) | body: brown / pink and white | – |
| Silvertip shark (*Carcharhinus albimarginatus*) / Grey reef shark (*Carcharhinus amblyrhynchos*) | fins edge: white / dark; pectoralFin edge: white / black and dark; pelvicFin edge: white / black and dark; tail edge: white / black | colour, back; colour, belly; colour, body |
| Silvertip shark (*Carcharhinus albimarginatus*) / Whitetip reef shark (*Triaenodon obesus*) | **nothing recorded for both** | colour, back; colour, belly; colour, body |
| Grey reef shark (*Carcharhinus amblyrhynchos*) / Blacktip reef shark (*Carcharhinus melanopterus*) | **nothing recorded for both** | colour, back; colour, belly; colour, body |
| Blacktip shark (*Carcharhinus limbatus*) / Blacktip reef shark (*Carcharhinus melanopterus*) | **nothing recorded for both** | colour, back; colour, belly; colour, body |
| Oceanic whitetip shark (*Carcharhinus longimanus*) / Whitetip reef shark (*Triaenodon obesus*) | spots colour: white / dark | colour, back; colour, belly; colour, body |
| Lemonpeel angelfish (*Centropyge flavissima*) / Yellow tang (*Zebrasoma flavescens*) | **nothing recorded for both** | colour, body; colour, fins; colour, tail |
| Yellow angelfish (*Centropyge heraldi*) / Yellow tang (*Zebrasoma flavescens*) | **nothing recorded for both** | colour, body; colour, fins; colour, tail |
| Diagonal butterflyfish (*Chaetodon fasciatus*) / Raccoon butterflyfish (*Chaetodon lunula*) | **nothing recorded for both** | colour, body; colour, dorsalFin; stripes colour |
| Copperband butterflyfish (*Chelmon rostratus*) / Forcepsfish (*Forcipiger flavissimus*) | head: white / dark | colour, body; colour, fins; eyespot colour |
| Daisy parrotfish (*Chlorurus sordidus*) / Common parrotfish (*Scarus psittacus*) | **nothing recorded for both** | colour, body |
| Starry moray (*Echidna nebulosa*) / Turkey moray (*Gymnothorax meleagris*) | body: white / dark | spots colour |
| Forcepsfish (*Forcipiger flavissimus*) / Longnose butterflyfish (*Forcipiger longirostris*) | **nothing recorded for both** | colour, analFin; colour, back; colour, belly |
| Nurse shark (*Ginglymostoma cirratum*) / Tawny nurse shark (*Nebrius ferrugineus*) | **nothing recorded for both** | colour, body |
| Nurse shark (*Ginglymostoma cirratum*) / Zebra shark (*Stegostoma tigrinum*) | **nothing recorded for both** | colour, body; spots colour |
| Yellow-edged moray (*Gymnothorax flavimarginatus*) / Giant moray (*Gymnothorax javanicus*) | head: gray / yellow | colour, body; spots colour |
| Pennant coralfish (*Heniochus acuminatus*) / False moorish idol (*Heniochus diphreutes*) | **nothing recorded for both** | colour, body; colour, dorsalFin; colour, eye |
| Pennant coralfish (*Heniochus acuminatus*) / Moorish idol (*Zanclus cornutus*) | tail: yellow / black | colour, body; colour, dorsalFin; colour, head |
| False moorish idol (*Heniochus diphreutes*) / Moorish idol (*Zanclus cornutus*) | tail: yellow / black; stripes direction: diagonal / vertical | colour, body; colour, dorsalFin; colour, head |
| Angelfish (*Holacanthus bermudensis*) / Queen Angelfish (*Holacanthus ciliaris*) | body: yellow / blue | colour, pelvicFin; colour, tail; spots colour, forehead |
| European lobster (*Homarus gammarus*) / Caribbean spiny lobster (*Panulirus argus*) | **nothing recorded for both** | – |
| Southern stingray (*Hypanus americanus*) / Round ribbontail ray (*Taeniurops meyeni*) | **nothing recorded for both** | colour, back; colour, belly; colour, body |
| Bluestreak cleaner wrasse (*Labroides dimidiatus*) / Bluestriped fangblenny (*Plagiotremus rhinorhynchos*) | **nothing recorded for both** | colour, belly; colour, body; stripes colour |
| Bluestreak cleaner wrasse (*Labroides dimidiatus*) / Bluehead (*Thalassoma bifasciatum*) | stripes direction: horizontal / vertical | colour, body; stripes colour |
| Black triggerfish (*Melichthys niger*) / Pinktail triggerfish (*Melichthys vidua*) | anal fin: black / white; dorsal fin: black / white; tail: black / pink | – |
| Black triggerfish (*Melichthys niger*) / Red-toothed triggerfish (*Odonus niger*) | **nothing recorded for both** | colour, body |
| Blue-spotted stingray (*Neotrygon kuhlii*) / Ribbontail stingray (*Taeniura lymma*) | **nothing recorded for both** | colour, eye; spots colour, back; spots colour |
| Caribbean spiny lobster (*Panulirus argus*) / Scalloped spiny lobster (*Panulirus homarus*) | **nothing recorded for both** | spots colour |
| Ornate spiny lobster (*Panulirus ornatus*) / Painted spiny lobster (*Panulirus versicolor*) | antennae: pink and red / white | colour, body; colour, legs |
| Cowtail stingray (*Pastinachus sephen*) / Round ribbontail ray (*Taeniurops meyeni*) | **nothing recorded for both** | colour, back; colour, belly; colour, body |
| Gray angelfish (*Pomacanthus arcuatus*) / French Angelfish (*Pomacanthus paru*) | body: gray / black; fins: gray / black; tail edge: blue and gray / yellow | colour, mouth; colour, snout; stripes colour, forehead |
| Emperor angelfish (*Pomacanthus imperator*) / Regal angelfish (*Pygoplites diacanthus*) | body: blue / orange; side stripes direction: horizontal / vertical | colour, tail; shape; stripes colour, analFin |
| Devil firefish (*Pterois miles*) / Red Lionfish (*Pterois volitans*) | **nothing recorded for both** | colour, body; stripes colour; stripes colour, fins |
| Queen parrotfish (*Scarus vetula*) / Stoplight Parrotfish (*Sparisoma viride*) | **nothing recorded for both** | – |

## Surgeonfish and tangs

| Pair | What differs (first / second) |
|---|---|
| Achilles tang (*Acanthurus achilles*) / Eyestripe surgeonfish (*Acanthurus dussumieri*) | dorsal fin: black / orange and yellow; tail: orange / blue |
| Eyestripe surgeonfish (*Acanthurus dussumieri*) / Orangespot surgeonfish (*Acanthurus olivaceus*) | tail: blue / brown |
| Powderblue surgeonfish (*Acanthurus leucosternon*) / Palette surgeonfish (*Paracanthurus hepatus*) | anal fin: white / blue; dorsal fin: yellow / blue; stripes colour: white / black |
| Lined surgeonfish (*Acanthurus lineatus*) / Orangespot surgeonfish (*Acanthurus olivaceus*) | stripes count: 10 / 1 |
| Indian sail-fin surgeonfish (*Zebrasoma desjardinii*) / Yellow tang (*Zebrasoma flavescens*) | body: gray / yellow |
| Indian sail-fin surgeonfish (*Zebrasoma desjardinii*) / Yellowtail tang (*Zebrasoma xanthurum*) | anal fin: brown / blue; dorsal fin: brown / blue |
| Yellow tang (*Zebrasoma flavescens*) / Yellowtail tang (*Zebrasoma xanthurum*) | body: yellow / blue and purple |
| Achilles tang (*Acanthurus achilles*) / Barber surgeonfish (*Acanthurus bahianus*) | stripes direction: horizontal / vertical |

## Butterflyfish

| Pair | What differs (first / second) |
|---|---|
| Threadfin butterflyfish (*Chaetodon auriga*) / Foureye butterflyfish (*Chaetodon capistratus*) | fins: yellow / gray |
| Threadfin butterflyfish (*Chaetodon auriga*) / Raccoon butterflyfish (*Chaetodon lunula*) | head stripes colour: black / white |
| Threadfin butterflyfish (*Chaetodon auriga*) / Melon butterflyfish (*Chaetodon trifasciatus*) | body: white / orange and pink; tail: yellow / black |
| Blacktail butterflyfish (*Chaetodon austriacus*) / Melon butterflyfish (*Chaetodon trifasciatus*) | tail base: black / orange and red; stripes count: 2 / 3 |
| Blacktail butterflyfish (*Chaetodon austriacus*) / Arabian butterflyfish (*Chaetodon melapterus*) | dorsal fin: white / black |
| Foureye butterflyfish (*Chaetodon capistratus*) / Spotfin butterflyfish (*Chaetodon ocellatus*) | fins: gray / yellow |
| Foureye butterflyfish (*Chaetodon capistratus*) / Vagabond butterflyfish (*Chaetodon vagabundus*) | stripes count: 1 / 2 |
| Raccoon butterflyfish (*Chaetodon lunula*) / Pacific double-saddle butterflyfish (*Chaetodon ulietensis*) | stripes count: 1 / 2 |

## Bannerfish

| Pair | What differs (first / second) |
|---|---|
| Pennant bannerfish (*Heniochus chrysostomus*) / Red Sea bannerfish (*Heniochus intermedius*) | dorsal fin: black / yellow; tail: black / yellow; stripes count: 3 / 2 |
| Pennant bannerfish (*Heniochus chrysostomus*) / Masked bannerfish (*Heniochus monoceros*) | stripes direction: diagonal / vertical |
| Red Sea bannerfish (*Heniochus intermedius*) / Masked bannerfish (*Heniochus monoceros*) | dorsal fin: yellow / black; tail: yellow / black |
| Red Sea bannerfish (*Heniochus intermedius*) / Phantom bannerfish (*Heniochus pleurotaenia*) | dorsal fin: yellow / black; tail: yellow / black; stripes count: 2 / 3 |
| Red Sea bannerfish (*Heniochus intermedius*) / Horned bannerfish (*Heniochus varius*) | anal fin: yellow / dark; body: white / black and brown; side stripes colour: black / white |
| Masked bannerfish (*Heniochus monoceros*) / Singular bannerfish (*Heniochus singularius*) | eye stripes colour: white / black and dark |
| Masked bannerfish (*Heniochus monoceros*) / Horned bannerfish (*Heniochus varius*) | body: white / black and brown |
| Singular bannerfish (*Heniochus singularius*) / Horned bannerfish (*Heniochus varius*) | dorsal fin stripes colour: black / white |

## Angelfish

| Pair | What differs (first / second) |
|---|---|
| Bluering angelfish (*Pomacanthus annularis*) / Emperor angelfish (*Pomacanthus imperator*) | body: brown and orange and yellow / blue |
| Emperor angelfish (*Pomacanthus imperator*) / Regal angelfish (*Pygoplites diacanthus*) | body: blue / orange; side stripes direction: horizontal / vertical |
| Bicolor angelfish (*Centropyge bicolor*) / Pearlscale angelfish (*Centropyge vrolikii*) | tail: yellow / black |
| Lemonpeel angelfish (*Centropyge flavissima*) / Russet angelfish (*Centropyge potteri*) | stripes direction: ring / vertical |
| Angelfish (*Holacanthus bermudensis*) / Clarion angelfish (*Holacanthus clarionensis*) | side stripes colour: blue / white |
| Bluering angelfish (*Pomacanthus annularis*) / Gray angelfish (*Pomacanthus arcuatus*) | tail edge: yellow / blue and gray; stripes direction: diagonal and horizontal and ring / vertical |
| Bluering angelfish (*Pomacanthus annularis*) / Yellowbar angelfish (*Pomacanthus maculosus*) | stripes colour: blue / yellow |
| Bluering angelfish (*Pomacanthus annularis*) / Bluegirdle angelfish (*Pomacanthus navarchus*) | stripes direction: diagonal and horizontal and ring / vertical |

## Clownfish

| Pair | What differs (first / second) |
|---|---|
| Skunk clownfish (*Amphiprion akallopisos*) / Yellow clownfish (*Amphiprion sandaracinos*) | tail: white / orange; stripes direction: horizontal / diagonal and vertical |
| Twoband anemonefish (*Amphiprion bicinctus*) / Orange clownfish (*Amphiprion percula*) | stripes count: 2 / 1 and 3 |
| Tomato clownfish (*Amphiprion frenatus*) / Pink anemonefish (*Amphiprion perideraion*) | tail: orange and red / white |
| Orange clownfish (*Amphiprion percula*) / Pink anemonefish (*Amphiprion perideraion*) | side stripes count: 3 / 1; side stripes direction: vertical / horizontal |
| Orange clownfish (*Amphiprion percula*) / Saddleback clownfish (*Amphiprion polymnus*) | fins stripes colour: black / white |
| Pink anemonefish (*Amphiprion perideraion*) / Yellow clownfish (*Amphiprion sandaracinos*) | eye: dark / yellow; tail: white / orange |
| Skunk clownfish (*Amphiprion akallopisos*) / Seychelles anemonefish (*Amphiprion fuscocaudatus*) | stripes direction: horizontal / vertical |
| Skunk clownfish (*Amphiprion akallopisos*) / Madagascar anemonefish (*Amphiprion latifasciatus*) | stripes direction: horizontal / vertical |

## Wrasses

| Pair | What differs (first / second) |
|---|---|
| Bluespotted wrasse (Anampses caeruleopunctatus) (*Anampses caeruleopunctatus*) / Geographic wrasse (*Anampses geographicus*) | head: brown and orange / blue; tail edge: blue / white |
| Bluespotted wrasse (Anampses caeruleopunctatus) (*Anampses caeruleopunctatus*) / New Guinea wrasse (*Anampses neoguinaicus*) | anal fin: red / blue; tail: brown and red / white |
| Geographic wrasse (*Anampses geographicus*) / Yellowbreasted wrasse (*Anampses twistii*) | head: blue / yellow; mouth: white / red |
| New Guinea wrasse (*Anampses neoguinaicus*) / Yellowbreasted wrasse (*Anampses twistii*) | anal fin: blue / brown; tail: white / pink and red |
| Redbreasted wrasse (*Cheilinus fasciatus*) / Broomtail wrasse (*Cheilinus lunulatus*) | spots colour: black and blue and red / white |
| Blueside wrasse (*Cirrhilabrus cyanopleura*) / Lubbock's wrasse (*Cirrhilabrus lubbocki*) | body: white / red |
| Bluespotted wrasse (Anampses caeruleopunctatus) (*Anampses caeruleopunctatus*) / Red tail wrasse (*Anampses chrysocephalus*) | stripes colour: black and blue and orange and red / white |
| Bluespotted wrasse (Anampses caeruleopunctatus) (*Anampses caeruleopunctatus*) / Blue-striped orange tamarin (*Anampses femininus*) | stripes direction: vertical / horizontal |

## Parrotfish

| Pair | What differs (first / second) |
|---|---|
| Midnight parrotfish (*Scarus coelestinus*) / Singapore parrotfish (*Scarus prasiognathos*) | head stripes colour: blue / orange |
| Globehead parrotfish (*Scarus globiceps*) / Tricolour parrotfish (*Scarus tricolor*) | stripes colour: pink / blue |
| Dusky parrotfish (*Scarus niger*) / Singapore parrotfish (*Scarus prasiognathos*) | spots colour: green / white |
| Midnight parrotfish (*Scarus coelestinus*) / Striped parrotfish (*Scarus iseri*) | eye stripes count: 1 / 2 |
| Blue parrotfish (*Scarus coeruleus*) / Festive parrotfish (*Scarus festivus*) | body: blue / olive and yellow |
| Purple-brown parrotfish (*Scarus fuscopurpureus*) / Globehead parrotfish (*Scarus globiceps*) | stripes colour: white / pink; stripes direction: vertical / horizontal |
| Striped parrotfish (*Scarus iseri*) / Singapore parrotfish (*Scarus prasiognathos*) | stripes colour: white / orange |
| Dusky parrotfish (*Scarus niger*) / Zelinda's parrotfish (*Scarus zelindae*) | spots colour: green / white; spots count: 1 / 3-4; tail stripes colour: orange / white |

## Triggerfish

| Pair | What differs (first / second) |
|---|---|
| Grey triggerfish (*Balistes capriscus*) / Queen triggerfish (*Balistes vetula*) | stripes count: 3 / 1 and 2 |
| Black triggerfish (*Melichthys niger*) / Pinktail triggerfish (*Melichthys vidua*) | anal fin: black / white; dorsal fin: black / white; tail: black / pink |
| White-banded triggerfish (*Rhinecanthus aculeatus*) / Picasso triggerfish (*Rhinecanthus assasi*) | stripes direction: diagonal / horizontal |
| Gilded triggerfish (*Xanthichthys auromarginatus*) / Sargassum triggerfish (*Xanthichthys ringens*) | spots colour: white / brown and dark |
| White-banded triggerfish (*Rhinecanthus aculeatus*) / Wedgetail triggerfish (*Rhinecanthus rectangulus*) | side stripes colour: white / black; stripes count: 1 and 3 / 2; eye stripes direction: vertical / diagonal |
| Picasso triggerfish (*Rhinecanthus assasi*) / Wedgetail triggerfish (*Rhinecanthus rectangulus*) | tail: white / dark; stripes colour: black and blue / yellow; stripes count: 3 / 2 |
| Picasso triggerfish (*Rhinecanthus assasi*) / Blackbelly triggerfish (*Rhinecanthus verrucosus*) | tail: white / orange |
| Yellowmargin triggerfish (*Pseudobalistes flavimarginatus*) / Yellow-spotted triggerfish (*Pseudobalistes fuscus*) | tail: yellow / dark |

## Reef sharks

| Pair | What differs (first / second) |
|---|---|
| Silvertip shark (*Carcharhinus albimarginatus*) / Graceful shark (*Carcharhinus amblyrhynchoides*) | fins edge: white / black; side stripes count: 1 / 2 |
| Silvertip shark (*Carcharhinus albimarginatus*) / Grey reef shark (*Carcharhinus amblyrhynchos*) | fins edge: white / dark; pectoralFin edge: white / black and dark; pelvicFin edge: white / black and dark; tail edge: white / black |
| Silvertip shark (*Carcharhinus albimarginatus*) / Copper shark (*Carcharhinus brachyurus*) | pelvicFin edge: white / dark |
| Silvertip shark (*Carcharhinus albimarginatus*) / Spinner shark (*Carcharhinus brevipinna*) | tail edge: white / black |
| Silvertip shark (*Carcharhinus albimarginatus*) / Nervous shark (*Carcharhinus cautus*) | dorsalFin edge: white / black; pectoralFin edge: white / black; tail edge: white / black |
| Silvertip shark (*Carcharhinus albimarginatus*) / Whitecheek shark (*Carcharhinus dussumieri*) | dorsalFin edge: white / black |
| Silvertip shark (*Carcharhinus albimarginatus*) / Blacktip shark (*Carcharhinus limbatus*) | dorsalFin edge: white / black; pectoralFin edge: white / black; tail edge: white / black; stripes colour: white / dark |
| Silvertip shark (*Carcharhinus albimarginatus*) / Blacktip reef shark (*Carcharhinus melanopterus*) | dorsalFin edge: white / black; pectoralFin edge: white / black and dark; tail edge: white / black |

## Moray eels

| Pair | What differs (first / second) |
|---|---|
| Fimbriate moray (*Gymnothorax fimbriatus*) / Yellow-edged moray (*Gymnothorax flavimarginatus*) | head: green and yellow / gray |
| Fimbriate moray (*Gymnothorax fimbriatus*) / Geometric moray (*Gymnothorax griseus*) | head: green and yellow / dark |
| Fimbriate moray (*Gymnothorax fimbriatus*) / Giant moray (*Gymnothorax javanicus*) | body: white / brown |
| Yellow-edged moray (*Gymnothorax flavimarginatus*) / Geometric moray (*Gymnothorax griseus*) | body: yellow / gray and purple |
| Yellow-edged moray (*Gymnothorax flavimarginatus*) / Giant moray (*Gymnothorax javanicus*) | head: gray / yellow |
| Yellow-edged moray (*Gymnothorax flavimarginatus*) / Greyface moray (*Gymnothorax thyrsoideus*) | eye: red / white |
| Geometric moray (*Gymnothorax griseus*) / Giant moray (*Gymnothorax javanicus*) | head: dark / yellow |
| Starry moray (*Echidna nebulosa*) / Turkey moray (*Gymnothorax meleagris*) | body: white / dark |

## Crustaceans

| Pair | What differs (first / second) |
|---|---|
| Caribbean spiny lobster (*Panulirus argus*) / Painted spiny lobster (*Panulirus versicolor*) | stripes colour: red / black and white; stripes count: 1 / 2 |
| Ornate spiny lobster (*Panulirus ornatus*) / Painted spiny lobster (*Panulirus versicolor*) | antennae: pink and red / white |
| Edible crab (*Cancer pagurus*) / Clown crab (*Carpilius maculatus*) | body: brown / pink and white |
| Caribbean spiny lobster (*Panulirus argus*) / Pronghorn spiny lobster (*Panulirus penicillatus*) | spots count: 4 / 2; stripes colour: red / white |
| Caribbean spiny lobster (*Panulirus argus*) / Royal spiny lobster (*Panulirus regius*) | stripes colour: red / dark and white |
| Brown spiny lobster (*Panulirus echinatus*) / Ornate spiny lobster (*Panulirus ornatus*) | body: brown / blue and green |
| Ornate spiny lobster (*Panulirus ornatus*) / Pronghorn spiny lobster (*Panulirus penicillatus*) | legs: black and white / green and red |
| Pronghorn spiny lobster (*Panulirus penicillatus*) / Painted spiny lobster (*Panulirus versicolor*) | antennae: brown / white |
