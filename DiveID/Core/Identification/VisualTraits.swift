import Foundation

/// One thing a diver can choose in the visual builder. The observations are what the engine
/// compares, the same ones a written description gives; the label and picture are what the
/// diver sees. All of it is fixed here and never written from a species.
struct VisualOption: Sendable, Identifiable {
    let key: String
    let label: String
    /// Kinds of animal it makes sense for, by `VisualTraits.animals` key; nil for all.
    var kinds: Set<String>? = nil
    /// Shown before "More" when no animal is chosen.
    var isCommon = true
    /// A measurement beside the label, in the units the app is set to.
    var metric: String? = nil
    var imperial: String? = nil
    let observations: [DiverObservation]
    var id: String { key }

    /// Chosen animals leave out only what none of them has.
    func suits(_ animals: [String]) -> Bool { VisualTraits.suits(kinds, animals) }
    func detail(in unit: DepthUnit) -> String? { unit == .feet ? imperial : metric }
}

struct VisualPart: Sendable, Identifiable {
    let key: String
    let label: String
    let region: BodyRegion
    var kinds: Set<String>? = nil
    /// Its tips, not all of it.
    var isEdge = false
    /// In a sentence, where the key isn't the word for it.
    var noun: String? = nil
    var id: String { key }
    func suits(_ animals: [String]) -> Bool { VisualTraits.suits(kinds, animals) }
}

struct VisualColor: Sendable, Identifiable {
    let key: String
    let label: String
    /// In the words and weights the description reader uses for the same colour.
    let color: ColorDescription
    var id: String { key }
}

extension VisualDescription.Section {
    var title: String {
        switch self {
        case .animal: "Animal"
        case .shape: "Body shape"
        case .colors: "Colours"
        case .markings: "Markings"
        case .features: "Features"
        case .size: "Size"
        case .habitat: "Where it was"
        case .behavior: "Behaviour"
        case .depth: "Depth"
        }
    }
    /// Above the section's choices.
    var question: String {
        switch self {
        case .animal: "What kind of animal was it?"
        case .shape: "What shape was its body?"
        case .colors: "What colours did you see?"
        case .markings: "What markings did it have?"
        case .features: "Anything that stood out?"
        case .size: "About how long was it?"
        case .habitat: "Where was it?"
        case .behavior: "What was it doing?"
        case .depth: "How deep were you?"
        }
    }
    /// Several choices are allowed.
    var allowsSeveral: Bool { ![.shape, .size, .depth].contains(self) }
}

enum VisualTraits {
    static let colorLimit = 3
    static let plainLabel = "No obvious markings"

    // MARK: Animals

    private static let finned: Set<String> = ["fish", "eel", "seahorse", "shark", "ray"]
    private static let fishes: Set<String> = ["fish", "eel", "seahorse"]
    private static let limbed: Set<String> = ["crustacean", "hermit", "other"]
    /// Nobody speaks of a sea star's head or belly.
    private static let headed: Set<String> = Set(animals.map(\.key)).subtracting(["star", "anemone"])
    /// Animals of a few centimetres, measured in smaller steps.
    private static let small: Set<String> = ["slug", "mantis"]

    /// Animals that a build's catalogue may lack, and the group that shows whether it has them.
    /// Their first species are drafts, which Release leaves out, so Release must not offer them.
    private static let groupOfAnimal = ["star": "starfish", "anemone": "sea anemone", "hermit": "hermit crab", "slug": "sea slug", "mantis": "mantis shrimp"]
    static let uncertainAnimals = Set(groupOfAnimal.keys)
    /// Those of them with no species in the catalogue as this build shows it.
    static func absentAnimals(from species: [LocalSpeciesProfile]) -> Set<String> {
        Set(groupOfAnimal.filter { _, id in
            guard let group = MarineGroups.byID[id] else { return true }
            return !species.contains { group.contains(genus: SpeciesProfileBuilder.genus($0), family: $0.taxonomy?.family, order: $0.taxonomy?.order, categories: Set($0.categories)) }
        }.keys)
    }

    static func suits(_ kinds: Set<String>?, _ animals: [String]) -> Bool {
        guard let kinds, !animals.isEmpty else { return true }
        return animals.contains { kinds.contains($0) }
    }

    private static func seen(_ kind: DiverObservation.Kind, _ phrase: String, certainty: Double = 1) -> DiverObservation { DiverObservation(kind: kind, certainty: certainty, phrase: phrase) }
    private static func group(_ id: String, _ phrase: String? = nil) -> DiverObservation { seen(.group(id), phrase ?? id) }

    /// The kinds of animal the catalogue has. "Fish" covers eels and seahorses, as the engine
    /// takes it, and an "eel" is anything snake-like: a snake eel or a pipefish isn't ruled out.
    static let animals: [VisualOption] = [
        .init(key: "fish", label: "Fish", observations: [group("fish")]),
        .init(key: "eel", label: "Eel or snake-like", observations: [seen(.shape(.serpentine), "snake-like body")]),
        .init(key: "shark", label: "Shark", observations: [group("shark")]),
        .init(key: "ray", label: "Ray", observations: [group("ray")]),
        .init(key: "seahorse", label: "Seahorse", observations: [group("seahorse")]),
        .init(key: "turtle", label: "Turtle", observations: [group("turtle")]),
        .init(key: "crustacean", label: "Crab, lobster or shrimp", observations: [group("crustacean")]),
        .init(key: "hermit", label: "Hermit crab", observations: [group("hermit crab")]),
        .init(key: "mantis", label: "Mantis shrimp", observations: [group("mantis shrimp")]),
        .init(key: "slug", label: "Nudibranch or sea slug", observations: [group("sea slug", "nudibranch or sea slug")]),
        .init(key: "star", label: "Sea star", observations: [group("starfish", "sea star")]),
        .init(key: "anemone", label: "Sea anemone", observations: [group("sea anemone")]),
        .init(key: "octopus", label: "Octopus", observations: [group("octopus")]),
        .init(key: "squid", label: "Squid", observations: [group("squid")]),
        .init(key: "cuttlefish", label: "Cuttlefish", observations: [group("cuttlefish")]),
        .init(key: "mollusk", label: "Snail, clam or shell", observations: [group("mollusk", "shell or sea snail")]),
        .init(key: "jellyfish", label: "Jellyfish", observations: [group("jellyfish")]),
        .init(key: "urchin", label: "Sea urchin", observations: [group("sea urchin")]),
        .init(key: "cucumber", label: "Sea cucumber", observations: [group("sea cucumber")]),
        .init(key: "worm", label: "Worm", observations: [group("worm")]),
        .init(key: "other", label: "Something else", observations: [group(MarineGroups.notFish, "not a fish")]),
    ]

    /// Several kinds mean "one of these", so together they say only what they have in common:
    /// never that it was one of them.
    static func animalObservations(_ keys: [String]) -> [DiverObservation] {
        let known = keys.filter { key in animals.contains { $0.key == key } }
        guard known.count > 1 else { return known.first.flatMap { option($0, in: .animal)?.observations } ?? [] }
        let chosen = Set(known)
        if chosen.isSubset(of: fishes) { return [group("fish")] }
        if chosen.isSubset(of: ["shark", "ray"]) { return [group(MarineGroups.sharkOrRay)] }
        if chosen.isSubset(of: ["crustacean", "hermit", "mantis"]) { return [group("crustacean")] }
        if chosen.isSubset(of: ["mollusk", "slug"]) { return [group("mollusk", "snail, shell or slug")] }
        if chosen.isDisjoint(with: finned) { return [group(MarineGroups.notFish)] }
        return []
    }

    // MARK: Shapes

    static let shapes: [VisualOption] = {
        func shape(_ key: String, _ label: String, _ value: ShapeClass, _ kinds: Set<String>, common: Bool = true) -> VisualOption {
            .init(key: key, label: label, kinds: kinds, isCommon: common, observations: [seen(.shape(value), value.name)])
        }
        return [
            shape("tall", "Tall and thin, like a plate", .compressed, ["fish"]),
            shape("torpedo", "Streamlined, like a torpedo", .torpedo, ["fish", "shark"]),
            shape("long", "Long and slender", .elongated, ["fish", "shark"]),
            shape("snake", "Like a snake or ribbon", .serpentine, ["fish", "eel"]),
            shape("round", "Round, like a ball", .round, ["fish"]),
            shape("box", "Like a box", .boxy, ["fish"]),
            shape("lumpy", "Lumpy, like a rock", .lumpy, ["fish"]),
            shape("leaf", "Like a leaf", .leaflike, ["fish"]),
            shape("flat", "Flat, like a pancake", .flat, ["fish", "shark", "ray"]),
            .init(key: "roundDisc", label: "Round or oval from above", kinds: ["ray"], isCommon: false, observations: [seen(.feature(.roundDisc), AnatomyFeature.roundDisc.name)]),
            .init(key: "diamondDisc", label: "Like a diamond or kite", kinds: ["ray"], isCommon: false, observations: [seen(.feature(.diamondDisc), AnatomyFeature.diamondDisc.name)]),
            .init(key: "wideDisc", label: "Much wider than long", kinds: ["ray"], isCommon: false, observations: [seen(.feature(.wideDisc), AnatomyFeature.wideDisc.name)]),
            .init(key: "guitar", label: "Flat front, shark-like tail", kinds: ["ray"], isCommon: false, observations: [group("guitarfish", "guitar-shaped ray")]),
            .init(key: "crab", label: "Wide, like a crab", kinds: ["crustacean"], isCommon: false, observations: [group("crab")]),
            .init(key: "lobster", label: "Long, like a lobster", kinds: ["crustacean"], isCommon: false, observations: [group("lobster")]),
            .init(key: "shrimp", label: "Slim, like a shrimp", kinds: ["crustacean"], isCommon: false, observations: [group("shrimp")]),
            .init(key: "snail", label: "One coiled or domed shell", kinds: ["mollusk"], isCommon: false, observations: [group("conch", "sea snail")]),
            .init(key: "clam", label: "Two-part shell", kinds: ["mollusk"], isCommon: false, observations: [group("bivalve", "two-part shell")]),
            .init(key: "broad", label: "Broad or oval", kinds: ["slug"], isCommon: false, observations: [seen(.shape(.flat), "broad body")]),
            .init(key: "narrow", label: "Long and narrow", kinds: ["slug"], isCommon: false, observations: [seen(.shape(.elongated), "long, narrow body")]),
            .init(key: "ear", label: "Flat, like an ear", kinds: ["mollusk"], isCommon: false, observations: [group("abalone", "ear-shaped shell")]),
        ]
    }()

    // MARK: Colours

    /// Each reads as the same word does in a description. Two swatches never mean the same thing.
    static let colors: [VisualColor] = {
        func named(_ key: String, _ label: String, _ word: String? = nil) -> VisualColor {
            let concepts = MarineVocabulary.lexicon[DescriptionNormalizer.key(word ?? key)] ?? []
            let color = concepts.lazy.compactMap { if case .color(let value) = $0 { return value }; return nil }.first
            return VisualColor(key: key, label: label, color: color!)
        }
        let darkGray = VisualColor(key: "darkGray", label: "Dark grey", color: ColorDescription(words: "dark grey", weightsOf: ColorDescription(.gray).merged(ColorDescription(.black))))
        return [named("black", "Black"), darkGray, named("gray", "Grey"), named("silver", "Silver"), named("white", "White"), named("cream", "Cream"), named("tan", "Tan"), named("brown", "Brown"),
                named("red", "Red"), named("pink", "Pink"), named("orange", "Orange"), named("yellow", "Yellow"), named("olive", "Olive"), named("green", "Green"),
                named("turquoise", "Turquoise"), named("blue", "Blue"), named("purple", "Purple")]
    }()
    static func color(_ key: String) -> VisualColor? { colors.first { $0.key == key } }

    /// "Blue and yellow", "Blue or green".
    static func names(_ keys: [String], either: Bool = false) -> String {
        let labels = keys.map { color($0)?.label ?? $0 }
        guard let last = labels.last, labels.count > 1 else { return labels.first ?? "" }
        return labels.dropLast().joined(separator: ", ") + (either ? " or " : " and ") + last.lowercased()
    }

    static let parts: [VisualPart] = [
        .init(key: "body", label: "Body", region: .body),
        .init(key: "tail", label: "Tail", region: .tail, kinds: finned.union(["mantis"])),
        .init(key: "fins", label: "Fins", region: .fins, kinds: ["fish", "seahorse", "shark"]),
        .init(key: "head", label: "Head", region: .head, kinds: headed.subtracting(["slug"])),
        .init(key: "legs", label: "Legs or claws", region: .legs, kinds: limbed),
        .init(key: "arms", label: "Arms or tentacles", region: .arms, kinds: ["star", "anemone"]),
        .init(key: "middle", label: "Middle", region: .disc, kinds: ["star", "anemone"]),
        .init(key: "stalk", label: "Stalk", region: .column, kinds: ["anemone"]),
        .init(key: "horns", label: "Horns", region: .rhinophores, kinds: ["slug"]),
        .init(key: "hornTips", label: "Horn tips", region: .rhinophores, kinds: ["slug"], isEdge: true, noun: "horn tips"),
        .init(key: "plume", label: "Feathery tuft", region: .gillPlume, kinds: ["slug"], noun: "feathery tuft"),
        .init(key: "edge", label: "Edge of the body", region: .mantleEdge, kinds: ["slug"]),
        .init(key: "growths", label: "Fingers on the back", region: .cerata, kinds: ["slug"], noun: "fingers on the back"),
        .init(key: "growthTips", label: "Tips of the fingers", region: .cerata, kinds: ["slug"], isEdge: true, noun: "tips of the fingers on its back"),
        .init(key: "eyes", label: "Eyes", region: .eye, kinds: ["mantis"]),
        .init(key: "claws", label: "Front claws", region: .claws, kinds: ["mantis"], noun: "front claws"),
    ]

    static func observations(_ value: VisualDescription.PartColors, _ part: VisualPart) -> [DiverObservation] {
        let known = value.colors.compactMap(color)
        guard let first = known.first else { return [] }
        func seen(_ color: ColorDescription) -> DiverObservation {
            Self.seen(.color(color, region: part.region, edge: part.isEdge), part.key == "body" ? color.words : "\(color.words) \(part.noun ?? (part.key == "legs" ? "legs or claws" : part.key))")
        }
        guard value.isEither, known.count > 1 else { return known.map { seen($0.color) } }
        // One colour the diver can't settle on: a record with any of them fits, and none counts twice.
        let merged = known.dropFirst().reduce(first.color) { $0.merged($1.color) }
        return [seen(ColorDescription(words: known.map { $0.color.words }.joined(separator: " or "), weightsOf: merged))]
    }

    // MARK: Markings

    /// How a marking is read. Edges and masks are a colour on a part, so without a colour they say nothing.
    private enum MarkingKind { case pattern(PatternKind, PatternOrientation? = nil, region: BodyRegion? = nil, count: ClosedRange<Int>? = nil), edge(BodyRegion), patch(BodyRegion) }
    private struct MarkingEntry { let option: VisualOption; let noun: String; let kind: MarkingKind; var places = true; var counts: String? = nil }

    private static let markingEntries: [MarkingEntry] = {
        func entry(_ key: String, _ label: String, _ noun: String, _ kind: MarkingKind, kinds: Set<String>? = nil, common: Bool = true, places: Bool = true, counts: String? = nil) -> MarkingEntry {
            MarkingEntry(option: .init(key: key, label: label, kinds: kinds, isCommon: common, observations: []), noun: noun, kind: kind, places: places, counts: counts)
        }
        return [
            entry("bars", "Bars up and down", "vertical bars", .pattern(.stripes, .vertical), counts: "stripes"),
            entry("lines", "Stripes along the body", "horizontal stripes", .pattern(.stripes, .horizontal), counts: "stripes"),
            entry("diagonal", "Slanted stripes", "diagonal stripes", .pattern(.stripes, .diagonal), counts: "stripes"),
            entry("stripes", "Stripes, not sure which way", "stripes", .pattern(.stripes), counts: "stripes"),
            entry("spots", "Spots", "spots", .pattern(.spots), counts: "spots"),
            entry("speckles", "Speckled all over", "speckles", .pattern(.spots, count: 7...100), places: false),
            entry("eyespot", "A spot like an eye", "eye-like spot", .pattern(.eyespot), counts: "spots"),
            entry("blotches", "Blotches or marbling", "blotches", .pattern(.patches)),
            entry("saddles", "Saddles over the back", "saddles", .pattern(.saddles), common: false, places: false),
            entry("net", "Net or maze", "net-like pattern", .pattern(.net), common: false),
            entry("rings", "Rings", "rings", .pattern(.stripes, .ring), common: false),
            entry("eyeStripe", "Stripe through the eye", "stripe through the eye", .pattern(.stripes, region: .eye), kinds: finned, common: false, places: false),
            entry("mask", "Mask on the face", "mask on the face", .patch(.face), kinds: finned, common: false, places: false),
            entry("finEdge", "Coloured edge on the fins", "fin edges", .edge(.fins), kinds: ["fish", "shark"], common: false, places: false),
            entry("tailMarks", "Markings on the tail", "markings on the tail", .pattern(.marks, region: .tail), kinds: finned, common: false, places: false),
        ]
    }()
    static let markings: [VisualOption] = markingEntries.map(\.option)
    private static let entryByKey = Dictionary(uniqueKeysWithValues: markingEntries.map { ($0.option.key, $0) })

    static let places: [VisualPart] = [
        .init(key: "head", label: "Head", region: .head, kinds: headed), .init(key: "back", label: "Back", region: .back, kinds: headed), .init(key: "side", label: "Side", region: .side, kinds: headed),
        .init(key: "belly", label: "Belly", region: .belly, kinds: headed), .init(key: "arms", label: "Arms or tentacles", region: .arms, kinds: ["star", "anemone"]), .init(key: "middle", label: "Middle", region: .disc, kinds: ["star", "anemone"]),
        .init(key: "gill", label: "Behind the head", region: .gill, kinds: finned),
        .init(key: "backFin", label: "Back fin", region: .dorsalFin, kinds: ["fish", "seahorse", "shark"]), .init(key: "fins", label: "Fins", region: .fins, kinds: ["fish", "seahorse", "shark", "ray"]),
        .init(key: "tailBase", label: "Near the tail", region: .tailBase, kinds: finned), .init(key: "tail", label: "Tail", region: .tail, kinds: finned.union(["crustacean", "mantis"])),
        .init(key: "edge", label: "Edge of the body", region: .mantleEdge, kinds: ["slug"]), .init(key: "claws", label: "Front claws", region: .claws, kinds: ["mantis"]),
        .init(key: "legs", label: "Legs or claws", region: .legs, kinds: limbed),
    ]
    static func hasPlaces(_ key: String) -> Bool { entryByKey[key]?.places ?? false }
    /// It is a colour on a part, and says nothing until the colour is chosen.
    static func needsColor(_ key: String) -> Bool { switch entryByKey[key]?.kind { case .edge, .patch: true; default: false } }

    /// "One", "A few": the same choices, and the same meaning, as the follow-up questions.
    static func counts(_ key: String) -> [RefinementChoice] {
        switch entryByKey[key]?.counts { case "stripes": RefinementTopic.stripeCount.choices; case "spots": RefinementTopic.spotCount.choices; default: [] }
    }

    /// "black and white vertical bars on the back".
    static func text(_ marking: VisualDescription.Marking) -> String {
        guard let entry = entryByKey[marking.pattern] else { return marking.pattern }
        let colors = marking.colors.isEmpty ? "" : names(marking.colors).lowercased() + " "
        let count = counts(marking.pattern).first { $0.key == marking.count }.map { " (\($0.label.lowercased()))" } ?? ""
        let place = places.first { $0.key == marking.place }.map { ", \($0.label.lowercased())" } ?? ""
        return colors + entry.noun + count + place
    }

    static func observations(_ marking: VisualDescription.Marking, _ animals: [String]) -> [DiverObservation] {
        guard let entry = entryByKey[marking.pattern] else { return [] }
        let shades = marking.colors.compactMap(color).map(\.color), phrase = ((shades.isEmpty ? "" : shades.map(\.words).joined(separator: " and ") + " ") + entry.noun)
        switch entry.kind {
        case .edge(let region): return shades.map { seen(.color($0, region: region, edge: true), "\($0.words) \(entry.noun)") }
        case .patch(let region): return shades.map { seen(.color($0, region: region, edge: false), "\($0.words) \(entry.noun)") }
        case .pattern(let kind, let orientation, let own, let count):
            let place = entry.places ? places.first { $0.key == marking.place && $0.suits(animals) } : nil
            var number = count
            if let choice = counts(marking.pattern).first(where: { $0.key == marking.count }), case .pattern(_, _, _, _, let range)? = choice.observations.first?.kind { number = range }
            return [seen(.pattern(kind, colors: shades, region: own ?? place?.region, orientation: orientation, count: number), place.map { "\(phrase) on the \($0.region.name)" } ?? phrase)]
        }
    }

    // MARK: Features

    private static func feature(_ feature: AnatomyFeature, _ label: String, _ kinds: Set<String>? = nil, common: Bool = true, certainty: Double = 1) -> VisualOption {
        .init(key: String(describing: feature), label: label, kinds: kinds, isCommon: common, observations: [seen(.feature(feature), feature.name, certainty: certainty)])
    }
    /// Few divers look, and a tail is forked or not depending on how it was held: as sure as the
    /// follow-up question about it is, and never more. A straight edge isn't offered: records call
    /// many tails "truncate" that a text calls something else, so few straight ones are known (D-CC-46).
    private static func tail(_ choice: String, _ label: String) -> VisualOption {
        .init(key: "tail-" + choice, label: label, kinds: ["fish", "shark"], observations: RefinementTopic.tailShape.choice(choice)!.observations)
    }
    static let tailKeys: Set<String> = ["tail-forked", "tail-rounded", "tail-pointed"]
    /// Of each of these an animal has one: choosing another takes the first back.
    static let exclusive: [Set<String>] = [tailKeys, ["fiveArms", "manyArms"], ["longArms", "shortArms", "cushion"], ["longTentacles", "shortTentacles", "carpet", "feathery"], ["smoothSkin", "bumpy"], ["gillPlume", "cerata"], ["clubs", "spears"]]

    static let features: [VisualOption] = [
        feature(.longSnout, "Long, pointed nose", ["fish", "shark", "ray"]),
        feature(.tubeMouth, "Mouth like a tube", ["fish", "seahorse"], common: false),
        feature(.beak, "Beak-like mouth", ["fish", "turtle"], common: false),
        feature(.bigMouth, "Very wide mouth", ["fish", "shark", "ray", "eel"]),
        feature(.thickLips, "Thick lips", ["fish"]),
        feature(.bigTeeth, "Obvious teeth", ["fish", "shark", "eel"], common: false),
        feature(.barbels, "Whiskers", ["fish", "shark", "eel"]),
        feature(.humpHead, "Hump on the forehead", ["fish"]),
        feature(.horns, "Horns", ["fish", "ray", "octopus"]),
        feature(.headTufts, "Tufts on the head", ["fish", "seahorse"], common: false),
        feature(.hammerHead, "Hammer-shaped head", ["shark"], common: false),
        feature(.saw, "Snout like a saw", ["ray", "shark"], common: false),
        feature(.bigEyes, "Large eyes", ["fish", "squid", "cuttlefish"]),
        feature(.eyesOneSide, "Both eyes on one side", ["fish"], common: false),
        feature(.streamer, "Long trailing fin", ["fish"]),
        feature(.tallDorsal, "Tall back fin", ["fish", "shark"], common: false),
        feature(.fanFins, "Large fins like fans", ["fish"]),
        feature(.wings, "Fins like wings", ["ray", "fish"], common: false),
        feature(.longSpines, "Long spines", ["fish", "urchin", "crustacean", "shark", "star"]),
        feature(.tailSpine, "Sharp blade by the tail", ["fish"], common: false),
        tail("forked", "Forked tail"), tail("rounded", "Rounded tail"), tail("pointed", "Pointed tail"),
        feature(.whipTail, "Tail like a whip", ["ray"], common: false),
        feature(.longTail, "Very long tail", ["shark", "ray", "fish"], common: false),
        feature(.ridges, "Ridges along the back", ["shark", "turtle", "fish"], common: false),
        feature(.inflates, "Puffed itself up", ["fish"], common: false),
        feature(.claws, "Claws", ["crustacean", "other"]),
        feature(.antennae, "Long antennae", ["crustacean", "other"]),
        feature(.legs, "Legs, or walks on its fins", ["crustacean", "fish", "other"], common: false),
        feature(.arms, "Arms or tentacles", ["other", "octopus", "squid", "cuttlefish", "jellyfish"]),
        feature(.shell, "A hard shell", ["other", "crustacean", "turtle", "mollusk"]),
        feature(.flippers, "Flippers", ["turtle", "other"], common: false),
        feature(.frill, "Frilly fin around the body", ["cuttlefish", "squid", "other"], common: false),
        feature(.shortTail, "Short tail", ["ray"], common: false),
        feature(.tailFlap, "Flap of skin on the tail", ["ray"], common: false),
        feature(.projectingHead, "Head that sticks out in front", ["ray"], common: false),
        feature(.thorny, "Thorns along the back", ["ray", "shark"], common: false),
        feature(.equalDorsals, "Two back fins the same size", ["shark"], common: false),
        feature(.smallSecondDorsal, "Tiny second back fin", ["shark"], common: false),
        feature(.transparent, "See-through body", ["slug", "crustacean", "squid", "jellyfish", "fish", "other"], common: false),
        feature(.decorated, "Covered in seaweed or sponge", ["crustacean", "urchin"], common: false),
        feature(.longLegs, "Long, thin legs", ["crustacean"], common: false),
        feature(.paddleLegs, "Back legs like paddles", ["crustacean"], common: false),
        feature(.longClaws, "Long, thin claws", ["crustacean"], common: false),
        feature(.stalkedEyes, "Eyes on stalks", ["crustacean", "mantis"], common: false),
        .init(key: "bumpy", label: "Bumpy skin", kinds: ["octopus", "cuttlefish", "cucumber", "other", "star", "slug"], isCommon: false, observations: [seen(.feature(.bumpySkin), AnatomyFeature.bumpySkin.name)]),
        .init(key: "slugHorns", label: "Two horns on its head", kinds: ["slug"], isCommon: false, observations: [seen(.feature(.horns), "horns on its head")]),
        feature(.gillPlume, "Feathery tuft on its back", ["slug"], common: false),
        feature(.cerata, "Soft fingers on its back", ["slug"], common: false),
        .init(key: "frillyEdge", label: "Frilly edge", kinds: ["slug"], isCommon: false, observations: [seen(.feature(.frill), "frilly edge")]),
        feature(.clubs, "Front arms like clubs", ["mantis"], common: false),
        feature(.spears, "Front arms like spears", ["mantis"], common: false),
        feature(.fiveArms, "Five arms", ["star"]),
        feature(.manyArms, "More than five arms", ["star"]),
        feature(.longArms, "Long, thin arms", ["star"]),
        feature(.shortArms, "Short or thick arms", ["star"]),
        feature(.cushion, "Hardly any arms, a cushion", ["star"]),
        feature(.smoothSkin, "Smooth surface", ["star", "slug"]),
        feature(.longTentacles, "Long tentacles", ["anemone"]),
        feature(.shortTentacles, "Short tentacles", ["anemone"]),
        feature(.carpet, "Like a carpet", ["anemone"]),
        feature(.feathery, "Fine and fluffy", ["anemone"]),
        feature(.bubbleTips, "Tips swollen like bubbles", ["anemone"]),
        feature(.hostsFish, "Fish living in it", ["anemone"]),
        feature(.hostsShrimp, "Shrimps or crabs living in it", ["anemone"]),
        feature(.oneBigClaw, "One claw much bigger", ["hermit"]),
        feature(.hairy, "Hairy legs or claws", ["hermit"]),
        feature(.carriesAnemone, "Anemones on its shell", ["hermit"]),
    ]

    // MARK: Size, place, behaviour and depth

    /// The lengths a description's "smaller than my finger" or "the size of my hand" gives.
    static let sizes: [VisualOption] = {
        let large = Set(animals.map { $0.key }).subtracting(small)
        func size(_ key: String, _ label: String, _ lower: Double, _ upper: Double, _ metric: String, _ imperial: String, _ own: Set<String>? = nil) -> VisualOption {
            .init(key: key, label: label, kinds: own ?? large, isCommon: own == nil, metric: metric, imperial: imperial, observations: [seen(.size(.init(lower: lower, upper: upper, basis: .comparison)), label.lowercased(), certainty: 0.8)])
        }
        return [
            size("mm5", "Smaller than a grain of rice", 0.2, 0.5, "under 5 mm", "under ¼ in", small),
            size("mm10", "About a grain of rice", 0.5, 1, "5–10 mm", "¼–⅜ in", small),
            size("cm2", "About a fingernail", 1, 2, "1–2 cm", "⅜–¾ in", small),
            size("cm5", "Up to half a finger", 2, 5, "2–5 cm", "¾–2 in", small),
            size("cm10", "Up to a finger", 5, 10, "5–10 cm", "2–4 in", small),
            size("cm20", "Up to a hand", 10, 20, "10–20 cm", "4–8 in", small),
            size("over20", "Longer than a hand", 20, 45, "over 20 cm", "over 8 in", small),
            size("tiny", "Smaller than a finger", 8 * 0.3, 8 * 0.95, "under 8 cm", "under 3 in"),
            size("finger", "Finger length", 8 * 0.7, 8 * 1.4, "6–11 cm", "2–4 in"),
            size("hand", "Hand length", 18 * 0.7, 18 * 1.4, "13–25 cm", "5–10 in"),
            size("forearm", "Forearm length", 40 * 0.7, 40 * 1.4, "28–56 cm", "11–22 in"),
            size("arm", "Arm length", 65 * 0.7, 65 * 1.4, "45–90 cm", "1½–3 ft"),
            size("metre", "About 1 metre", 70, 140, "70–140 cm", "2½–4½ ft"),
            size("overMetre", "Longer than 1 metre", 105, 200, "1–2 m", "3½–6½ ft"),
            size("person", "Longer than a person", 170 * 1.05, 1500, "over 1.8 m", "over 6 ft"),
        ]
    }()

    static let habitats: [VisualOption] = [
        .init(key: "reef", label: "Coral reef", observations: [seen(.habitat("reef"), "coral reef")]),
        .init(key: "rock", label: "Rocky reef", observations: [seen(.habitat("rock"), "rocky reef")]),
        .init(key: "sand", label: "Sand", observations: [seen(.habitat("sand"), "sand")]),
        .init(key: "rubble", label: "Broken coral or rubble", observations: [seen(.habitat("rubble"), "rubble")]),
        .init(key: "mud", label: "Mud", observations: [seen(.habitat("mud"), "mud")]),
        .init(key: "seagrass", label: "Seagrass", observations: [seen(.habitat("seagrass"), "seagrass")]),
        .init(key: "mangrove", label: "Mangroves", observations: [seen(.habitat("mangrove"), "mangroves")]),
        .init(key: "openWater", label: "Open water", observations: [seen(.habitat("open water"), "open water")]),
        .init(key: "surface", label: "Near the surface", observations: [seen(.habitat("surface"), "near the surface")]),
        .init(key: "wall", label: "Wall or drop-off", observations: [seen(.habitat("wall"), "wall")]),
        .init(key: "wreck", label: "Wreck", observations: [seen(.habitat("wreck"), "wreck")]),
        // As a description's "in a cave" is read: records say that an animal hides, not in what.
        .init(key: "hole", label: "Cave, hole or ledge", observations: [seen(.behavior("hiding"), "hiding")]),
        .init(key: "anemone", label: "In an anemone", observations: [seen(.habitat("anemone"), "in an anemone")]),
    ]

    static let companyKeys: Set<String> = ["alone", "pair", "group"]
    static let behaviors: [VisualOption] = [
        .init(key: "alone", label: "Alone", observations: [seen(.behavior("solitary"), "alone")]),
        .init(key: "pair", label: "In a pair", observations: [seen(.behavior("pairs"), "in a pair")]),
        .init(key: "group", label: "In a group or school", observations: [seen(.behavior("schooling"), "in a group")]),
        .init(key: "hovering", label: "Hovering", observations: [seen(.behavior("hovering"), "hovering")]),
        .init(key: "hiding", label: "Hiding", observations: [seen(.behavior("hiding"), "hiding")]),
        .init(key: "resting", label: "Resting or keeping still", observations: [seen(.behavior("resting"), "resting")]),
        .init(key: "buried", label: "Buried in the sand", observations: [seen(.behavior("burrowing"), "buried")]),
        .init(key: "crawling", label: "Crawling or walking", observations: [seen(.behavior("crawling"), "crawling")]),
        .init(key: "upright", label: "Upright or head down", observations: [seen(.behavior("vertical"), "upright")]),
        .init(key: "grazing", label: "Nibbling at coral or rock", observations: [seen(.behavior("grazing"), "nibbling at the reef")]),
        .init(key: "cleaning", label: "Cleaning another animal", observations: [seen(.behavior("cleaning"), "cleaning another animal")]),
        .init(key: "clinging", label: "Holding on with its tail", kinds: ["seahorse", "fish"], isCommon: false, observations: [seen(.behavior("clinging"), "holding on with its tail")]),
        .init(key: "swaying", label: "Swaying", isCommon: false, observations: [seen(.behavior("swaying"), "swaying")]),
    ]

    static let depths: [VisualOption] = RefinementTopic.depth.choices.map { .init(key: $0.key, label: $0.label, metric: $0.metric, imperial: $0.imperial, observations: $0.observations) }

    // MARK: Looking up

    static func options(_ section: VisualDescription.Section) -> [VisualOption] {
        switch section {
        case .animal: animals
        case .shape: shapes
        case .markings: markings
        case .features: features
        case .size: sizes
        case .habitat: habitats
        case .behavior: behaviors
        case .depth: depths
        case .colors: []
        }
    }
    private static let byKey: [VisualDescription.Section: [String: VisualOption]] = Dictionary(uniqueKeysWithValues: VisualDescription.Section.allCases.map { ($0, Dictionary(uniqueKeysWithValues: options($0).map { ($0.key, $0) })) })
    static func option(_ key: String, in section: VisualDescription.Section) -> VisualOption? { byKey[section]?[key] }

    /// An animal the catalogue lacks isn't offered, nor what only it can have.
    private static func isPossible(_ option: VisualOption, _ section: VisualDescription.Section, without absent: Set<String>) -> Bool {
        section == .animal ? !absent.contains(option.key) : !(option.kinds?.isSubset(of: absent) ?? false)
    }
    /// What to show for the animal chosen: only what it can have, or the common ones first when none is.
    static func offered(_ section: VisualDescription.Section, for animals: [String], without absent: Set<String>, showsAll: Bool = false) -> [VisualOption] {
        options(section).filter { option in isPossible(option, section, without: absent) && (animals.isEmpty ? option.isCommon || showsAll : option.suits(animals)) }
    }
    static func hidesMore(_ section: VisualDescription.Section, for animals: [String], without absent: Set<String>) -> Bool {
        animals.isEmpty && options(section).contains { !$0.isCommon && isPossible($0, section, without: absent) }
    }
}
