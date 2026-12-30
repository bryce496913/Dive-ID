import Foundation

/// A kind of animal a diver can name or recognise ("butterflyfish", "a ray").
///
/// `shapes`, `features`, `habitats` and `behaviors` are what the group as a whole looks like
/// or does. They come from general field-guide knowledge of the families, not from species
/// records: they are weaker than a record's own trait, only ever support a species, never
/// contradict one, and are reported as group knowledge (Docs/IDENTIFICATION_ENGINE.md).
struct MarineGroup: Sendable {
    let id: String
    /// For sentences: "Other butterflyfishes look similar."
    let plural: String
    let words: [String]
    var families: Set<String> = []
    var genera: Set<String> = []
    var excludedGenera: Set<String> = []
    var categories: Set<String> = []
    /// Orders, where a group is one: every family of it belongs, also those a later record brings.
    var orders: Set<String> = []
    var shapes: [ShapeClass] = []
    var features: [AnatomyFeature] = []
    /// Features every member has, by definition of the group.
    var defining: [AnatomyFeature] = []
    var habitats: Set<String> = []
    var behaviors: Set<String> = []
    /// How many species there are, where a catalogue can hold only a few of them: most animals of the group a
    /// diver meets are then missing from it. Counted in the OBIS and GBIF grids of 2026-10-14, by order.
    var knownSpecies: Int? = nil
    /// Too broad to identify anything on its own.
    var isBroad = false

    func contains(genus: String, family: String?, order: String? = nil, categories own: Set<String>) -> Bool {
        if excludedGenera.contains(genus) { return false }
        if genera.contains(genus) { return true }
        if let family, families.contains(family) { return true }
        if let order, orders.contains(order) { return true }
        return !categories.isDisjoint(with: own)
    }
}

enum MarineGroups {
    static let parrotfishGenera: Set<String> = ["Scarus", "Sparisoma", "Chlorurus", "Cetoscarus", "Bolbometopon", "Hipposcarus", "Calotomus", "Cryptotomus", "Leptoscarus", "Nicholsina"]
    static let lionfishGenera: Set<String> = ["Pterois", "Dendrochirus", "Parapterois", "Brachypterois", "Ebosia"]

    static let sharkOrRay = "shark or ray", notFish = "not a fish"
    private static let finlessCategories: Set<String> = ["turtle", "octopus", "squid", "crustacean", "mollusk", "sea cucumber", "sea urchin", "jellyfish", "worm", "sea squirt", "horseshoe crab", "sea star", "sea anemone"]

    /// The kinds of sea slug, by the orders of the world register.
    private static let slugOrders: [String: Set<String>] = ["nudibranch": ["Nudibranchia", "Doridida"], "sea hare": ["Aplysiida"], "leaf slug": ["Sacoglossa"], "headshield slug": ["Cephalaspidea"]]
    /// The register gives these no order, only families.
    private static let sapSuckers: Set<String> = ["Costasiellidae", "Plakobranchidae", "Caliphyllidae", "Limapontiidae", "Oxynoidae"]
    static let slugs: Set<String> = Set(slugOrders.keys).union(["sea slug"])

    static let all: [MarineGroup] = [
        // Whole categories.
        .init(id: "fish", plural: "fishes", words: ["fish"], categories: ["fish", "seahorse", "eel"], isBroad: true),
        // Answers to "Which was it most like?". No description is read as one of these.
        .init(id: sharkOrRay, plural: "sharks and rays", words: [], categories: ["shark", "ray"], isBroad: true),
        .init(id: notFish, plural: "animals that aren't fish", words: [], categories: finlessCategories, isBroad: true),
        .init(id: "shark", plural: "sharks", words: ["shark"], categories: ["shark"], features: [.bigTeeth]),
        .init(id: "ray", plural: "rays", words: ["ray", "stingray", "sting ray"], categories: ["ray"], shapes: [.flat], habitats: ["sand"], behaviors: ["burrowing", "resting"]),
        .init(id: "eel", plural: "eels", words: ["eel"], categories: ["eel"], shapes: [.serpentine]),
        .init(id: "turtle", plural: "turtles", words: ["turtle", "sea turtle", "tortoise", "reptile"], categories: ["turtle"], features: [.shell, .flippers, .beak], defining: [.shell, .flippers]),
        .init(id: "octopus", plural: "octopuses", words: ["octopus", "octopuse", "octopi", "octopu"], categories: ["octopus"], features: [.arms], defining: [.arms], habitats: ["reef"], behaviors: ["hiding"]),
        .init(id: "squid", plural: "squids", words: ["squid"], categories: ["squid"], features: [.arms, .bigEyes], defining: [.arms], behaviors: ["hovering", "schooling"]),
        .init(id: "crustacean", plural: "crustaceans", words: ["crustacean"], categories: ["crustacean"], features: [.legs, .antennae]),
        .init(id: "mollusk", plural: "shells and other molluscs", words: ["mollusk", "mollusc", "seashell", "sea shell", "sea snail", "snail"], categories: ["mollusk"]),
        .init(id: "seahorse", plural: "seahorses", words: ["seahorse", "sea horse", "horse shaped", "looked like a horse", "like a horse"], genera: ["Hippocampus"], features: [.tubeMouth], defining: [.tubeMouth], behaviors: ["clinging"]),
        .init(id: "sea cucumber", plural: "sea cucumbers", words: ["sea cucumber", "holothurian"], categories: ["sea cucumber"], shapes: [.lumpy], habitats: ["sand"], behaviors: ["resting"]),
        .init(id: "sea urchin", plural: "sea urchins", words: ["sea urchin", "urchin"], categories: ["sea urchin"], shapes: [.round], features: [.longSpines], defining: [.longSpines]),
        .init(id: "jellyfish", plural: "jellyfishes", words: ["jellyfish", "sea jelly", "jelly fish", "medusa", "jelly"], categories: ["jellyfish"], features: [.stinger, .arms], defining: [.stinger], habitats: ["open water", "surface"]),
        .init(id: "worm", plural: "worms", words: ["worm", "bristle worm", "bristleworm"], categories: ["worm"], shapes: [.serpentine]),
        .init(id: "sea squirt", plural: "sea squirts", words: ["sea squirt", "tunicate", "ascidian"], categories: ["sea squirt"]),
        .init(id: "horseshoe crab", plural: "horseshoe crabs", words: ["horseshoe crab"], categories: ["horseshoe crab"], features: [.shell]),

        // Sharks and rays.
        .init(id: "whale shark", plural: "whale sharks", words: ["whale shark", "whaleshark"], families: ["Rhincodontidae"], features: [.bigMouth, .ridges]),
        .init(id: "hammerhead", plural: "hammerheads", words: ["hammerhead", "hammerhead shark", "bonnethead"], families: ["Sphyrnidae"], features: [.hammerHead, .smallSecondDorsal, .tallDorsal], defining: [.hammerHead]),
        .init(id: "thresher", plural: "thresher sharks", words: ["thresher", "thresher shark"], families: ["Alopiidae"], features: [.longTail, .smallSecondDorsal]),
        .init(id: "nurse shark", plural: "nurse sharks", words: ["nurse shark"], families: ["Ginglymostomatidae"], features: [.barbels], behaviors: ["resting"]),
        .init(id: "zebra shark", plural: "zebra sharks", words: ["zebra shark", "leopard shark"], families: ["Stegostomatidae"], features: [.longTail, .barbels, .ridges], behaviors: ["resting"]),
        .init(id: "bamboo shark", plural: "bamboo sharks", words: ["bamboo shark", "epaulette shark", "carpet shark"], families: ["Hemiscylliidae"], features: [.barbels, .legs], behaviors: ["resting", "hiding"]),
        .init(id: "horn shark", plural: "horn sharks", words: ["horn shark", "bullhead shark", "hornshark"], families: ["Heterodontidae"], features: [.bluntHead, .ridges], defining: [.bluntHead], behaviors: ["resting", "hiding"]),
        .init(id: "wobbegong", plural: "wobbegongs", words: ["wobbegong"], families: ["Orectolobidae"], shapes: [.flat], features: [.barbels, .bigMouth], defining: [.barbels], behaviors: ["resting", "camouflage"]),
        .init(id: "sand tiger", plural: "sand tiger sharks", words: ["sand tiger", "sand tiger shark", "ragged tooth shark", "raggedtooth shark", "grey nurse shark", "gray nurse shark"], families: ["Carchariidae", "Odontaspididae"], features: [.bigTeeth], defining: [.bigTeeth]),
        .init(id: "angel shark", plural: "angel sharks", words: ["angel shark", "angelshark"], families: ["Squatinidae"], shapes: [.flat], habitats: ["sand"], behaviors: ["burrowing", "resting"]),
        .init(id: "sawfish", plural: "sawfishes", words: ["sawfish", "saw fish"], families: ["Pristidae"], features: [.saw], defining: [.saw]),
        .init(id: "guitarfish", plural: "guitarfishes and wedgefishes", words: ["guitarfish", "guitar fish", "wedgefish", "shovelnose ray", "shovelnose"], families: ["Rhinobatidae", "Rhinidae", "Glaucostegidae"], shapes: [.flat], features: [.pointedHead], habitats: ["sand"], behaviors: ["resting"]),
        .init(id: "manta", plural: "mantas and devil rays", words: ["manta", "manta ray", "devil ray", "devilray", "mobula"], families: ["Mobulidae"], shapes: [.flat], features: [.wings, .horns, .bigMouth, .wideDisc, .diamondDisc], defining: [.wings, .horns], habitats: ["open water"], behaviors: ["flying"]),
        .init(id: "eagle ray", plural: "eagle rays", words: ["eagle ray", "eagleray"], families: ["Aetobatidae", "Myliobatidae"], genera: ["Aetobatus"], shapes: [.flat], features: [.wings, .longTail, .whipTail, .beak, .longSnout, .projectingHead, .diamondDisc, .wideDisc], defining: [.wings, .longSnout, .whipTail], habitats: ["open water"], behaviors: ["flying", "schooling"]),
        .init(id: "electric ray", plural: "electric rays", words: ["electric ray", "torpedo ray"], families: ["Torpedinidae", "Narcinidae"], shapes: [.flat, .round], features: [.roundDisc, .shortTail]),
        .init(id: "skate", plural: "skates", words: ["skate"], families: ["Rajidae", "Arhynchobatidae"], shapes: [.flat], features: [.diamondDisc, .thorny, .shortTail], habitats: ["sand"], behaviors: ["burrowing", "resting"]),
        .init(id: "butterfly ray", plural: "butterfly rays", words: ["butterfly ray"], families: ["Gymnuridae"], shapes: [.flat], features: [.wings, .wideDisc, .shortTail], defining: [.wings, .wideDisc, .shortTail], habitats: ["sand"], behaviors: ["burrowing", "resting"]),
        .init(id: "cownose ray", plural: "cownose rays", words: ["cownose ray", "cow nose ray"], families: ["Rhinopteridae"], shapes: [.flat], features: [.wings, .longTail, .whipTail, .diamondDisc, .wideDisc], defining: [.wings], habitats: ["open water"], behaviors: ["schooling", "flying"]),
        // No words of their own: what families share, for the comparison and the sentences.
        .init(id: "whiptail stingray", plural: "stingrays", words: [], families: ["Dasyatidae"], shapes: [.flat], features: [.wings, .longTail, .whipTail], defining: [.wings], habitats: ["sand"], behaviors: ["burrowing", "resting"]),
        .init(id: "round stingray", plural: "round stingrays", words: [], families: ["Urotrygonidae"], shapes: [.flat], features: [.roundDisc, .shortTail], defining: [.roundDisc], habitats: ["sand"], behaviors: ["burrowing", "resting"]),
        .init(id: "requiem shark", plural: "requiem sharks", words: ["requiem shark", "whaler shark"], families: ["Carcharhinidae", "Galeocerdonidae"], excludedGenera: ["Negaprion", "Triaenodon", "Lamiopsis", "Glyphis"], features: [.smallSecondDorsal]),
        .init(id: "mackerel shark", plural: "mackerel sharks", words: ["mackerel shark"], families: ["Lamnidae"], features: [.smallSecondDorsal]),

        // Eels.
        .init(id: "moray", plural: "moray eels", words: ["moray", "moray eel", "morey", "morey eel"], families: ["Muraenidae"], shapes: [.serpentine], features: [.bigTeeth, .bigMouth], habitats: ["reef"], behaviors: ["hiding"]),
        .init(id: "garden eel", plural: "garden eels", words: ["garden eel"], genera: ["Heteroconger", "Gorgasia"], shapes: [.serpentine], habitats: ["sand"], behaviors: ["burrowing", "hiding", "swaying", "schooling"]),
        .init(id: "snake eel", plural: "snake eels", words: ["snake eel"], families: ["Ophichthidae"], shapes: [.serpentine], habitats: ["sand"], behaviors: ["burrowing", "crawling"]),
        .init(id: "conger", plural: "conger and garden eels", words: ["conger", "conger eel"], families: ["Congridae"], shapes: [.serpentine]),

        // Bony fishes.
        .init(id: "butterflyfish", plural: "butterflyfishes", words: ["butterflyfish", "butterfly fish", "bannerfish", "banner fish", "coralfish", "butterfly"], families: ["Chaetodontidae"], shapes: [.compressed, .round], features: [.smallMouth], behaviors: ["pairs"]),
        .init(id: "bannerfish", plural: "bannerfishes", words: [], genera: ["Heniochus"], shapes: [.compressed], features: [.streamer, .tallDorsal], defining: [.streamer]),
        .init(id: "longnose butterflyfish", plural: "longnose butterflyfishes", words: [], genera: ["Forcipiger", "Chelmon"], shapes: [.compressed], features: [.longSnout], defining: [.longSnout]),
        .init(id: "moorish idol", plural: "moorish idols", words: ["moorish idol"], families: ["Zanclidae"], shapes: [.compressed], features: [.streamer, .longSnout, .tallDorsal], defining: [.streamer, .longSnout]),
        .init(id: "angelfish", plural: "angelfishes", words: ["angelfish", "angel fish"], families: ["Pomacanthidae"], shapes: [.compressed], features: [.cheekSpine], defining: [.cheekSpine], behaviors: ["pairs"]),
        .init(id: "dwarf angelfish", plural: "dwarf angelfishes", words: ["dwarf angelfish", "dwarf angel", "pygmy angelfish"], genera: ["Centropyge"], shapes: [.compressed], features: [.cheekSpine]),
        .init(id: "surgeonfish", plural: "surgeonfishes", words: ["surgeonfish", "surgeon fish", "surgeon", "tang", "doctorfish"], families: ["Acanthuridae"], shapes: [.compressed], features: [.tailSpine, .smallMouth], defining: [.tailSpine], behaviors: ["grazing"]),
        .init(id: "unicornfish", plural: "unicornfishes", words: ["unicornfish", "unicorn fish"], genera: ["Naso"], features: [.tailSpine, .horns]),
        .init(id: "sailfin tang", plural: "sailfin tangs", words: ["sailfin tang"], genera: ["Zebrasoma"], shapes: [.compressed, .round], features: [.tailSpine, .tallDorsal, .longSnout]),
        .init(id: "rabbitfish", plural: "rabbitfishes", words: ["rabbitfish", "rabbit fish", "spinefoot", "foxface", "fox face"], families: ["Siganidae"], shapes: [.compressed], features: [.smallMouth], behaviors: ["pairs", "grazing"]),
        .init(id: "parrotfish", plural: "parrotfishes", words: ["parrotfish", "parrot fish", "parrot"], genera: parrotfishGenera, shapes: [.elongated], features: [.beak, .bluntHead], defining: [.beak], behaviors: ["grazing"]),
        .init(id: "bumphead parrotfish", plural: "bumphead parrotfishes", words: [], genera: ["Bolbometopon"], features: [.humpHead, .beak], defining: [.humpHead], behaviors: ["schooling"]),
        .init(id: "humphead wrasse", plural: "humphead wrasses", words: ["napoleon", "napoleon wrasse", "maori wrasse"], genera: ["Cheilinus"], features: [.humpHead, .thickLips]),
        .init(id: "bird wrasse", plural: "bird wrasses", words: ["bird wrasse"], genera: ["Gomphosus"], features: [.longSnout, .beak], defining: [.longSnout]),
        .init(id: "cleaner wrasse", plural: "cleaner wrasses", words: ["cleaner wrasse"], genera: ["Labroides"], shapes: [.elongated], behaviors: ["cleaning"]),
        .init(id: "wrasse", plural: "wrasses", words: ["wrasse", "hogfish", "coris"], families: ["Labridae"], excludedGenera: parrotfishGenera, shapes: [.elongated]),
        .init(id: "damselfish", plural: "damselfishes", words: ["damselfish", "damsel fish", "damsel", "chromis", "demoiselle", "sergeant major", "sergeant"], families: ["Pomacentridae"], shapes: [.compressed]),
        .init(id: "anemonefish", plural: "anemonefishes", words: ["anemonefish", "anemone fish", "clownfish", "clown fish", "nemo"], genera: ["Amphiprion", "Premnas"], habitats: ["anemone"]),
        .init(id: "grouper", plural: "groupers", words: ["grouper", "coral trout", "hind", "rockcod"], families: ["Epinephelidae"], features: [.bigMouth, .thickLips], behaviors: ["resting", "hiding"]),
        .init(id: "anthias", plural: "anthias", words: ["anthias", "anthia", "basslet", "fairy basslet"], families: ["Anthiadidae"], behaviors: ["schooling", "hovering"]),
        .init(id: "dottyback", plural: "dottybacks", words: ["dottyback"], families: ["Pseudochromidae"], behaviors: ["hiding"]),
        .init(id: "soapfish", plural: "soapfishes", words: ["soapfish", "soap fish"], families: ["Grammistidae"], features: [.upturnedMouth]),
        .init(id: "snapper", plural: "snappers", words: ["snapper"], families: ["Lutjanidae"], behaviors: ["schooling"]),
        .init(id: "fusilier", plural: "fusiliers", words: ["fusilier"], genera: ["Caesio", "Pterocaesio"], features: [.forkedTail], behaviors: ["schooling"]),
        .init(id: "grunt", plural: "grunts and sweetlips", words: ["grunt", "sweetlip", "sweetlips", "margate", "porkfish"], families: ["Haemulidae"], features: [.thickLips], behaviors: ["schooling"]),
        .init(id: "sweetlips", plural: "sweetlips", words: [], genera: ["Plectorhinchus", "Diagramma"], features: [.thickLips]),
        .init(id: "emperor", plural: "emperors", words: ["emperor"], families: ["Lethrinidae"]),
        .init(id: "bream", plural: "breams and porgies", words: ["bream", "seabream", "sea bream", "porgy"], families: ["Sparidae", "Nemipteridae"]),
        .init(id: "goatfish", plural: "goatfishes", words: ["goatfish", "goat fish"], families: ["Mullidae"], features: [.barbels], defining: [.barbels], habitats: ["sand"], behaviors: ["digging"]),
        .init(id: "squirrelfish", plural: "squirrelfishes and soldierfishes", words: ["squirrelfish", "squirrel fish", "soldierfish", "soldier fish"], families: ["Holocentridae"], features: [.bigEyes], defining: [.bigEyes], behaviors: ["hiding"]),
        .init(id: "bigeye", plural: "bigeyes", words: ["bigeye", "big eye fish"], families: ["Priacanthidae"], features: [.bigEyes, .upturnedMouth], behaviors: ["hiding"]),
        .init(id: "cardinalfish", plural: "cardinalfishes", words: ["cardinalfish", "cardinal fish", "cardinal"], families: ["Apogonidae"], features: [.bigEyes], behaviors: ["hiding", "hovering"]),
        .init(id: "sweeper", plural: "sweepers", words: ["sweeper", "glassfish", "glassy sweeper"], families: ["Pempheridae"], features: [.bigEyes], behaviors: ["schooling", "hiding"]),
        .init(id: "goby", plural: "gobies", words: ["goby", "gobie", "gobi"], families: ["Gobiidae"], shapes: [.elongated], features: [.legs], habitats: ["sand"], behaviors: ["perching", "resting", "burrowing"]),
        .init(id: "blenny", plural: "blennies", words: ["blenny", "blennie", "blenni", "fangblenny"], families: ["Blenniidae"], shapes: [.elongated], features: [.headTufts, .bluntHead], behaviors: ["perching", "hiding", "resting"]),
        .init(id: "triplefin", plural: "triplefins", words: ["triplefin"], families: ["Tripterygiidae"], shapes: [.elongated], behaviors: ["perching"]),
        .init(id: "dartfish", plural: "dartfishes and wormfishes", words: ["dartfish", "dart fish", "firefish", "dart goby"], families: ["Microdesmidae"], shapes: [.elongated], features: [.tallDorsal], behaviors: ["hovering", "burrowing"]),
        .init(id: "firefish", plural: "firefishes", words: [], genera: ["Nemateleotris"], shapes: [.elongated], features: [.tallDorsal, .streamer], behaviors: ["hovering", "burrowing"]),
        .init(id: "jawfish", plural: "jawfishes", words: ["jawfish", "jaw fish"], families: ["Opistognathidae"], shapes: [.elongated], features: [.bigMouth, .bluntHead, .bigEyes], habitats: ["sand"], behaviors: ["burrowing", "hiding", "mouthbrooding"]),
        .init(id: "tilefish", plural: "tilefishes", words: ["tilefish"], families: ["Malacanthidae"], shapes: [.elongated], behaviors: ["hovering", "burrowing", "mound"]),
        .init(id: "hawkfish", plural: "hawkfishes", words: ["hawkfish", "hawk fish"], families: ["Cirrhitidae"], features: [.headTufts], behaviors: ["perching", "resting"]),
        .init(id: "sandperch", plural: "sandperches", words: ["sandperch", "grubfish"], families: ["Pinguipedidae"], shapes: [.elongated], habitats: ["sand"], behaviors: ["perching", "resting"]),
        .init(id: "lizardfish", plural: "lizardfishes", words: ["lizardfish", "lizard fish", "looked like a lizard", "like a lizard", "lizard like"], families: ["Synodontidae"], shapes: [.elongated], features: [.bigTeeth, .bigMouth, .pointedHead], habitats: ["sand"], behaviors: ["resting", "burrowing", "perching"]),
        .init(id: "flathead", plural: "flatheads", words: ["flathead", "crocodilefish", "crocodile fish", "crocodile looking", "looked like a crocodile", "like a crocodile"], families: ["Platycephalidae"], shapes: [.elongated, .flat], features: [.bigMouth], habitats: ["sand"], behaviors: ["resting"]),
        .init(id: "flatfish", plural: "flatfishes", words: ["flounder", "sole", "flatfish", "halibut", "turbot", "plaice"], families: ["Bothidae", "Soleidae", "Paralichthyidae", "Pleuronectidae"], shapes: [.flat, .compressed], features: [.eyesOneSide], defining: [.eyesOneSide], habitats: ["sand"], behaviors: ["resting", "burrowing"]),
        .init(id: "lionfish", plural: "lionfishes", words: ["lionfish", "lion fish", "turkeyfish", "turkey fish", "zebrafish"], genera: lionfishGenera, features: [.longSpines, .fanFins, .headTufts], defining: [.longSpines, .fanFins], behaviors: ["hovering", "hiding"]),
        .init(id: "scorpionfish", plural: "scorpionfishes", words: ["scorpionfish", "scorpion fish"], families: ["Scorpaenidae"], excludedGenera: lionfishGenera, shapes: [.lumpy], features: [.headTufts, .bigMouth, .longSpines], behaviors: ["resting", "camouflage"]),
        .init(id: "stonefish", plural: "stonefishes", words: ["stonefish", "stone fish"], families: ["Synanceiidae"], shapes: [.lumpy], features: [.upturnedMouth, .bigMouth], behaviors: ["resting", "camouflage", "burrowing"]),
        .init(id: "waspfish", plural: "waspfishes", words: ["waspfish", "wasp fish"], families: ["Tetrarogidae"], shapes: [.leaflike, .compressed], features: [.tallDorsal], behaviors: ["swaying", "resting", "camouflage"]),
        .init(id: "leaf scorpionfish", plural: "leaf scorpionfishes", words: ["leaf fish", "leaffish", "leaf scorpionfish", "paperfish"], genera: ["Taenianotus"], shapes: [.leaflike, .compressed], features: [.tallDorsal], behaviors: ["swaying", "resting", "camouflage"]),
        .init(id: "frogfish", plural: "frogfishes", words: ["frogfish", "frog fish", "anglerfish", "angler fish"], families: ["Antennariidae", "Tathicarpidae", "Histiophrynidae"], shapes: [.lumpy, .round], features: [.legs, .upturnedMouth, .bigMouth], behaviors: ["resting", "camouflage"]),
        .init(id: "seamoth", plural: "seamoths", words: ["seamoth", "sea moth"], families: ["Pegasidae"], features: [.wings, .legs, .longSnout], habitats: ["sand"]),
        .init(id: "flying gurnard", plural: "flying gurnards", words: ["flying gurnard", "gurnard"], families: ["Dactylopteridae"], features: [.wings, .legs, .fanFins], habitats: ["sand"], behaviors: ["resting", "crawling"]),
        .init(id: "pufferfish", plural: "pufferfishes", words: ["pufferfish", "puffer fish", "puffer", "blowfish", "toby"], families: ["Tetraodontidae"], shapes: [.round], features: [.inflates, .beak], defining: [.inflates]),
        .init(id: "toby", plural: "tobies", words: [], genera: ["Canthigaster"], shapes: [.round], features: [.inflates, .longSnout, .pointedHead]),
        .init(id: "porcupinefish", plural: "porcupinefishes", words: ["porcupinefish", "porcupine fish", "burrfish", "balloonfish", "porcupine"], families: ["Diodontidae"], shapes: [.round], features: [.inflates, .longSpines, .bigEyes, .beak], defining: [.inflates, .longSpines]),
        .init(id: "boxfish", plural: "boxfishes", words: ["boxfish", "box fish", "trunkfish", "trunk fish"], families: ["Ostraciidae"], shapes: [.boxy], features: [.thickLips, .smallMouth]),
        .init(id: "cowfish", plural: "cowfishes", words: ["cowfish", "cow fish"], genera: ["Lactoria", "Acanthostracion"], shapes: [.boxy], features: [.horns], defining: [.horns]),
        .init(id: "triggerfish", plural: "triggerfishes", words: ["triggerfish", "trigger fish", "trigger", "durgon"], families: ["Balistidae"], shapes: [.compressed], features: [.bigTeeth], behaviors: ["attacking"]),
        .init(id: "filefish", plural: "filefishes", words: ["filefish", "file fish", "leatherjacket"], families: ["Monacanthidae"], shapes: [.compressed], features: [.longSnout, .smallMouth, .tallDorsal]),
        .init(id: "pipefish", plural: "pipefishes", words: ["pipefish", "pipe fish"], families: ["Syngnathidae"], excludedGenera: ["Hippocampus"], shapes: [.elongated, .serpentine], features: [.tubeMouth], defining: [.tubeMouth]),
        .init(id: "ghost pipefish", plural: "ghost pipefishes", words: ["ghost pipefish", "ghostpipefish"], families: ["Solenostomidae"], shapes: [.leaflike], features: [.tubeMouth, .fanFins], behaviors: ["vertical", "pairs", "camouflage", "hovering"]),
        .init(id: "cornetfish", plural: "cornetfishes and trumpetfishes", words: ["cornetfish", "cornet fish", "trumpetfish", "trumpet fish", "flutemouth"], families: ["Fistulariidae", "Aulostomidae"], shapes: [.elongated], features: [.tubeMouth, .longSnout], defining: [.tubeMouth, .longSnout], behaviors: ["hovering", "vertical"]),
        .init(id: "shrimpfish", plural: "shrimpfishes", words: ["shrimpfish", "razorfish"], families: ["Centriscidae"], features: [.longSnout], behaviors: ["vertical", "schooling"]),
        .init(id: "needlefish", plural: "needlefishes and halfbeaks", words: ["needlefish", "needle fish", "halfbeak", "ballyhoo", "garfish"], families: ["Belonidae", "Hemiramphidae", "Zenarchopteridae"], shapes: [.elongated], features: [.longSnout, .projectingJaw], habitats: ["surface"]),
        .init(id: "barracuda", plural: "barracudas", words: ["barracuda", "baracuda", "cuda"], families: ["Sphyraenidae"], genera: ["Sphyraena"], shapes: [.elongated, .torpedo], features: [.bigTeeth, .projectingJaw, .forkedTail, .pointedHead], behaviors: ["hovering"]),
        .init(id: "jack", plural: "jacks and trevallies", words: ["jack", "trevally", "pompano", "kingfish", "scad", "amberjack"], families: ["Carangidae"], shapes: [.compressed, .torpedo], features: [.forkedTail], habitats: ["open water"], behaviors: ["schooling", "hunting"]),
        .init(id: "tuna", plural: "tunas and mackerels", words: ["tuna", "mackerel", "bonito", "wahoo"], families: ["Scombridae"], shapes: [.torpedo], features: [.crescentTail, .forkedTail], habitats: ["open water"], behaviors: ["schooling"]),
        .init(id: "mahi-mahi", plural: "dolphinfishes", words: ["mahi mahi", "mahi", "dorado", "dolphinfish", "dolphin fish"], families: ["Coryphaenidae"], features: [.bluntHead, .forkedTail], habitats: ["open water"]),
        .init(id: "remora", plural: "remoras", words: ["remora", "suckerfish", "sucker fish"], families: ["Echeneidae"], shapes: [.elongated], features: [.sucker], defining: [.sucker]),
        .init(id: "spadefish", plural: "spadefishes and batfishes", words: ["spadefish", "batfish", "bat fish", "spade fish"], families: ["Ephippidae"], shapes: [.compressed, .round], behaviors: ["schooling"]),
        .init(id: "drum", plural: "drums and croakers", words: ["drum", "croaker", "drumfish"], families: ["Sciaenidae"]),
        .init(id: "reef drum", plural: "reef drums", words: [], genera: ["Eques", "Pareques", "Equetus"], features: [.tallDorsal, .streamer], behaviors: ["hiding"]),
        .init(id: "dragonet", plural: "dragonets", words: ["dragonet", "mandarinfish", "mandarin fish"], families: ["Callionymidae"], behaviors: ["perching", "hiding"]),
        .init(id: "mudskipper", plural: "mudskippers", words: ["mudskipper", "mud skipper"], families: ["Oxudercidae"]),
        .init(id: "stargazer", plural: "stargazers", words: ["stargazer"], families: ["Uranoscopidae"], features: [.upturnedMouth], habitats: ["sand"], behaviors: ["burrowing"]),
        .init(id: "catfish", plural: "catfishes", words: ["catfish", "cat fish"], families: ["Plotosidae", "Ariidae"], features: [.barbels], behaviors: ["schooling"]),
        .init(id: "sea chub", plural: "sea chubs", words: ["chub", "sea chub", "rudderfish", "drummer"], families: ["Kyphosidae"], behaviors: ["schooling"]),
        .init(id: "silverside", plural: "silversides and sardines", words: ["silverside", "sardine", "herring", "anchovy", "baitfish", "bait fish"], families: ["Atherinidae", "Dorosomatidae"], shapes: [.torpedo], behaviors: ["schooling"]),

        // Invertebrates.
        .init(id: "crab", plural: "crabs", words: ["crab"], families: ["Diogenidae", "Paguridae", "Portunidae", "Cancridae", "Grapsidae", "Majidae", "Ocypodidae", "Carcinidae", "Gecarcinidae", "Oregoniidae", "Geryonidae", "Macrophthalmidae", "Calappidae", "Carpiliidae"], features: [.claws, .legs, .shell], defining: [.claws], behaviors: ["crawling"]),
        .init(id: "lobster", plural: "lobsters", words: ["lobster", "crayfish"], families: ["Palinuridae", "Scyllaridae", "Nephropidae", "Astacidae"], features: [.antennae, .legs], defining: [.antennae], behaviors: ["hiding", "crawling"]),
        .init(id: "spiny lobster", plural: "spiny lobsters", words: ["spiny lobster", "crawfish"], families: ["Palinuridae"], features: [.antennae, .legs, .longSpines], behaviors: ["hiding", "crawling"]),
        .init(id: "slipper lobster", plural: "slipper lobsters", words: ["slipper lobster", "shovel nosed lobster"], families: ["Scyllaridae"], shapes: [.flat], features: [.legs], behaviors: ["hiding", "crawling"]),
        .init(id: "clawed lobster", plural: "clawed lobsters", words: [], families: ["Nephropidae"], features: [.claws, .antennae]),
        .init(id: "shrimp", plural: "shrimps and prawns", words: ["shrimp", "prawn"], families: ["Penaeidae", "Palaemonidae", "Aristeidae", "Sergestidae", "Campylonotidae"], features: [.antennae, .legs]),
        .init(id: "cuttlefish", plural: "cuttlefishes", words: ["cuttlefish", "cuttle fish"], families: ["Sepiidae"], features: [.arms, .bigEyes, .frill], defining: [.arms], habitats: ["sand"], behaviors: ["hovering", "camouflage"]),
        .init(id: "conch", plural: "conchs and other sea snails", words: ["conch", "whelk", "cowrie", "cowry", "triton"], families: ["Strombidae", "Volutidae", "Ranellidae", "Melongenidae", "Muricidae", "Buccinidae", "Busyconidae", "Cypraeidae", "Nassariidae", "Neritidae", "Trochidae"], features: [.shell], defining: [.shell], habitats: ["sand"], behaviors: ["crawling"]),
        .init(id: "bivalve", plural: "clams, oysters and scallops", words: ["clam", "oyster", "scallop", "mussel", "cockle"], families: ["Pectinidae", "Veneridae", "Ostreidae", "Arcidae", "Cardiidae", "Mytilidae", "Cyrenidae", "Donacidae", "Lucinidae", "Pholadidae", "Arcticidae", "Tridacnidae"], features: [.shell, .hingedShell], defining: [.shell, .hingedShell]),
        .init(id: "abalone", plural: "abalones", words: ["abalone"], families: ["Haliotidae"], features: [.shell, .earShell], defining: [.shell, .earShell]),
        .init(id: "coiled shell", plural: "sea snails", words: [], families: ["Strombidae", "Volutidae", "Ranellidae", "Melongenidae", "Muricidae", "Buccinidae", "Busyconidae", "Nassariidae", "Neritidae", "Trochidae"], features: [.spiralShell], defining: [.spiralShell]),
        .init(id: "swimming crab", plural: "swimming crabs", words: ["swimming crab", "swimmer crab"], families: ["Portunidae"], excludedGenera: ["Carcinus"], features: [.claws, .legs, .shell, .paddleLegs], defining: [.claws, .paddleLegs], behaviors: ["burrowing", "crawling"]),
        .init(id: "spider crab", plural: "spider crabs", words: ["spider crab", "decorator crab"], families: ["Majidae", "Oregoniidae", "Inachidae", "Epialtidae", "Mithracidae"], features: [.claws, .legs, .shell, .longLegs, .decorated], defining: [.claws], behaviors: ["crawling"]),
        .init(id: "ghost crab", plural: "ghost and fiddler crabs", words: ["ghost crab", "fiddler crab"], families: ["Ocypodidae", "Macrophthalmidae"], excludedGenera: ["Ucides"], features: [.claws, .legs, .stalkedEyes], defining: [.claws], habitats: ["sand"], behaviors: ["burrowing", "crawling"]),

        .init(id: "hermit crab", plural: "hermit crabs", words: ["hermit crab", "hermitcrab", "hermit"], families: ["Diogenidae", "Paguridae"], features: [.claws, .legs, .antennae, .borrowedShell], defining: [.claws, .legs, .borrowedShell], behaviors: ["crawling"]),

        // Known to divers, and outside the catalogue unless a record is added.
        .init(id: "sea slug", plural: "sea slugs", words: ["sea slug", "slug"], families: sapSuckers, orders: Set(slugOrders.values.joined()), features: [.horns], behaviors: ["crawling"], knownSpecies: 3368),
        // WoRMS keeps the dorids in an order of their own; divers call them nudibranchs all the same.
        .init(id: "nudibranch", plural: "nudibranchs", words: ["nudibranch", "nudi"], orders: slugOrders["nudibranch"]!, features: [.horns], behaviors: ["crawling"], knownSpecies: 2211),
        .init(id: "sea hare", plural: "sea hares", words: ["sea hare"], orders: slugOrders["sea hare"]!, features: [.horns], behaviors: ["crawling"]),
        .init(id: "leaf slug", plural: "sap-sucking sea slugs", words: ["leaf sheep", "sea sheep", "leaf slug", "sap sucking slug", "sacoglossan"], families: sapSuckers, orders: slugOrders["leaf slug"]!),
        .init(id: "headshield slug", plural: "headshield slugs", words: ["headshield slug", "head shield slug", "bubble snail"], orders: slugOrders["headshield slug"]!),
        // Taken for a nudibranch more often than anything else: flat, bright, and without horns or gills.
        .init(id: "flatworm", plural: "flatworms", words: ["flatworm", "flat worm"], orders: ["Polycladida"], shapes: [.flat]),
        .init(id: "starfish", plural: "starfishes", words: ["starfish", "star fish", "sea star", "seastar", "star shaped", "star like", "starlike", "like a star", "shaped like a star", "cushion star", "sun star"], categories: ["sea star"], features: [.arms], defining: [.arms], behaviors: ["crawling", "resting"]),
        .init(id: "brittle star", plural: "brittle stars", words: ["brittle star", "brittlestar", "basket star"], families: ["Ophiotrichidae"]),
        .init(id: "feather star", plural: "feather stars", words: ["crinoid", "feather star", "featherstar", "sea lily"], families: ["Comatulidae"]),
        .init(id: "dolphin", plural: "dolphins", words: ["dolphin", "porpoise"], families: ["Delphinidae"]),
        .init(id: "whale", plural: "whales", words: ["whale", "humpback whale", "orca"], families: ["Balaenopteridae"]),
        .init(id: "seal", plural: "seals and sea lions", words: ["seal", "sea lion", "sealion", "walru", "otter", "sea otter"], families: ["Otariidae", "Phocidae"]),
        .init(id: "manatee", plural: "manatees and dugongs", words: ["manatee", "dugong", "sea cow"], families: ["Trichechidae"]),
        .init(id: "sea snake", plural: "sea snakes", words: ["sea snake", "sea krait", "seasnake", "krait"], families: ["Elapidae"]),
        .init(id: "coral", plural: "corals", words: ["coral", "sea fan", "sea whip", "gorgonian"], families: ["Acroporidae"]),
        .init(id: "sea anemone", plural: "sea anemones", words: ["anemone", "sea anemone", "carpet anemone"], categories: ["sea anemone"], features: [.arms], defining: [.arms], behaviors: ["resting"]),
        .init(id: "sponge", plural: "sponges", words: ["sponge"], families: ["Spongiidae"]),
        .init(id: "mantis shrimp", plural: "mantis shrimps", words: ["mantis shrimp", "mantis prawn", "stomatopod", "thumb splitter"], orders: ["Stomatopoda"], features: [.stalkedEyes, .legs, .antennae, .claws], defining: [.stalkedEyes], behaviors: ["hiding", "burrowing"], knownSpecies: 455),
        .init(id: "bird", plural: "birds", words: ["bird", "seagull", "gull", "pelican", "cormorant", "penguin", "tern", "heron"], families: ["Laridae"]),
        .init(id: "land animal", plural: "land animals", words: ["dog", "cat", "crocodile", "alligator", "frog", "toad", "monkey", "horse", "cow", "pig", "lizard", "iguana", "human", "diver", "spider"], families: ["Crocodylidae"]),
    ]

    /// Animals without the fins and tail of a fish, which are never asked about them.
    static func isFinless(_ id: String) -> Bool { finless.contains(id) }
    private static let finless: Set<String> = finlessCategories.union(slugs).union([notFish, "crab", "lobster", "spiny lobster", "slipper lobster", "clawed lobster", "shrimp", "cuttlefish", "conch", "coiled shell", "bivalve", "abalone", "swimming crab", "spider crab", "ghost crab", "hermit crab", "flatworm", "starfish", "brittle star", "sea anemone", "feather star", "coral", "sponge", "mantis shrimp"])

    /// Groups whose name already says what the body looks like from above.
    static let kindsWithOutline: Set<String> = ["guitarfish", "sawfish", "butterfly ray", "electric ray"]
    /// A ray with a disc: one whose body can be round or like a diamond.
    static func isDiscShaped(_ id: String) -> Bool { ["ray", "manta", "eagle ray", "electric ray", "skate", "butterfly ray", "cownose ray", "whiptail stingray", "round stingray"].contains(id) }

    enum Relation { case covers, refines, excludes, other }
    /// Whether a chosen kind of animal covers a written one ("crustacean" and "crab"), is a narrower
    /// one of it (the reverse), or rules it out ("shark" and "octopus"). `.other` when none can be said.
    static func relation(_ chosen: String, _ written: String) -> Relation {
        guard chosen != written else { return .covers }
        guard byID[written]?.isBroad == false else {
            // "Fish" written, "crab" chosen.
            if written == "fish" { return isFinless(chosen) ? .excludes : .other }
            return .other
        }
        if chosen == "fish" { return isFinless(written) || outside.contains(written) ? .excludes : .covers }
        if chosen == notFish { return isFinless(written) || outside.contains(written) ? .covers : .excludes }
        if chosen == sharkOrRay { return ["shark", "ray"].contains(kind(of: written)) ? .covers : .excludes }
        if chosen == "sea slug", slugs.contains(written) { return .covers }
        if written == "sea slug", slugs.contains(chosen) { return .refines }
        let own = kind(of: chosen), other = kind(of: written)
        if own != other { return .excludes }
        return own == chosen ? .covers : own == written ? .refines : .excludes
    }
    private static let outside: Set<String> = ["dolphin", "whale", "seal", "manatee", "bird", "land animal", "turtle"]
    private static let kinds: [String: Set<String>] = [
        "shark": ["whale shark", "hammerhead", "thresher", "nurse shark", "zebra shark", "bamboo shark", "angel shark", "requiem shark", "mackerel shark", "horn shark", "wobbegong", "sand tiger"],
        "ray": ["sawfish", "guitarfish", "manta", "eagle ray", "electric ray", "skate", "butterfly ray", "cownose ray", "whiptail stingray", "round stingray"],
        "crustacean": ["crab", "lobster", "spiny lobster", "slipper lobster", "clawed lobster", "shrimp", "mantis shrimp", "swimming crab", "spider crab", "ghost crab", "hermit crab"],
        "mollusk": slugs.union(["conch", "coiled shell", "bivalve", "abalone"]),
    ]
    /// The main group a narrower one belongs to; itself when it is a main group.
    private static func kind(of id: String) -> String { kinds.first { $0.value.contains(id) }?.key ?? (byID[id]?.categories.isEmpty == false || isFinless(id) || outside.contains(id) ? id : "fish") }

    static let byID: [String: MarineGroup] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}
