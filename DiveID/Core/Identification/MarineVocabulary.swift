import Foundation

/// The words divers use, and what each one observes. Nothing here names a species: a phrase
/// gives an observation ("snake-like body"), and the evidence decides which animals fit.
enum MarineVocabulary {
    enum Adjective: Sendable, Hashable { case long, short, big, small, thin, wide, tall, pointed, blunt, forked, curved, flat, round, thick, sharp }

    enum Concept: Sendable, Hashable {
        case color(ColorDescription)
        case pattern(PatternKind, PatternOrientation?, ColorDescription?)
        case region(BodyRegion)
        case edge
        case orientation(PatternOrientation)
        case shape(ShapeClass)
        case adjective(Adjective)
        case feature(AnatomyFeature)
        case habitat(String)
        case behavior(String)
        case group(String)
        /// Something in the scene ("rock", "sponge", "boat"): never the animal, and a colour
        /// before it is not the animal's.
        case scenery
        case animalNoun
        case size(Double, Double)
        case lifeStage(SpeciesLifeStage)
        case negator, rather, uncertain, unobserved
        case and, or, stop
        /// "around", "near", "through": a place on or by something.
        case place
        /// "with", "eating", "following": what comes next is another animal or thing.
        case other
        case copula
        case like, shaped
        case number(Int)
        case many
        case half
        /// "Completely", "mostly": how much of the animal the colour beside it covers.
        case extent(ColorExtent)
        /// "Including the tail": the colour before goes for the parts after too.
        case including
        case skip
    }

    // MARK: Entries

    private static func color(_ words: String, _ pairs: [MarineColor: Double]) -> Concept { .color(ColorDescription(words: words, pairs)) }

    private static let colors: [String: Concept] = {
        var table: [String: Concept] = [:]
        for value in MarineColor.allCases { table[value.name] = .color(ColorDescription(value)) }
        func alias(_ words: String, _ base: MarineColor) {
            for word in words.split(separator: "|").map(String.init) { table[word] = .color(ColorDescription(words: word, Dictionary(uniqueKeysWithValues: MarineColor.allCases.map { ($0, ColorDescription.near[base]![$0] ?? 0) }))) }
        }
        alias("navy|royal blue|electric blue|neon blue|sky blue|bluish|blueish|indigo|cobalt", .blue)
        alias("golden|yellowish|yellowy|lemon", .yellow)
        alias("reddish|crimson|scarlet|ruby|blood red|brick red", .red)
        alias("brownish|chocolate|coffee|bronze", .brown)
        alias("greyish|grayish|greyi|charcoal|slate", .gray)
        alias("greenish|lime|emerald", .green)
        alias("orangey|orangish|peach|apricot|salmon|coral coloured|tangerine", .orange)
        alias("silvery|metallic|shiny|chrome", .silver)
        alias("whitish|ivory", .white)
        alias("blackish|jet black|inky", .black)
        alias("pinkish|pinky|rose|magenta", .pink)
        alias("purplish|purply|violet|lilac|lavender|mauve", .purple)
        table["gold"] = color("gold", [.yellow: 1, .orange: 0.5, .brown: 0.2])
        table["turquoise"] = color("turquoise", [.blue: 0.9, .green: 0.9]); table["teal"] = table["turquoise"]; table["aqua"] = table["turquoise"]; table["cyan"] = color("cyan", [.blue: 1, .green: 0.6])
        table["maroon"] = color("maroon", [.red: 0.95, .brown: 0.8, .purple: 0.3]); table["burgundy"] = table["maroon"]; table["rusty"] = color("rusty", [.red: 0.8, .brown: 0.8, .orange: 0.6]); table["copper coloured"] = color("copper", [.red: 0.6, .brown: 0.8, .orange: 0.8]); table["copper"] = table["copper coloured"]
        for word in ["tan", "beige", "sandy coloured", "sand coloured", "fawn", "khaki"] { table[word] = color(word, [.brown: 0.9, .yellow: 0.6, .white: 0.4, .gray: 0.4, .olive: 0.4]) }
        table["cream"] = color("cream", [.white: 0.9, .yellow: 0.6]); table["creamy"] = table["cream"]
        for word in ["dark", "dusky", "darker"] { table[word] = color("dark", [.black: 0.9, .brown: 0.8, .blue: 0.35, .gray: 0.35, .purple: 0.3, .olive: 0.4]) }
        for word in ["pale", "light", "paler", "lighter"] { table[word] = color("pale", [.white: 0.9, .gray: 0.55, .silver: 0.6, .yellow: 0.35, .pink: 0.3]) }
        return table
    }()

    private static let lists: [(Concept, String)] = [
        // Patterns.
        (.pattern(.stripes, nil, nil), "stripe|striped|stripy|stripey|stripe pattern|strip|band|banded|line|lined|streak|streaked"),
        (.pattern(.stripes, .vertical, nil), "bar|barred|vertical stripe|vertical line|vertical band|convict|zebra|zebra striped|zebra stripe|saddle bar"),
        (.pattern(.stripes, .horizontal, nil), "horizontal stripe|horizontal line|horizontal band|lengthwise stripe"),
        (.pattern(.stripes, .ring, nil), "ring|ringed"),
        (.pattern(.stripes, nil, nil), "tiger striped|wavy line|squiggle|squiggly line|squiggly|zigzag|scribble|chevron"),
        (.pattern(.spots, nil, nil), "spot|spotted|spotty|dot|dotted|dotty|speckle|speckled|freckle|freckled|polka dot|polka|leopard print|circle|fleck|flecked|speck|peppered"),
        (.pattern(.eyespot, nil, nil), "eyespot|eye spot|false eye|ocellu|ocellus|ocellated|fake eye"),
        (.pattern(.patches, nil, nil), "patch|patche|patchy|blotch|blotche|blotched|blotchy|mottled|mottling|marbled|splotch|splotche|splodge|blob|smudge|smudgy|smear|smeared"),
        (.pattern(.marks, nil, nil), "marking|bit|mark|swirl|teardrop|pattern on it"),
        (.pattern(.saddles, nil, nil), "saddle|saddled"),
        (.pattern(.net, nil, nil), "honeycomb|net pattern|netted|reticulated|reticulation|mesh|maze|mazelike|checkered|chequered|checked|lattice|scrawled|scribbled"),
        (.edge, "edge|edged|edging|margin|margined|border|bordered|rim|rimmed|tip|tipped|trim|trimmed|fringe|fringed|outline|outlined|bordering"),
        (.orientation(.vertical), "vertical|vertically|up and down|top to bottom"),
        (.orientation(.horizontal), "horizontal|horizontally|lengthwise|lengthway|along its body|along the body|down the side|down its side|along its side|along the side|head to tail|head to its tail|nose to tail|nose to its tail|nose to the tail|snout to tail|snout to its tail|mouth to tail|mouth to its tail|eye to tail|eye to its tail|gill to its tail|from head to tail|from its head to its tail|from nose to tail|from its nose to its tail|from the nose to the tail|from the head to the tail|from its nose to tail|from its head to tail|from mouth to tail|from its mouth to its tail|from its snout to its tail|from its eye to its tail|from eye to tail|from its gill to its tail"),
        (.orientation(.diagonal), "diagonal|diagonally|slanting|slanted|oblique"),

        // Parts of the body.
        (.region(.body), "body|scale|bodied|all over|all over it|flank|torso|skin|over it|overall"),
        (.region(.head), "head|headed"), (.region(.face), "face|faced|mask|masked"), (.region(.eye), "eye|eyed"), (.region(.mouth), "mouth|mouthed|lip|lipped|jaw"),
        (.region(.snout), "snout|nose|nosed|muzzle|bill"), (.region(.forehead), "forehead|crown|top of its head|top of the head"),
        (.region(.chin), "chin|throat"), (.region(.cheek), "cheek"), (.region(.gill), "gill|gill cover|shoulder|behind the head|behind its head"),
        (.region(.back), "back|scute|upper body|upper half|top half|along the top|dorsal side"), (.region(.belly), "belly|bellied|stomach|tummy|underside|underneath|lower body|lower half|bottom half|undersides"),
        (.region(.side), "side|sided"), (.region(.front), "front half|front part|front end|fore half|front of its body"), (.region(.rear), "back half|rear half|rear|hind half|back end|rear end|back part|rear part"),
        (.region(.dorsalFin), "dorsal|dorsal fin|back fin|top fin|fin on top|fin on its back|fin along its back|fin on the back|fin along the back|fin off its back|front fin|front dorsal fin|first dorsal fin|front dorsal|soft dorsal"),
        (.region(.pectoralFin), "pectoral|pectoral fin|side fin"), (.region(.pelvicFin), "pelvic|pelvic fin|ventral fin|belly fin"), (.region(.analFin), "anal|anal fin"),
        (.region(.fins), "fin|finned|fin base"), (.region(.tail), "tail|tailed|tail fin|caudal fin|caudal"), (.region(.tailBase), "tail base|base of the tail|base of its tail|tail root|peduncle|caudal peduncle"),
        (.scenery, "scale edge|sea bed|seabed"),

        // Shapes.
        (.shape(.serpentine), "snake|snakey|snaky|serpent|serpentine|snakelike|snake like|snake thing|eel like|eellike|eel shaped|wormlike|worm like|ribbon|ribbonlike"),
        (.shape(.elongated), "elongated|elongate|slender|skinny|slim|streamlined|stick like|sticklike|pencil|pencil like|needle like|stick|cylindrical|tubular"),
        (.shape(.torpedo), "torpedo|torpedo shaped|cigar shaped|bullet shaped|missile shaped|fusiform|football shaped"),
        (.shape(.compressed), "compressed|deep bodied|deep body|disc|disk|disc shaped|disk shaped|disc like|plate like|thin like a plate|like a plate|oval|oval bodied|flat sided|tall and thin|tall thin|thin from the front|flattened sideway|dinner plate"),
        (.shape(.round), "round|rounded|spherical|ball|ball shaped|globe|circular|chubby|plump|fat|tubby"),
        (.shape(.flat), "flat|flattened|flat looking|pancake|pancake like|pancake shaped|diamond|diamond shaped|kite shaped|kite|like a carpet"),
        (.shape(.boxy), "boxy|box|box shaped|boxlike|box like|square|squarish|cube|cube shaped|triangular|angular"),
        (.shape(.leaflike), "leaflike|leaf like|leaf shaped|leaf|seaweed like|floating weed|bit of seaweed|piece of seaweed|bit of floating seaweed|piece of weed|floating seaweed"),
        (.shape(.lumpy), "lumpy|bumpy|warty|knobbly|rock like|rocklike|shapeless|sponge like|spongelike|sausage|sausage shaped"),
        (.adjective(.long), "long|longer|lengthy|elongated tail|trailing"), (.adjective(.short), "short|stubby|stumpy"),
        (.adjective(.big), "big|large|huge|enormous|massive|giant|oversized|wide open|bulging|prominent|great|googly|shovel"), (.adjective(.small), "small|little|tiny|mini"),
        (.adjective(.thin), "thin|narrow|fine"), (.adjective(.wide), "wide|broad"), (.adjective(.tall), "tall|high|raised|elevated|sail like|sail shaped|sail|saillike|flag like"),
        (.adjective(.pointed), "pointed|pointy|tapered"), (.adjective(.blunt), "blunt|bluntly rounded|steep|squared|square shaped|squared looking|sloping|bluntly"),
        (.adjective(.forked), "forked|v shaped|swallow|lyre|lyre shaped"), (.adjective(.curved), "crescent|crescent shaped|lunate|moon shaped|curved"),
        (.adjective(.thick), "thick|fat lipped|puckered|puffy|fleshy|rubbery|full"), (.adjective(.sharp), "sharp|nasty|scary|visible|obvious"),

        // Anatomy.
        (.feature(.beak), "beak|beaked|beaklike|beak like|fused teeth|parrot beak|dental plate|pointed beak"),
        (.feature(.longSnout), "longnose|longnosed|long nosed|longsnout|long snouted|longsnouted|long beak like nose|duckbill|duck bill|duckbill snout|duck like snout|birdlike snout|bird like snout|nose like a bird|beak like a duck|snout like a duck|elephant nose|long pointy snout|long pointed snout|trunk like"),
        (.feature(.tubeMouth), "tube mouth|tube like mouth|tubular mouth|tube snout|trumpet mouth|tube for a mouth|trumpet|flute mouth|tubelike mouth|straw like mouth|seahorse face"),
        (.feature(.barbels), "whisker|barbel|barbell|moustache|mustache|feelers under its chin|goatee"),
        (.feature(.longSpines), "spine|spike|spiky|spikey|spiny|long spine|prickle|prickly|quill|needle|dorsal needle|porcupine like|venomous looking|mane"),
        (.feature(.tallDorsal), "sailfin|sail fin|sail on its back|sail on the back|sail like fin|tall dorsal|high dorsal|spike on its back|sail like fins|highfin"),
        (.feature(.streamer), "streamer|trailing fin|long trailing fin|filament|white thread|long thread|threadfin|pennant|long banner|banner"),
        (.feature(.forkedTail), "forktail|forked tail|swallowtail|lyretail|v shaped tail|scissor tail|scissortail"),
        (.feature(.crescentTail), "crescent tail|lunate tail|moon tail"),
        (.feature(.roundedTail), "round tail|rounded tail|fan tail|fan for a tail|fantail|fan shaped tail|roundtail"),
        (.feature(.squareTail), "square tail|truncate|straight tail"),
        (.feature(.pointedTail), "pointed tail|pointy tail"),
        (.feature(.whipTail), "whip|whip tail|whiptail|whip like tail|tail like a whip|whiplike tail"),
        (.feature(.longTail), "long tail|longtail"),
        (.feature(.tailSpine), "blade|scalpel|tail spine|spine beside its tail|spine by its tail|spine at the tail|spine near the tail|blade near the tail|knife|peduncle spine|spine on each side of the tail base|spine beside the tail|thorn by the tail"),
        (.feature(.cheekSpine), "cheek spine|spinecheek|spine on its cheek|spine on the cheek"),
        (.feature(.upturnedMouth), "upturned mouth|superior mouth|grumpy mouth|underbite mouth"),
        (.feature(.projectingJaw), "projecting jaw|projecting lower jaw|underbite|jutting jaw|jutting lower jaw|protruding jaw|lower jaw|large jaw"),
        (.feature(.bigTeeth), "teeth|tooth|toothy|fang|canine"),
        (.feature(.shell), "shell|carapace|hard shelled|hard shell|shelled|hard back"),
        (.feature(.flippers), "flipper|paddle flipper|paddle like flipper"),
        (.feature(.humpHead), "hump|humphead|humpheaded|bumphead|bump on its head|bump on the head|hump on its head|hump on the head|lump on its head|humped"),
        (.feature(.horns), "horn|antler|horned|longhorn"),
        (.feature(.headTufts), "tuft|eyelash|eyelashe|eyebrow|tentacle above its eye|tentacle over its eye|tentacles above its eyes|head tentacle|cirri|headdress"),
        (.feature(.wings), "wing|winged|wing tip"),
        (.feature(.claws), "claw|pincer|nipper"),
        (.feature(.antennae), "antenna|antennae|feeler|long whisker|long white whisker"),
        (.feature(.arms), "arm|tentacle|sucker arm"),
        (.feature(.bigEyes), "bigeye|bug eyed|google eyed|googly eye"),
        (.feature(.thickLips), "thicklip|sweet lip|fat lipped|pouty|rubber lip"),
        (.feature(.inflates), "puffed up|blew itself up|blew up|inflated|inflating|like a balloon|balloon|puffed itself up|blown up|puffing up"),
        (.feature(.ridges), "ridge|keel"),
        (.feature(.hammerHead), "hammer|head like a hammer|hammer shaped|t shaped head"),
        (.feature(.saw), "saw for a nose|saw like|chainsaw"),
        (.feature(.eyesOneSide), "both eyes on one side|eyes on one side|both eyes on top|two eyes on one side|both its eyes on top|both eyes facing up|both its eyes facing up"),
        (.feature(.fanFins), "fan fin|big fan fin|fanlike spine|fan like fin|feather shaped fin|feathery fin|fins like feathers|spreading pectoral fin|huge pectoral fin|mane of fins|feathery|broad pectoral fin"),
        (.feature(.sucker), "stuck to|attached to|clinging to|hitching a ride|holding on to a"),
        (.feature(.legs), "leg|little leg|little feet|feet|foot like fin|walking on its fins|sitting on its fins"),
        (.feature(.stinger), "stinging|sting|stinging tentacle"),
        (.feature(.frill), "frilly|skirt|frill"),
        (.feature(.shortTail), "short tail|stubby tail|stumpy tail|tiny tail|hardly any tail|barely any tail|almost no tail"),
        (.feature(.wideDisc), "wider than it was long|wider than it is long|much wider than long|wider than long|twice as wide as long|butterfly shaped"),
        (.feature(.tailFlap), "flap on its tail|flap of skin on its tail|flap under its tail|flap of skin under its tail|fold of skin on its tail|fold under its tail|skin flap on its tail|tail like a flag|tail like a feather|flag on its tail"),
        (.feature(.projectingHead), "head sticking out in front|head stuck out in front|head stuck out|head that stuck out|head sticks out|head that sticks out"),
        (.feature(.thorny), "thorn|thorny|row of thorns"),
        (.feature(.equalDorsals), "two back fins the same size|two dorsal fins the same size|two fins on its back the same size|two equal back fins|two equal dorsal fins|back fins the same size|dorsal fins the same size|two big back fins|two big dorsal fins|two large dorsal fins"),
        (.feature(.smallSecondDorsal), "tiny second dorsal fin|small second dorsal fin|smaller second dorsal fin|tiny second back fin|small second back fin|smaller second back fin"),
        (.feature(.transparent), "see through|see through body|transparent|translucent|glass like|glasslike|made of glass|could see through it|clear body|colorless"),
        (.feature(.decorated), "decorated|covered in seaweed|covered with seaweed|covered in bits of seaweed|covered with bits of seaweed|covered in weed|covered in algae|covered with algae|covered in sponge|covered with sponge|bits of seaweed on it|seaweed on its back|seaweed stuck to it|wearing seaweed|wearing a sponge|carrying a sponge|covered in bits of shell|covered in shell"),
        (.feature(.paddleLegs), "paddle leg|paddle like leg|paddle like back leg|paddle shaped leg|paddle shaped back leg|back legs like paddles|swimming leg|flat back leg|flattened back leg|paddles for back legs"),
        (.feature(.longLegs), "long leg|really long leg|very long leg|long thin leg|long skinny leg|long spindly leg|spindly leg|spidery leg|leggy"),
        (.feature(.longClaws), "long claw|really long claw|very long claw|long thin claw|long skinny claw|long slender claw"),
        (.feature(.stalkedEyes), "eyes on stalks|eyes on long stalks|stalked eye|stalk eye|eyes on sticks|eyes on top of stalks|eyes moving independently|eyes moved independently|eyes that moved independently|eyes that move independently|eyes moving separately|eyes moved separately|swiveling eye|swivelling eye|periscope eye|eyes like periscopes"),
        (.feature(.spiralShell), "spiral shell|coiled shell|curly shell|twisted shell|twirly shell|spiraling shell|cone shaped shell|snail shell"),
        (.feature(.hingedShell), "two shells|shell in two halves|two part shell|two halves|hinged shell|two half shell|clam shell|shell opened and closed|shell opening and closing"),
        (.feature(.earShell), "ear shaped shell|ear shaped|shell like an ear|row of holes in its shell|row of holes along its shell|row of holes along the shell|holes in a row on its shell"),
        (.feature(.bigMouth), "big mouth|wide mouth|huge mouth|largemouth|gaping mouth"),

        // Sea stars, sea anemones and hermit crabs. What needs the animal to be known first ("five
        // arms", "smooth", "long feelers") is read in `MarineObservationParser.adapt`.
        (.feature(.bubbleTips), "bubble tip|bubble tipped|bubble tentacle|bulb tip|swollen tip|balloon tip|bulbous tip|bulbous tentacle|bubbles on the ends|bulbs on the ends|bubble like tip|rounded swollen tip"),
        (.feature(.carpet), "carpet|carpet looking|carpet like|carpetlike|like a shag carpet|like a rug|rug"),
        (.feature(.feathery), "feathery top|fluffy top|fluffy|plumose|feathery fluffy top|frilly top|cauliflower top"),
        (.feature(.borrowedShell), "borrowed shell|carrying a shell|carrying a borrowed shell|living in a shell|living inside a shell|lives in a shell|inside a shell|moving in a shell|walking in a shell|wearing a shell|crawling in a shell|hiding in a shell|in a snail shell|in a cone shell|in an old shell|in someone else's shell|shell on legs"),
        (.feature(.oneBigClaw), "one big claw|one large claw|one massive claw|one huge claw|one giant claw|one enormous claw|one really big claw|one bigger claw|one big white claw|one claw bigger|one claw much bigger|one claw larger|one claw much larger|one claw bigger than the other|one claw larger than the other|one oversized claw|one big pincer|one huge pincer|one massive pincer"),
        (.feature(.hairy), "hairy|hairy leg|hairy claw|hairy arm|furry|furry leg|fuzzy|fuzzy leg|bristly leg|covered in hair|covered in hairs|hair on its legs|hairs on its legs"),
        (.feature(.carriesAnemone), "anemone on its shell|anemone on the shell|anemone stuck to its shell|anemone on its back|carrying an anemone|carrying anemone|anemone wrapped around its shell|wrapped in an anemone|wrapped in a cloak anemone|cloak anemone"),

        // Sea slugs and mantis shrimps. Words that need the animal to be known first ("horns", "fingers", "clubs")
        // are read in `MarineObservationParser.adapt`.
        (.region(.rhinophores), "rhinophore|rhinopore"),
        (.feature(.gillPlume), "gill plume|gill tuft|gill flower|feathery gill|feather like gill|flower like gill|fluffy gill|gills on its back|tuft on its back|feathery tuft on its back|tuft of feathers on its back|feathers on its back|feather on its back|plume on its back|feathery plume|feathery plume on its back|flower on its back|naked gill"),
        (.feature(.cerata), "cerata|cera|finger like projection|finger like growth|finger like appendage|fingers on its back|fingers all over its back|fingers along its back|tentacles on its back|tentacles all over its back|tentacles along its back"),
        (.feature(.clubs), "boxing glove|club like arm|club like claw|club like front arm|club like appendage|clubs for arms|clubs for claws|clubs for hands|club arm|smashing claw|punching claw|hammer like claw|hammer claw"),
        (.feature(.spears), "spear like arm|spear like claw|spear like front arm|spear like appendage|spears for arms|spears for claws|spearing claw|spearing arm|arms like a praying mantis|claws like a praying mantis|praying mantis arm|praying mantis claw|spiny front arm|spiny front claw"),

        // Places.
        (.habitat("anemone"), "in an anemone|in anemone|in the anemone|in its anemone|living in an anemone|anemone|bubble tip anemone|sea anemone"),
        (.habitat("reef"), "reef|coral reef|coral|coral head|bommie|staghorn coral|branching coral|table coral|soft coral|coral bommie|sea fan|staghorn"),
        (.habitat("sand"), "sand|sandy|sandy bottom|sandy channel|on the sand"), (.habitat("rubble"), "rubble|broken coral"),
        (.habitat("seagrass"), "seagrass|sea grass|grass bed|grass flat|eelgrass|turtle grass|in the grass|weed bed"),
        (.habitat("mangrove"), "mangrove"), (.habitat("wreck"), "wreck|shipwreck|sunken ship"), (.habitat("wall"), "wall|drop off|dropoff|wall dive"),
        (.habitat("open water"), "open water|open ocean|open sea|blue water|midwater|mid water|out in the blue|in the blue|pelagic|deep blue"),
        (.habitat("surface"), "surface|near the surface|at the surface"), (.habitat("lagoon"), "lagoon"), (.habitat("deep"), "deep water|very deep"),
        (.habitat("shallow"), "shallow|shallow water|shallows|near shore|nearshore"), (.habitat("mud"), "mud|muddy|muck|silt"),
        (.habitat("rock"), "rocky|rocky reef|boulder"),

        // Behaviour.
        (.behavior("schooling"), "school|schooling|shoal|shoaling|swarm|big group|in a group|in group|cloud|cloud of|loads of them|lots of them|hundreds of them|packed|tornado|group of|big cloud"),
        (.behavior("solitary"), "alone|solitary|on its own|by itself|single one"),
        (.behavior("pairs"), "pair|in pair|partner|with a partner|two of them|swimming together|with its mate|always in pair"),
        (.behavior("hovering"), "hovering|hover|hanging|hanging still|hanging there|suspended|holding still|hung|hanging motionless|just hanging|hanging in the water|floating"),
        (.behavior("resting"), "resting|lying|laying|sitting|sat|sleeping|asleep|motionless|not moving|without moving|didn't move|did not move|didnt move|still|lying still|lying on|perfectly still"),
        (.behavior("hiding"), "hiding|hid|tucked|tucked into|under a ledge|under the ledge|beneath a ledge|under an overhang|under the overhang|crevice|crack|hole|in a hole|cave|overhang|sticking out|poking out|looking out|peeking|peeking out|peering out|ledge|sticking out of|in the rock|under a rock|under the rock|under rock|beneath a rocky ledge|dark hole|in a crack|squeezing into|out of the rock"),
        (.behavior("burrowing"), "buried|burrow|burrowing|burying|dug itself|in its burrow|half buried|dived into the sand|dive into the sand|disappeared into the sand|out of the sand|out of a hole in the sand|sticking up out of the sand"),
        (.behavior("grazing"), "grazing|grazer|graze|nibbling|scraping|munching|crunching|crunching the coral|browsing|biting chunk|taking bite|biting the coral|eating coral|eating the coral|pecking|picking at"),
        (.behavior("feeding"), "feeding|chewing"), (.behavior("cleaning"), "cleaning|cleaner|cleaning station|cleaning a|cleaning another|picking parasites off"),
        (.behavior("crawling"), "crawling|walking|creeping|crawl|walked|walk"), (.behavior("swimming"), "cruising"),
        (.behavior("perching"), "perched|perching|sitting on top|perche|propped"), (.behavior("digging"), "digging|rooting|rummaging|sifting|digging about"),
        (.behavior("swaying"), "swaying|rocking|rocking side to side|sways|sway|rocking back and forth"),
        (.behavior("vertical"), "head down|upright|swimming vertically|floating vertically|hovering vertically|hanging vertically|upside down"),
        (.behavior("attacking"), "chased us|attacking|attacked|charged|chased me|aggressive|bit me|territorial"),
        (.behavior("flying"), "flying|flapping|gliding|flapping its wing|soaring"), (.behavior("hunting"), "hunting|hunter|predator|chasing prey"),
        (.behavior("camouflage"), "camouflaged|camouflage|well hidden|blended in|looked like a rock|looked like a stone|until it moved"),
        (.behavior("mouthbrooding"), "eggs in its mouth|egg in its mouth|mouthful of eggs"), (.behavior("mound"), "pile of rubble|mound of rubble|over its mound"),
        (.behavior("clinging"), "holding on to the seagrass|holding on with its tail|holding on to|curled tail"),

        // The scene, not the animal.
        (.scenery, "rock|stone|water|sea|ocean|boat|dive boat|pier|jetty|hull|buoy|line of|bottom|weed|kelp|algae|plant|beach|lily pad|cliff|light|torch|tube|barrel|safety stop|dive|buddy|instructor|hand|bay|nest|current|surge|dusk|night|day|channel|visibility|painting|picasso|painter|palette|prey|food|shadow|shade|shape|object|chance"),
        (.animalNoun, "thing|swimmer|animal|creature|critter|one|guy|beast|swimmer|species|something|individual|adult one|life"),

        // Sizes given as words, in centimetres.
        (.size(1, 7), "tiny|teeny|minute|miniature|itty bitty"), (.size(3, 16), "small|little|smallish"), (.size(20, 55), "medium|medium sized|mid sized"),
        (.size(40, 600), "big|large|biggish|good sized"), (.size(70, 800), "huge|enormous|massive|giant|gigantic|colossal|absolutely enormous"),

        (.lifeStage(.juvenile), "juvenile|baby|young|youngster|immature|juvie|juv"), (.lifeStage(.adult), "adult|fully grown|mature"),
        (.lifeStage(.male), "male"), (.lifeStage(.female), "female"), (.lifeStage(.terminalPhase), "terminal phase|terminal male|supermale"), (.lifeStage(.initialPhase), "initial phase"),

        // Grammar.
        (.negator, "no|not|without|never|wasn't|isn't|wasnt|isnt|didn't|didnt|don't have|doesn't have|doesnt|didn't have|lacked|lacking|lack|neither|nor|minus|except for its missing|aren't|weren't|did not have|didn't see any|didn't notice any|did not see any"),
        (.rather, "rather than|instead of|as opposed to"),
        (.uncertain, "maybe|perhaps|possibly|probably|might|could be|could have been|i think|i thought|i guess|sort of|kind of|kinda|sorta|some kind of|some sort of|not sure if|not sure whether|not certain|i believe|seemed|appeared|almost|slightly|a bit|roughly|might have been|may have been|may|unsure|i'm not sure|a little bit|quite"),
        (.unobserved, "couldn't see|could not see|couldnt see|can't remember|cant remember|don't remember|dont remember|do not remember|didn't see|did not see|didnt see|didn't notice|did not notice|forgot|didn't get a look at|unable to see|couldn't make out|no idea|not sure about|couldn't tell|don't know|dont know"),
        (.and, "and|plus|&"), (.or, "or"), (.stop, "but|though|although|however|while|whereas|yet|then|except|except for|apart from|aside from|other than|with the exception of"),
        (.place, "on|at|near|around|hanging around|going round|by|beside|behind|through|across|along|over|above|below|under|beneath|next to|between|towards|toward|down|against|close to|inside|into|onto|off|up|before|from|out of|in|base"),
        (.other, "following|followed|eating|chasing|cleaning a|cleaning another|with a|mouth of a|mouth of|riding|riding on|sharing|picking parasites off|alongside a|bigger than a|smaller than a|attached to a|stuck to a|on a|off a|clinging to a"),
        (.copula, "is|was|were|are|looked|look|be|being|been|turned|only|just|mostly|mainly|bright|vivid|really|very|totally|completely|all|predominantly|primarily|largely|almost entirely|almost completely|almost totally|almost all|nearly all|nearly entirely|mostly all"),
        (.like, "like|looked like|looks like|resembling|resembled|similar to|reminded me of|as if"), (.shaped, "shaped|looking|ish|style|type"),
        (.many, "many|lots of|loads of|lot of|load of|covered in|covered with|covered|several|numerous|hundreds of|full of|scattered|plenty of|dozens of|all over with|row of|rows of"),
        (.half, "half|halves"),
        (.extent(.whole), "completely|totally|entirely|wholly|uniformly|uniform|fully|all|entire|whole|all over|overall|throughout|everywhere|all over with"),
        (.extent(.most), "mostly|mainly|predominantly|primarily|largely|for the most part|almost entirely|almost completely|almost totally|almost all|nearly all|nearly entirely|mostly all|plain|solid"),
        (.including, "including|includes|even|right down to"),
        (.skip, "no wait|not only|a|an|the|its|it|it's|his|her|their|i|we|you|they|them|he|she|there|that|this|these|those|which|who|whose|with|had|has|have|having|of|to|some|any|as|so|too|also|when|where|what|saw|seen|see|spotted one|me|my|our|us|for|did|do|does|got|went|came|going|swimming|swim|swam|moving|more|than|each|every|other|another|nice|cool|beautiful|gorgeous|lovely|pretty|amazing|funny|weird|strange|colourful|colorful|multicoloured|thick bodied|heavy|plain|entirely|wholly|uniformly|uniform|fully|entire|whole|solid|all over|overall|throughout|everywhere|including|patterned|pattern|colour|color|coloured|colored|look|kind|sort|pretty|super|extra|ridiculously|about|approximately|top|end|part|way|time|really"),
    ]

    /// Longest phrase, in words.
    static let longestPhrase = 6
    /// The most words of any phrase that starts with a word; none does for a word not here.
    static let longestPhraseStarting: [String: Int] = lexicon.keys.reduce(into: [:]) { longest, key in
        let words = key.split(separator: " ")
        longest[String(words[0]), default: 0] = max(longest[String(words[0])] ?? 0, min(words.count, longestPhrase))
    }

    /// Every phrase, keyed by its normalized, singular words. A phrase can carry two readings
    /// ("small" is a size and describes a mouth), so each key holds a list.
    static let lexicon: [String: [Concept]] = {
        var table: [String: [Concept]] = [:]
        func add(_ phrase: String, _ concept: Concept) {
            let key = DescriptionNormalizer.key(phrase)
            if !(table[key] ?? []).contains(concept) { table[key, default: []].append(concept) }
        }
        for (words, concept) in colors { add(words, concept) }
        for (concept, words) in lists { for phrase in words.split(separator: "|") { add(String(phrase), concept) } }
        for group in MarineGroups.all { for word in group.words { add(word, .group(group.id)) } }
        for (index, word) in ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"].enumerated() where index > 0 { add(word, .number(index)) }
        add("single", .number(1)); add("couple of", .number(2)); add("a couple of", .number(2)); add("a few", .number(3)); add("double", .number(2)); add("triple", .number(3))
        return table
    }()

    // MARK: Spelling

    /// Common misspellings too short or too far off for the general correction.
    static let misspellings: [String: String] = [
        "blak": "black", "bleu": "blue", "bule": "blue", "wite": "white", "whte": "white", "yelow": "yellow", "yello": "yellow", "grene": "green", "orang": "orange", "ornage": "orange",
        "gery": "gray", "siver": "silver", "stipes": "stripe", "stips": "stripe", "finns": "fin", "tale": "tail", "tial": "tail", "coulour": "color", "culoured": "colored",
        "lookd": "looked", "snek": "snake", "anenome": "anemone", "anenomie": "anemone", "anemonie": "anemone", "wrase": "wrasse", "wrass": "wrasse", "eagel": "eagle", "octapus": "octopus", "octupus": "octopus", "stong": "strong",
        "manter": "manta", "sting": "sting", "tounge": "tongue", "porcupin": "porcupine", "sandd": "sand", "bottem": "bottom", "spoted": "spotted", "spotte": "spotted", "stripped": "striped", "dimond": "diamond",
    ]
    /// Everyday words that are one letter from a term here and must never be "corrected".
    static let everydayWords: Set<String> = Set("""
    making about above after again almost along already always around asked away beach because before being below better between bigger bought bright brought called came caught chance changed changing chase close clear closer could cover crossed dance deeper dived divers diving doing doubt dream drift drink during earlier early eight either ended enough even every facing falling feeling few finally find first floor follow found friend front gave getting given going gone great ground guess guide happened hard have having heard held here hours idea inside instead into itself jumped just kept knew know large last later least left less let liked lived living local looked looking lots love lucky made make maybe mean might minute missed moment more morning most moved moving much never next nice night nothing noticed number often once only opened other outside over past place planet please point popped pretty probably quick quickly quiet quite rather reached reading real really remember right said same scared seemed several shape sharing shore short should show shown side sight since slow slowly small some someone something soon sound space spent spot stared start started stay stayed still stopped strange strong stuck such sure swam take taken taking team than thanks that their them then there these they thing think this those thought three through time today together told took toward trip tried trying turn turned twice under underwater until upon using usual visit waited walk wanted warm watch watched watching water weird went were what when where which while whole wide will wish with within without wonder world would wrong year years young your minutes metres meters smooth relatively chunk chunks radiating depth ocean island islands photo camera buddy group sitting swimming outer inner black-and-white marine hidden obvious actually apparently wearing wave waves shine shining string spend sport space share spare stand stone store story strip study stuff style sweet swept taste teach tease terms thank thick thin tired title total touch trace track trade train treat trick truck trust truth twist houndshark houndsharks
    """.split { $0 == " " || $0 == "\n" }.map(String.init))

    /// Every word of every phrase: known, so never corrected.
    static let phraseWords: Set<String> = Set(lexicon.keys.flatMap { $0.split(separator: " ").map(String.init) })

    /// Single words the general correction may correct to: five letters or more.
    static let correctable: [String] = Array(Set(lexicon.keys.filter { !$0.contains(" ") && $0.count >= 5 && !everydayWords.contains($0) })).sorted()
}

/// Turns free text into comparable words, and nothing more: no meaning is decided here.
enum DescriptionNormalizer {
    struct Token: Equatable, Sendable {
        var word: String
        /// True for `,`: colours can be listed across it, other phrases can't.
        var isComma = false
        /// True for `. ; ! ?`, brackets and new lines.
        var isBreak = false
        var isWord: Bool { !isComma && !isBreak }
    }

    private static let british: [String: String] = ["grey": "gray", "colour": "color", "coloured": "colored", "colourful": "colorful", "metre": "meter", "centimetre": "centimeter", "millimetre": "millimeter", "mollusc": "mollusk"]
    /// Words that end in "s" without being plural.
    private static let singularKeep: Set<String> = ["grass", "wrasse", "is", "was", "its", "this", "has", "us", "as", "less", "across", "anthias", "sweetlips", "always", "plus", "minus", "octopus", "yes", "various", "mass", "glass", "class", "pass", "gas", "bus", "sometimes", "does", "lens", "shallows", "seagrass", "eelgrass", "ocellus", "coris", "nautilus", "chromis"]

    static func singular(_ word: String) -> String {
        guard word.count > 3, word.hasSuffix("s"), !word.hasSuffix("ss"), !singularKeep.contains(word) else { return word }
        if word.hasSuffix("ies"), word.count > 4 { return String(word.dropLast(3)) + "y" }
        for ending in ["ches", "shes", "xes"] where word.hasSuffix(ending) { return String(word.dropLast(2)) }
        return String(word.dropLast())
    }

    static func canonical(_ word: String) -> String {
        let base = singular(word)
        return british[base] ?? base
    }

    static func key(_ phrase: String) -> String {
        tokens(phrase).filter(\.isWord).map(\.word).joined(separator: " ")
    }

    /// Lowercase words and separators. Accents are folded, hyphens and slashes become spaces,
    /// apostrophes are dropped from possessives and kept in contractions.
    static func tokens(_ text: String) -> [Token] {
        // Plain letters need no folding, and most text is plain.
        let folded = text.utf8.allSatisfy { $0 < 0x80 } ? text.lowercased() : text.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX")).lowercased()
        var result: [Token] = [], current = ""
        let characters = Array(folded.unicodeScalars)
        func flush() {
            guard !current.isEmpty else { return }
            var word = current
            current = ""
            if word.hasSuffix("'s"), word != "it's", word != "that's" { word = String(word.dropLast(2)) }
            while word.hasSuffix("'") || word.hasSuffix(".") { word.removeLast() }
            while word.hasPrefix("'") || word.hasPrefix(".") { word.removeFirst() }
            if !word.isEmpty { result.append(Token(word: canonical(word))) }
        }
        for (index, scalar) in characters.enumerated() {
            switch scalar {
            case "a"..."z", "0"..."9":
                // "30cm" is two words; "1.5m" too.
                if let last = current.unicodeScalars.last, ("0"..."9").contains(last), ("a"..."z").contains(scalar) { flush() }
                current.unicodeScalars.append(scalar)
            case "'", "\u{2019}", "\u{2018}": current.append("'")
            case ".":
                let next = index + 1 < characters.count ? characters[index + 1] : " "
                if let last = current.unicodeScalars.last, ("0"..."9").contains(last), ("0"..."9").contains(next) { current.append(".") } else { flush(); result.append(Token(word: ".", isBreak: true)) }
            case ",": flush(); result.append(Token(word: ",", isComma: true))
            case ";", "!", "?", "(", ")", "\n", ":", "|", "\u{2014}": flush(); result.append(Token(word: ".", isBreak: true))
            case "\"" where current.unicodeScalars.last.map({ ("0"..."9").contains($0) }) == true: flush(); result.append(Token(word: "inch"))
            case "&": flush(); result.append(Token(word: "and"))
            case "-", "\u{2013}":
                // A range of numbers: "10-20 cm".
                let next = index + 1 < characters.count ? characters[index + 1] : " "
                if let last = current.unicodeScalars.last, ("0"..."9").contains(last), ("0"..."9").contains(next) { flush(); result.append(Token(word: "to")) } else { flush() }
            default: flush()
            }
        }
        flush()
        return result
    }

    /// Bounded, vocabulary-aware correction: one edit for words of five or more letters, two
    /// for nine or more, same first letter, never an everyday word or a word in a species name,
    /// and never when two terms are equally close.
    static func corrected(_ word: String, isKnown: (String) -> Bool) -> String? {
        if let fixed = MarineVocabulary.misspellings[word] { return fixed == word ? nil : fixed }
        guard word.count >= 5, !MarineVocabulary.everydayWords.contains(word), !isKnown(word), word.allSatisfy({ $0.isLetter }) else { return nil }
        let limit = word.count >= 9 ? 2 : 1
        var best: (String, Int)? = nil, tied = false
        for term in MarineVocabulary.correctable where term.first == word.first && abs(term.count - word.count) <= limit {
            let distance = editDistance(word, term, limit: limit)
            guard distance <= limit else { continue }
            if let known = best {
                if distance < known.1 { best = (term, distance); tied = false } else if distance == known.1 { tied = true }
            } else { best = (term, distance) }
        }
        return tied ? nil : best?.0
    }

    /// At most one insertion, deletion, change or swap of neighbours apart.
    static func isOneEdit(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        var start = 0
        while start < a.count, start < b.count, a[start] == b[start] { start += 1 }
        var endA = a.count, endB = b.count
        while endA > start, endB > start, a[endA - 1] == b[endB - 1] { endA -= 1; endB -= 1 }
        let left = endA - start, right = endB - start
        return left <= 1 && right <= 1 || left == 2 && right == 2 && a[start] == b[start + 1] && a[start + 1] == b[start]
    }

    /// Edits (insert, delete, change, or swap two neighbours) between two words, or more than `limit`.
    static func editDistance(_ a: String, _ b: String, limit: Int) -> Int {
        let a = Array(a.utf8), b = Array(b.utf8)
        var before = [Int](repeating: 0, count: b.count + 1), previous = Array(0...b.count), current = previous
        for i in 1...max(1, a.count) where i <= a.count {
            current[0] = i
            var lowest = i
            for j in 1...max(1, b.count) where j <= b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] { current[j] = min(current[j], before[j - 2] + 1) }
                lowest = min(lowest, current[j])
            }
            if lowest > limit { return limit + 1 }
            (before, previous, current) = (previous, current, before)
        }
        return previous[b.count]
    }
}
