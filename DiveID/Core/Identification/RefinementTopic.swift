import Foundation

/// What a follow-up question can ask about. Raw values are stored with saved
/// identifications, so they never change meaning; a new topic gets a new name.
enum RefinementTopic: String, CaseIterable, Codable, Sendable {
    case animal, bodyPlan, shape
    case bodyColor, tailColor, finColor, headColor
    case markings, stripeDirection, stripeCount, stripeColor, spotCount, spotColor, spotPlace
    case tailShape, snout, whiskers, spines, head, antennae, claws
    case size, place, activity, company, depth
    case limbColor
    case finTips
    // CC-007E: rays, sharks, crustaceans, shells and soft-bodied animals.
    case discShape, tailLength, tailMarks, width, rough
    case backFins, backFinTip, tailEdge
    case limbBands, seeThrough, shellKind, skin
    // CC-007I: sea stars, sea anemones and hermit crabs. Asked only where the catalogue has them.
    case armedKind, armCount, armShape, surface
    case tentacles, tentacleTips, guests
    case homeShell, clawSize, hairy
    // CC-007J: sea slugs and mantis shrimps, asked only where the catalogue has them.
    case headHorns, hornColor, backGrowth, edgeColor, slugShape
    case eyeStalks, clawKind, tailSpots
    case smallSize
}

/// One possible answer. The observation is what the engine compares; the label is what the
/// diver reads. Both are fixed here, and never written from a species.
struct RefinementChoice: Sendable {
    let key: String
    let label: String
    /// A measurement beside the label, in the units the app is set to.
    var metric: String? = nil
    var imperial: String? = nil
    let observations: [DiverObservation]

    func detail(in unit: DepthUnit) -> String? { unit == .feet ? imperial : metric }
}

extension RefinementTopic {
    /// A guided answer is a choice from a short list, so it is trusted a little less than
    /// something the diver thought to mention.
    static let answerCertainty = 0.9
    /// "Something else" rules out the answers offered, gently: a record can be wrong or partial.
    static let somethingElseCertainty = 0.6
    /// "No clear markings": records list faint and juvenile markings that a diver wouldn't.
    private static let plainCertainty = 0.5

    var question: String {
        switch self {
        case .animal: "Which was it most like?"
        case .bodyPlan: "What did you notice about its body?"
        case .shape: "What shape was its body?"
        case .bodyColor: "What was the main colour of its body?"
        case .tailColor: "What colour was its tail?"
        case .finColor: "What colour were its fins?"
        case .headColor: "What colour was its head?"
        case .markings: "What markings did it have?"
        case .stripeDirection: "Which way did the stripes run?"
        case .stripeCount: "About how many stripes were there?"
        case .stripeColor: "What colour were the stripes?"
        case .spotCount: "About how many spots were there?"
        case .spotColor: "What colour were the spots?"
        case .spotPlace: "Where were the spots?"
        case .tailShape: "What shape was the end of its tail?"
        case .snout: "What was its nose like?"
        case .whiskers: "Did it have whiskers under its mouth?"
        case .spines: "Did it have long spines?"
        case .head: "Was there anything on its head?"
        case .antennae: "Did it have long feelers?"
        case .claws: "Did it have claws?"
        case .size: "About how long was it?"
        case .place: "Where was it?"
        case .activity: "What was it doing?"
        case .company: "Was it alone?"
        case .depth: "About how deep were you?"
        case .limbColor: "What colour were its legs or claws?"
        case .finTips: "Did its fins have tips or edges in another colour?"
        case .discShape: "What shape was its body from above?"
        case .tailLength: "How long was its tail?"
        case .tailMarks: "Did its tail have bands or another colour?"
        case .width: "About how wide was it, from wing tip to wing tip?"
        case .rough: "Did it have thorns or bumps along its back?"
        case .backFins: "How big was its second back fin?"
        case .backFinTip: "Was the tip of its back fin another colour?"
        case .tailEdge: "Did its tail have a tip or edge in another colour?"
        case .limbBands: "Did its legs have bands?"
        case .seeThrough: "Could you see through its body?"
        case .shellKind: "What kind of shell did it have?"
        case .skin: "Was its skin smooth or bumpy?"
        case .armedKind: "What did it look like?"
        case .armCount: "How many arms did it have?"
        case .armShape: "What were its arms like?"
        case .surface: "What was its surface like?"
        case .tentacles: "What were its tentacles like?"
        case .tentacleTips: "What were the tips of its tentacles like?"
        case .guests: "Was anything living in it?"
        case .homeShell: "Was it living inside a snail's shell?"
        case .clawSize: "Was one claw much bigger than the other?"
        case .hairy: "Were its legs or claws hairy?"
        case .headHorns: "Did it have two soft horns on its head?"
        case .hornColor: "What colour were the horns on its head?"
        case .backGrowth: "Was anything growing on its back?"
        case .edgeColor: "Did the edge of its body have another colour?"
        case .slugShape: "Was its body broad or narrow?"
        case .eyeStalks: "Were its eyes on stalks?"
        case .clawKind: "What were its large front arms like?"
        case .tailSpots: "Did its tail have spots?"
        case .smallSize: "About how long was it?"
        }
    }

    /// Before the answer in a list: "Tail colour: Yellow".
    var title: String {
        switch self {
        case .animal: "Kind of animal"
        case .bodyPlan: "Body"
        case .shape: "Body shape"
        case .bodyColor: "Body colour"
        case .tailColor: "Tail colour"
        case .finColor: "Fin colour"
        case .headColor: "Head colour"
        case .markings: "Markings"
        case .stripeDirection: "Stripe direction"
        case .stripeCount: "Number of stripes"
        case .stripeColor: "Stripe colour"
        case .spotCount: "Number of spots"
        case .spotColor: "Spot colour"
        case .spotPlace: "Where the spots were"
        case .tailShape: "Tail shape"
        case .snout: "Nose"
        case .whiskers: "Whiskers"
        case .spines: "Long spines"
        case .head: "Head"
        case .antennae: "Long feelers"
        case .claws: "Claws"
        case .size: "Size"
        case .place: "Where it was"
        case .activity: "What it was doing"
        case .company: "Company"
        case .depth: "Depth"
        case .limbColor: "Leg or claw colour"
        case .finTips: "Fin tips or edges"
        case .discShape: "Shape from above"
        case .tailLength: "Tail length"
        case .tailMarks: "Tail markings"
        case .width: "Width"
        case .rough: "Thorns or bumps"
        case .backFins: "Second back fin"
        case .backFinTip: "Back fin tip"
        case .tailEdge: "Tail tip or edge"
        case .limbBands: "Bands on the legs"
        case .seeThrough: "See-through"
        case .shellKind: "Kind of shell"
        case .skin: "Skin"
        case .armedKind: "Looked like"
        case .armCount: "Number of arms"
        case .armShape: "Arms"
        case .surface: "Surface"
        case .tentacles: "Tentacles"
        case .tentacleTips: "Tentacle tips"
        case .guests: "Living in it"
        case .homeShell: "In a snail's shell"
        case .clawSize: "One claw much bigger"
        case .hairy: "Hairy legs or claws"
        case .headHorns: "Horns on its head"
        case .hornColor: "Horn colour"
        case .backGrowth: "On its back"
        case .edgeColor: "Edge colour"
        case .slugShape: "Broad or narrow"
        case .eyeStalks: "Eyes on stalks"
        case .clawKind: "Front arms"
        case .tailSpots: "Spots on the tail"
        case .smallSize: "Size"
        }
    }

    /// Whether the choices cover every animal, so "Something else" would mean nothing.
    var isExhaustive: Bool {
        switch self {
        case .headHorns, .backGrowth, .slugShape, .eyeStalks, .clawKind, .tailSpots: true
        case .animal, .bodyPlan, .markings, .stripeCount, .spotCount, .snout, .whiskers, .spines, .head, .antennae, .claws, .size, .company, .depth, .finTips, .tailLength, .tailMarks, .width, .rough, .backFinTip, .tailEdge, .limbBands, .seeThrough, .skin, .armedKind, .armCount, .armShape, .surface, .tentacles, .tentacleTips, .guests, .homeShell, .clawSize, .hairy: true
        case .shape, .bodyColor, .tailColor, .finColor, .headColor, .stripeDirection, .stripeColor, .spotColor, .spotPlace, .tailShape, .place, .activity, .limbColor, .discShape, .backFins, .shellKind, .hornColor, .edgeColor: false
        // Seven sizes, of which at most four are shown: those that would tell the most.
        case .smallSize: false
        }
    }

    /// Every choice is always shown, not only those the leading species have.
    var showsEveryChoice: Bool { isExhaustive }

    /// How likely a diver is to have noticed it and to remember it, 0...1.
    var memorability: Double {
        switch self {
        case .animal, .shellKind, .armedKind, .homeShell: 1
        case .bodyColor, .shape, .bodyPlan: 0.95
        case .tailColor, .markings, .stripeDirection, .seeThrough, .armShape: 0.9
        case .size, .claws, .snout, .company, .place, .discShape, .tailLength, .armCount, .surface, .tentacles, .guests, .clawSize, .slugShape, .smallSize: 0.85
        case .stripeColor, .spines, .head, .width, .headHorns, .hornColor, .backGrowth: 0.8
        case .headColor, .spotColor, .spotPlace, .antennae, .activity, .limbColor, .skin, .backFinTip, .tentacleTips, .hairy, .edgeColor, .clawKind, .eyeStalks: 0.75
        case .spotCount, .stripeCount, .finTips, .tailMarks, .tailEdge, .limbBands, .tailSpots: 0.7
        case .finColor, .whiskers, .depth, .rough, .backFins: 0.65
        // Few divers look, and a tail is forked or not depending on how it was held.
        case .tailShape: 0.45
        }
    }

    /// How much an answer says about the species rather than about the moment, usually 0...1: where a
    /// fish was and what it was doing change from one minute to the next, its tail does not.
    var diagnosticValue: Double {
        switch self {
        // Also decides which other questions make sense, so it comes before most of them.
        case .animal: 1.5
        case .bodyPlan, .shape, .markings, .stripeDirection, .snout, .whiskers, .spines, .head, .antennae, .claws, .tailShape, .discShape, .tailLength, .shellKind, .rough, .backFins, .seeThrough, .skin, .armedKind, .armCount, .armShape, .surface, .tentacles, .tentacleTips, .homeShell, .clawSize, .hairy: 1
        case .headHorns, .backGrowth, .slugShape, .eyeStalks, .clawKind: 1
        case .hornColor, .edgeColor, .tailSpots,
             .tailColor, .headColor, .stripeColor, .spotColor, .spotPlace, .limbColor, .finTips, .tailMarks, .backFinTip, .tailEdge, .limbBands: 0.95
        case .bodyColor, .stripeCount, .spotCount: 0.9
        // Fishes come and go; most hosts have none at the moment.
        case .guests: 0.7
        case .finColor: 0.85
        case .size, .width, .smallSize: 0.7
        case .place, .activity: 0.5
        case .company: 0.45
        case .depth: 0.3
        }
    }

    /// How often a record that says something agrees with what a field guide would, 0...1. Measured
    /// on 135 species (Reports/Identification/CC-007B.md) and rounded; a figure from
    /// few species is set lower.
    var agreement: Double {
        switch self {
        case .animal, .bodyPlan, .shellKind, .armedKind, .homeShell, .headHorns: 0.95
        case .shape, .stripeDirection, .stripeColor, .spotColor, .size, .smallSize, .place: 0.9
        case .bodyColor, .finColor, .headColor, .company: 0.85
        case .tailColor, .activity, .tailShape: 0.8
        case .markings, .spotPlace, .spotCount, .whiskers, .head, .antennae, .claws, .limbColor, .depth, .finTips: 0.7
        // From the few species they are for, so set low.
        case .discShape, .tailLength, .width, .armCount, .armShape, .tentacles, .guests, .clawSize, .hornColor, .backGrowth, .slugShape, .clawKind: 0.8
        case .tailMarks, .rough, .backFins, .backFinTip, .tailEdge, .limbBands, .seeThrough, .skin, .surface, .tentacleTips, .hairy, .edgeColor, .eyeStalks, .tailSpots: 0.7
        case .stripeCount: 0.6
        case .snout: 0.5
        // Records call any firm back fin "spines"; a diver means a lionfish's or an urchin's.
        case .spines: 0.2
        }
    }

    /// Details of a shark or ray that take a close look. "Not sure" about one makes the others a poorer bet.
    var isCloseLook: Bool { [.discShape, .tailLength, .tailMarks, .width, .rough, .backFins, .backFinTip, .tailEdge].contains(self) }

    /// "No clear markings" and "no long spines" are true of the animal and tell nothing about its
    /// record: species a field guide calls plain have stripes on record as often as any other
    /// (55% against 50%), and any firm back fin is recorded as spines. The answer is kept, and not used.
    /// Not so for a hermit crab's claws: they are what it shows, and "about the same" is a thing seen.
    var noSaysNothing: Bool { [.markings, .spines, .finTips, .tailMarks, .rough, .backFinTip, .tailEdge, .limbBands, .seeThrough, .skin, .tentacleTips, .guests, .hairy, .edgeColor, .eyeStalks, .tailSpots, .headHorns].contains(self) }

    /// Kinds of animal a question is about; it is never weighed up where the catalogue has none of them.
    var isAbout: Set<String>? {
        switch self {
        case .armedKind: ["starfish", "sea anemone"]
        case .armCount, .armShape, .surface: ["starfish"]
        case .tentacles, .tentacleTips, .guests: ["sea anemone"]
        case .homeShell, .clawSize, .hairy: ["hermit crab"]
        case .headHorns, .hornColor, .backGrowth, .edgeColor, .slugShape: ["sea slug"]
        case .eyeStalks, .clawKind, .tailSpots: ["mantis shrimp"]
        case .smallSize: ["sea slug", "mantis shrimp"]
        default: nil
        }
    }

    var choices: [RefinementChoice] { Self.allChoices[self]! }
    func choice(_ key: String) -> RefinementChoice? { choices.first { $0.key == key } }

    /// What an answer tells the engine. "Not sure" says nothing.
    func observations(for response: RefinementAnswer, offered: [String]) -> [DiverObservation] {
        switch response {
        case .notSure: return []
        case .option(let key): return choice(key)?.observations ?? []
        case .somethingElse:
            guard !isExhaustive else { return [] }
            return offered.compactMap(choice).flatMap(\.observations).filter(\.isPresent).map { item in
                var item = item
                item.isPresent = false; item.certainty = Self.somethingElseCertainty
                return item
            }
        }
    }

    // MARK: The choices

    /// The colours a diver picks from. Records store pink as red and purple as blue, and swap
    /// silver with grey and olive with brown, so each pair is one choice.
    static let palette: [(key: String, label: String, colors: [MarineColor])] = [
        ("black", "Black", [.black]), ("white", "White", [.white]), ("gray", "Grey or silver", [.gray, .silver]), ("brown", "Brown", [.brown]),
        ("red", "Red or pink", [.red, .pink]), ("orange", "Orange", [.orange]), ("yellow", "Yellow", [.yellow]), ("green", "Green", [.green]), ("blue", "Blue or purple", [.blue, .purple]),
    ]

    static func description(of entry: (key: String, label: String, colors: [MarineColor])) -> ColorDescription {
        let merged = entry.colors.dropFirst().reduce(ColorDescription(entry.colors[0])) { $0.merged(ColorDescription($1)) }
        return ColorDescription(words: entry.label.lowercased(), weightsOf: merged)
    }

    private static func seen(_ kind: DiverObservation.Kind, _ phrase: String, present: Bool = true, certainty: Double = answerCertainty) -> DiverObservation {
        DiverObservation(kind: kind, isPresent: present, certainty: certainty, phrase: phrase)
    }
    private static func feature(_ feature: AnatomyFeature, present: Bool = true, certainty: Double = answerCertainty) -> DiverObservation { seen(.feature(feature), feature.name, present: present, certainty: certainty) }
    private static func pattern(_ kind: PatternKind, _ phrase: String, colors: [ColorDescription] = [], region: BodyRegion? = nil, orientation: PatternOrientation? = nil, count: ClosedRange<Int>? = nil, present: Bool = true, certainty: Double = answerCertainty) -> DiverObservation {
        seen(.pattern(kind, colors: colors, region: region, orientation: orientation, count: count), phrase, present: present, certainty: certainty)
    }
    private static func colors(_ part: String, _ make: (ColorDescription) -> DiverObservation.Kind) -> [RefinementChoice] {
        palette.map { entry in
            let color = description(of: entry)
            return RefinementChoice(key: entry.key, label: entry.label, observations: [seen(make(color), part.isEmpty ? color.words : "\(color.words) \(part)")])
        }
    }
    private static var brightTips: ColorDescription {
        let all = [MarineColor.yellow, .orange, .blue].map { ColorDescription($0) }.reduce(ColorDescription(.yellow)) { $0.merged($1) }
        return ColorDescription(words: "yellow, orange or blue", Dictionary(uniqueKeysWithValues: zip(MarineColor.allCases, all.weights)))
    }
    private static let anyColor = ColorDescription(words: "coloured", Dictionary(uniqueKeysWithValues: MarineColor.allCases.map { ($0, [.brown, .gray, .white].contains($0) ? 0.4 : 1) }))
    private static func yesNo(_ feature: AnatomyFeature) -> [RefinementChoice] {
        [.init(key: "yes", label: "Yes", observations: [Self.feature(feature)]), .init(key: "no", label: "No", observations: [Self.feature(feature, present: false)])]
    }

    private static let allChoices: [RefinementTopic: [RefinementChoice]] = Dictionary(uniqueKeysWithValues: allCases.map { ($0, makeChoices($0)) })

    private static func makeChoices(_ topic: RefinementTopic) -> [RefinementChoice] {
        switch topic {
        case .animal: [
            .init(key: "fish", label: "A fish", observations: [seen(.group("fish"), "fish", certainty: 1)]),
            .init(key: "sharkRay", label: "A shark or ray", observations: [seen(.group(MarineGroups.sharkOrRay), "shark or ray", certainty: 1)]),
            .init(key: "eel", label: "An eel or snake", observations: [seen(.shape(.serpentine), "like an eel or snake")]),
            .init(key: "other", label: "Something with a shell, legs or arms, or a soft body", observations: [seen(.group(MarineGroups.notFish), "not a fish", certainty: 1)]),
        ]
        case .bodyPlan: [
            .init(key: "legs", label: "Legs or claws", observations: [feature(.legs)]),
            .init(key: "shell", label: "A shell", observations: [feature(.shell)]),
            .init(key: "arms", label: "Arms or tentacles", observations: [feature(.arms)]),
            .init(key: "none", label: "None of these", observations: [feature(.legs, present: false), feature(.shell, present: false), feature(.arms, present: false)]),
        ]
        case .shape: [
            .init(key: "snake", label: "Like a snake", observations: [seen(.shape(.serpentine), "snake-like body")]),
            .init(key: "long", label: "Long and slender", observations: [seen(.shape(.elongated), "long, slender body")]),
            .init(key: "tall", label: "Tall or round from the side", observations: [seen(.shape(.compressed), "tall, thin body")]),
            .init(key: "flat", label: "Flat, like a pancake", observations: [seen(.shape(.flat), "flat body")]),
            .init(key: "box", label: "Like a box", observations: [seen(.shape(.boxy), "box-shaped body")]),
            .init(key: "leaf", label: "Like a leaf", observations: [seen(.shape(.leaflike), "leaf-like body")]),
            .init(key: "lumpy", label: "Lumpy, like a rock", observations: [seen(.shape(.lumpy), "lumpy body")]),
        ]
        case .bodyColor: colors("") { .color($0, region: .body, edge: false) }
        case .tailColor: colors("tail") { .color($0, region: .tail, edge: false) }
        case .finColor: colors("fins") { .color($0, region: .fins, edge: false) }
        case .headColor: colors("head") { .color($0, region: .head, edge: false) }
        case .limbColor: colors("legs or claws") { .color($0, region: .legs, edge: false) }
        case .finTips: [
            .init(key: "dark", label: "Yes, black or dark", observations: [seen(.color(ColorDescription(.black), region: .fins, edge: true), "black fin tips or edges")]),
            .init(key: "white", label: "Yes, white or pale", observations: [seen(.color(ColorDescription(.white), region: .fins, edge: true), "white fin tips or edges")]),
            .init(key: "bright", label: "Yes, yellow, orange or blue", observations: [seen(.color(brightTips, region: .fins, edge: true), "bright fin tips or edges")]),
            .init(key: "none", label: "No", observations: []),
        ]
        case .discShape: [
            .init(key: "round", label: "Round or oval", observations: [feature(.roundDisc)]),
            .init(key: "diamond", label: "Like a diamond or kite", observations: [feature(.diamondDisc)]),
            .init(key: "wide", label: "Much wider than long, like wings", observations: [feature(.wideDisc)]),
            .init(key: "shark", label: "Flat in front, like a shark behind", observations: [seen(.group("guitarfish"), "guitar-shaped ray")]),
        ]
        case .tailLength: [
            .init(key: "long", label: "Longer than its body", observations: [feature(.longTail)]),
            .init(key: "short", label: "Shorter than its body", observations: [feature(.shortTail)]),
        ]
        case .tailMarks: [
            .init(key: "bands", label: "Yes, bands", observations: [pattern(.stripes, "bands on the tail", region: .tail)]),
            .init(key: "white", label: "Yes, white or pale", observations: [seen(.color(ColorDescription(.white), region: .tail, edge: false), "white tail")]),
            .init(key: "dark", label: "Yes, black or dark", observations: [seen(.color(ColorDescription(.black), region: .tail, edge: false), "black tail")]),
            .init(key: "plain", label: "No", observations: []),
        ]
        case .width: [
            width("small", "Up to my forearm", 15, 45, "under 45 cm", "under 1½ ft"),
            width("medium", "Up to the length of my arm", 45, 90, "45–90 cm", "1½–3 ft"),
            width("large", "Up to my outstretched arms", 90, 180, "90–180 cm", "3–6 ft"),
            width("huge", "Wider than that", 180, 700, "over 180 cm", "over 6 ft"),
        ]
        case .rough: yesNo(.thorny)
        case .backFins: [
            .init(key: "same", label: "About as big as the first", observations: [feature(.equalDorsals)]),
            .init(key: "smaller", label: "Much smaller than the first", observations: [feature(.smallSecondDorsal)]),
        ]
        case .backFinTip: tips("back fin tip", .dorsalFin)
        case .tailEdge: tips("tail tip or edge", .tail)
        case .limbBands: [
            .init(key: "yes", label: "Yes", observations: [pattern(.stripes, "bands on the legs", region: .legs)]),
            .init(key: "no", label: "No", observations: []),
        ]
        case .seeThrough: yesNo(.transparent)
        case .shellKind: [
            .init(key: "spiral", label: "A spiral", observations: [feature(.spiralShell)]),
            .init(key: "halves", label: "Two halves", observations: [feature(.hingedShell)]),
            .init(key: "ear", label: "Flat, like an ear, with a row of holes", observations: [feature(.earShell)]),
        ]
        case .skin: [
            .init(key: "smooth", label: "Smooth", observations: [feature(.bumpySkin, present: false)]),
            .init(key: "bumps", label: "Bumpy or spiky", observations: [feature(.bumpySkin)]),
        ]
        case .armedKind: [
            .init(key: "star", label: "A star", observations: [seen(.group("starfish"), "like a star")]),
            .init(key: "flower", label: "A flower, fixed to one place", observations: [seen(.group("sea anemone"), "like a flower")]),
            .init(key: "jelly", label: "A jellyfish", observations: [seen(.group("jellyfish"), "jellyfish")]),
            .init(key: "other", label: "An octopus or something else", observations: [seen(.group("starfish"), "like a star", present: false), seen(.group("sea anemone"), "like a flower", present: false), seen(.group("jellyfish"), "jellyfish", present: false)]),
        ]
        case .armCount: [
            .init(key: "five", label: "Five", observations: [feature(.fiveArms)]),
            .init(key: "many", label: "More than five", observations: [feature(.manyArms)]),
        ]
        case .armShape: [
            .init(key: "thin", label: "Long and thin", observations: [feature(.longArms)]),
            .init(key: "thick", label: "Short or thick", observations: [feature(.shortArms)]),
            .init(key: "cushion", label: "Hardly any, like a cushion", observations: [feature(.cushion)]),
        ]
        case .surface: [
            .init(key: "smooth", label: "Smooth", observations: [feature(.smoothSkin)]),
            .init(key: "knobs", label: "Bumps or knobs", observations: [feature(.bumpySkin)]),
            .init(key: "spines", label: "Spines", observations: [feature(.longSpines)]),
        ]
        case .tentacles: [
            .init(key: "long", label: "Long, like fingers or noodles", observations: [feature(.longTentacles)]),
            .init(key: "short", label: "Short", observations: [feature(.shortTentacles)]),
            .init(key: "carpet", label: "Very short, like a carpet", observations: [feature(.carpet)]),
            .init(key: "fluffy", label: "Fine and fluffy", observations: [feature(.feathery)]),
        ]
        case .tentacleTips: [
            .init(key: "bubble", label: "Swollen, like bubbles", observations: [feature(.bubbleTips)]),
            .init(key: "colored", label: "Another colour", observations: [seen(.color(anyColor, region: .arms, edge: true), "coloured tentacle tips")]),
            .init(key: "none", label: "Nothing special", observations: []),
        ]
        case .guests: [
            .init(key: "fish", label: "Fish", observations: [feature(.hostsFish)]),
            .init(key: "shrimp", label: "Shrimps or crabs", observations: [feature(.hostsShrimp)]),
            .init(key: "none", label: "Nothing I saw", observations: []),
        ]
        case .homeShell: [
            .init(key: "yes", label: "Yes", observations: [seen(.group("hermit crab"), "living in a snail's shell")]),
            .init(key: "no", label: "No", observations: [seen(.group("hermit crab"), "living in a snail's shell", present: false)]),
        ]
        case .clawSize: [
            .init(key: "one", label: "Yes", observations: [feature(.oneBigClaw)]),
            .init(key: "same", label: "No, about the same", observations: [feature(.oneBigClaw, present: false)]),
        ]
        case .hairy: yesNo(.hairy)
        case .headHorns: [
            .init(key: "yes", label: "Yes, like a snail's or a rabbit's ears", observations: [seen(.group("sea slug"), "soft horns on its head")]),
            .init(key: "no", label: "No", observations: []),
        ]
        case .hornColor: colors("horns") { .color($0, region: .rhinophores, edge: false) }
        case .backGrowth: [
            .init(key: "tuft", label: "One feathery tuft", observations: [feature(.gillPlume)]),
            .init(key: "fingers", label: "Lots of soft fingers", observations: [feature(.cerata)]),
            .init(key: "none", label: "Neither", observations: [feature(.gillPlume, present: false), feature(.cerata, present: false)]),
        ]
        case .edgeColor: colors("edge") { .color($0, region: .mantleEdge, edge: false) } + [.init(key: "none", label: "No, the same all over", observations: [])]
        case .slugShape: [
            .init(key: "broad", label: "Broad or oval", observations: [seen(.shape(.flat), "broad body")]),
            .init(key: "narrow", label: "Long and narrow", observations: [seen(.shape(.elongated), "long, narrow body")]),
        ]
        case .eyeStalks: yesNo(.stalkedEyes)
        case .clawKind: [
            .init(key: "clubs", label: "Rounded, like clubs or boxing gloves", observations: [feature(.clubs)]),
            .init(key: "spears", label: "Long and spiny, like spears", observations: [feature(.spears)]),
        ]
        case .tailSpots: [
            .init(key: "yes", label: "Yes", observations: [pattern(.spots, "spots on the tail", region: .tail)]),
            .init(key: "no", label: "No", observations: []),
        ]
        case .smallSize: [
            size("speck", "Smaller than a grain of rice", 0.2, 0.5, "under 5 mm", "under ¼ in"),
            size("grain", "About a grain of rice", 0.5, 1, "5–10 mm", "¼–⅜ in"),
            size("nail", "About a fingernail", 1, 2, "1–2 cm", "⅜–¾ in"),
            size("finger", "Up to half a finger", 2, 5, "2–5 cm", "¾–2 in"),
            size("palm", "Up to a finger", 5, 10, "5–10 cm", "2–4 in"),
            size("hand", "Up to my hand", 10, 20, "10–20 cm", "4–8 in"),
            size("big", "Longer than my hand", 20, 45, "over 20 cm", "over 8 in"),
        ]
        case .markings: [
            .init(key: "stripes", label: "Stripes or bars", observations: [pattern(.stripes, "stripes")]),
            .init(key: "spots", label: "Spots", observations: [pattern(.spots, "spots")]),
            .init(key: "patches", label: "Patches or blotches", observations: [pattern(.patches, "patches")]),
            .init(key: "plain", label: "No clear markings", observations: [pattern(.stripes, "stripes", present: false, certainty: plainCertainty), pattern(.spots, "spots", present: false, certainty: plainCertainty)]),
        ]
        case .stripeDirection: [
            .init(key: "vertical", label: "Up and down", observations: [pattern(.stripes, "vertical stripes", orientation: .vertical)]),
            .init(key: "horizontal", label: "Along the body", observations: [pattern(.stripes, "horizontal stripes", orientation: .horizontal)]),
            .init(key: "diagonal", label: "Slanted", observations: [pattern(.stripes, "diagonal stripes", orientation: .diagonal)]),
        ]
        case .stripeCount: [
            .init(key: "one", label: "One", observations: [pattern(.stripes, "one stripe", count: 1...1)]),
            .init(key: "few", label: "Two or three", observations: [pattern(.stripes, "two or three stripes", count: 2...3)]),
            .init(key: "several", label: "Four to six", observations: [pattern(.stripes, "four to six stripes", count: 4...6)]),
            .init(key: "many", label: "More than six", observations: [pattern(.stripes, "many stripes", count: 7...30)]),
        ]
        case .stripeColor: colors("stripes") { .pattern(.stripes, colors: [$0], region: nil, orientation: nil, count: nil) }
        case .spotCount: [
            .init(key: "one", label: "One", observations: [pattern(.spots, "one spot", count: 1...1)]),
            .init(key: "few", label: "A few", observations: [pattern(.spots, "a few spots", count: 2...6)]),
            .init(key: "many", label: "Lots, all over", observations: [pattern(.spots, "many spots", count: 7...100)]),
        ]
        case .spotColor: colors("spots") { .pattern(.spots, colors: [$0], region: nil, orientation: nil, count: nil) }
        case .spotPlace: [
            .init(key: "tail", label: "On or near the tail", observations: [pattern(.spots, "spots near the tail", region: .tailBase)]),
            .init(key: "head", label: "On the head", observations: [pattern(.spots, "spots on the head", region: .head)]),
            .init(key: "back", label: "On the back or back fin", observations: [pattern(.spots, "spots on the back", region: .back)]),
            .init(key: "side", label: "On its side", observations: [pattern(.spots, "spots on the side", region: .side)]),
        ]
        case .tailShape: [
            .init(key: "forked", label: "Forked", observations: [feature(.forkedTail, certainty: 0.7)]),
            .init(key: "rounded", label: "Rounded", observations: [feature(.roundedTail, certainty: 0.7)]),
            .init(key: "straight", label: "Straight across", observations: [feature(.squareTail, certainty: 0.7)]),
            .init(key: "pointed", label: "Pointed", observations: [feature(.pointedTail, certainty: 0.7)]),
        ]
        case .snout: [
            .init(key: "long", label: "Long and pointed", observations: [feature(.longSnout)]),
            .init(key: "tube", label: "Like a tube", observations: [feature(.tubeMouth)]),
            .init(key: "short", label: "Short or blunt", observations: [feature(.longSnout, present: false), feature(.tubeMouth, present: false)]),
        ]
        case .whiskers: yesNo(.barbels)
        case .spines: yesNo(.longSpines)
        case .head: [
            .init(key: "bump", label: "A bump on the forehead", observations: [feature(.humpHead)]),
            .init(key: "horns", label: "Horns", observations: [feature(.horns)]),
            .init(key: "tufts", label: "Small tufts or tentacles", observations: [feature(.headTufts)]),
            .init(key: "none", label: "None of these", observations: [feature(.humpHead, present: false), feature(.horns, present: false), feature(.headTufts, present: false)]),
        ]
        case .antennae: yesNo(.antennae)
        case .claws: yesNo(.claws)
        case .size: [
            size("tiny", "Shorter than my hand", 2, 15, "under 15 cm", "under 6 in"),
            size("small", "Hand to forearm length", 15, 45, "15–45 cm", "6–18 in"),
            size("medium", "Up to the length of my arm", 45, 90, "45–90 cm", "1½–3 ft"),
            size("large", "Longer than my arm", 90, 400, "over 90 cm", "over 3 ft"),
        ]
        case .place: [
            .init(key: "reef", label: "On the reef", observations: [seen(.habitat("reef"), "on the reef")]),
            .init(key: "sand", label: "On sand", observations: [seen(.habitat("sand"), "on sand")]),
            .init(key: "water", label: "In open water", observations: [seen(.habitat("open water"), "in open water")]),
            .init(key: "seagrass", label: "In seagrass", observations: [seen(.habitat("seagrass"), "in seagrass")]),
            .init(key: "mangrove", label: "Among mangroves", observations: [seen(.habitat("mangrove"), "among mangroves")]),
            .init(key: "anemone", label: "In an anemone", observations: [seen(.habitat("anemone"), "in an anemone")]),
        ]
        case .activity: [
            .init(key: "resting", label: "Resting on the bottom", observations: [seen(.behavior("resting"), "resting on the bottom")]),
            .init(key: "hiding", label: "Hiding in a hole or crack", observations: [seen(.behavior("hiding"), "hiding in a hole")]),
            .init(key: "buried", label: "Buried in the sand", observations: [seen(.behavior("burrowing"), "buried in the sand")]),
            .init(key: "hovering", label: "Hovering in one place", observations: [seen(.behavior("hovering"), "hovering")]),
            .init(key: "grazing", label: "Nibbling at the reef", observations: [seen(.behavior("grazing"), "nibbling at the reef")]),
            .init(key: "crawling", label: "Crawling or walking", observations: [seen(.behavior("crawling"), "crawling")]),
        ]
        case .company: [
            .init(key: "alone", label: "Alone", observations: [seen(.behavior("solitary"), "alone")]),
            .init(key: "pair", label: "With one other", observations: [seen(.behavior("pairs"), "in a pair")]),
            .init(key: "group", label: "In a group", observations: [seen(.behavior("schooling"), "in a group")]),
        ]
        case .depth: [
            .init(key: "shallow", label: "Shallow", metric: "under 10 m", imperial: "under 30 ft", observations: [seen(.depth(.init(lower: 0, upper: 10, basis: .word)), "shallow")]),
            .init(key: "middle", label: "Medium", metric: "10–25 m", imperial: "30–80 ft", observations: [seen(.depth(.init(lower: 10, upper: 25, basis: .word)), "at medium depth")]),
            .init(key: "deep", label: "Deep", metric: "over 25 m", imperial: "over 80 ft", observations: [seen(.depth(.init(lower: 25, upper: 45, basis: .word)), "deep")]),
        ]
        }
    }

    private static func size(_ key: String, _ label: String, _ lower: Double, _ upper: Double, _ metric: String, _ imperial: String) -> RefinementChoice {
        .init(key: key, label: label, metric: metric, imperial: imperial, observations: [seen(.size(.init(lower: lower, upper: upper, basis: .comparison)), label.lowercased())])
    }

    private static func width(_ key: String, _ label: String, _ lower: Double, _ upper: Double, _ metric: String, _ imperial: String) -> RefinementChoice {
        .init(key: key, label: label, metric: metric, imperial: imperial, observations: [seen(.size(.init(lower: lower, upper: upper, basis: .width)), "width: " + label.lowercased())])
    }
    private static func tips(_ part: String, _ region: BodyRegion) -> [RefinementChoice] {
        [.init(key: "dark", label: "Yes, black or dark", observations: [seen(.color(ColorDescription(.black), region: region, edge: true), "black \(part)")]),
         .init(key: "white", label: "Yes, white or pale", observations: [seen(.color(ColorDescription(.white), region: region, edge: true), "white \(part)")]),
         .init(key: "none", label: "No", observations: [])]
    }

    // MARK: What the diver has already said

    static let tailShapes: Set<AnatomyFeature> = [.forkedTail, .crescentTail, .roundedTail, .pointedTail, .squareTail]
    static let discShapes: Set<AnatomyFeature> = [.diamondDisc, .roundDisc, .wideDisc], secondDorsals: Set<AnatomyFeature> = [.equalDorsals, .smallSecondDorsal]
    static let tailLengths: Set<AnatomyFeature> = [.longTail, .whipTail, .shortTail], shellKinds: Set<AnatomyFeature> = [.spiralShell, .hingedShell, .earShell]
    static let armCounts: Set<AnatomyFeature> = [.fiveArms, .manyArms], armShapes: Set<AnatomyFeature> = [.longArms, .shortArms, .cushion], tentacleShapes: Set<AnatomyFeature> = [.longTentacles, .shortTentacles, .carpet, .feathery]

    /// Whether the question makes sense after what is known: the direction of stripes needs
    /// stripes, and an animal with no fins is not asked about them.
    func applies(to parsed: ParsedDescription) -> Bool {
        func has(_ test: (DiverObservation.Kind) -> Bool) -> Bool { parsed.observations.contains { $0.isPresent && test($0.kind) } }
        let isNotFish = has { if case .group(let id) = $0 { return MarineGroups.isFinless(id) }; return false }
        let isFish = has { if case .group(let id) = $0 { return !MarineGroups.isFinless(id) }; return false }
        let isSlug = has { if case .group(let id) = $0 { return MarineGroups.slugs.contains(id) }; return false }, isMantis = has { $0 == .group("mantis shrimp") }
        // What every one of them has, or none, isn't worth asking about.
        if isSlug, [.shape, .size, .antennae, .claws, .limbColor, .limbBands, .shellKind, .homeShell, .armedKind, .spotPlace].contains(self) { return false }
        if isMantis, [.shape, .size, .antennae, .claws, .homeShell, .armedKind, .shellKind].contains(self) { return false }
        switch self {
        case .hornColor, .backGrowth, .edgeColor, .slugShape: return isSlug
        case .clawKind, .tailSpots: return isMantis
        case .smallSize: return isSlug || isMantis
        // A shrimp or a small lobster may turn out to be one.
        case .eyeStalks: return has { if case .group(let id) = $0 { return ["shrimp", "lobster", "crustacean"].contains(id) }; return false }
        // Not a fish, nothing with legs, and no kind of animal named yet.
        case .headHorns: return isNotFish && !has { if case .group(let id) = $0 { return MarineGroups.byID[id]?.isBroad != true }; if case .feature(let feature) = $0 { return [.legs, .claws, .shell].contains(feature) }; return false }
        case .stripeDirection, .stripeCount, .stripeColor: return has { if case .pattern(.stripes, _, _, _, _) = $0 { return true }; return false }
        case .spotCount, .spotColor, .spotPlace:
            return has { if case .pattern(let kind, _, _, _, _) = $0 { return kind == .spots || kind == .eyespot }; return false }
        case .finColor, .finTips, .tailShape, .whiskers, .snout: return !isNotFish
        case .tailColor: return !isNotFish || isMantis
        // Only once the diver has said which kind of animal it was.
        case .discShape, .tailLength, .tailMarks, .width, .rough: return has { if case .group(let id) = $0 { return id == MarineGroups.sharkOrRay || MarineGroups.isDiscShaped(id) }; return false }
        case .backFins, .backFinTip, .tailEdge: return has { if case .group(let id) = $0 { return id == MarineGroups.sharkOrRay || MarineGroups.relation("shark", id) == .covers }; return false }
        case .limbBands: return isNotFish && !parsed.observations.contains { if case .feature(.legs) = $0.kind { return !$0.isPresent }; return false }
        case .seeThrough, .shellKind, .skin: return isNotFish
        // No fish has arms, so the diver needn't have said that it wasn't one.
        case .armedKind: return !isFish && has { if case .feature(.arms) = $0 { return true }; return false }
        // A crab, or something with legs, and not yet a kind of crab.
        case .homeShell: return has { if case .feature(.legs) = $0 { return true }; if case .feature(.claws) = $0 { return true }; if case .group(let id) = $0 { return ["crab", "crustacean"].contains(id) }; return false }
        case .armCount, .armShape, .surface: return has { $0 == .group("starfish") }
        case .tentacles, .tentacleTips, .guests: return has { $0 == .group("sea anemone") }
        case .clawSize, .hairy: return has { $0 == .group("hermit crab") }
        case .bodyPlan: return isNotFish
        case .antennae, .claws: return !isFish
        // Not before the diver has said it isn't a fish, and not of an animal without any.
        case .limbColor: return isNotFish && !parsed.observations.contains { if case .feature(.legs) = $0.kind { return !$0.isPresent }; return false }
        default: return true
        }
    }

    /// Whether an observation is an answer to this question.
    func covers(_ kind: DiverObservation.Kind) -> Bool {
        var probe = ParsedDescription()
        probe.observations = [DiverObservation(kind: kind)]
        switch (self, kind) {
        // "Black and white stripes" is about the markings first; its other parts are questions of their own.
        case (.markings, .pattern): return true
        case (_, .pattern), (.animal, .shape), (.bodyPlan, .group): return false
        default: return Self.described(in: probe).contains(self)
        }
    }

    /// What the description says that a diver could have misremembered, by question.
    static func correctable(in described: ParsedDescription) -> [(topic: RefinementTopic, phrase: String)] {
        let suiting = suiting(described, Set(allCases))
        return allCases.compactMap { topic in
            guard topic != .animal, topic != .bodyPlan, suiting.contains(topic) else { return nil }
            let words = described.observations.filter { !$0.phrase.isEmpty && topic.covers($0.kind) }.map { ($0.isPresent ? "" : "no ") + $0.phrase }
            var seen = Set<String>()
            return words.isEmpty ? nil : (topic, words.filter { seen.insert($0).inserted }.joined(separator: ", "))
        }
    }

    /// Topics the description covers, denies, or says the diver didn't see.
    static func described(in parsed: ParsedDescription) -> Set<RefinementTopic> {
        var topics = Set<RefinementTopic>()
        for item in parsed.observations {
            switch item.kind {
            case .group(let id):
                topics.insert(.animal); if MarineGroups.kindsWithOutline.contains(id) { topics.insert(.discShape) }
                if ["starfish", "sea anemone", "octopus", "squid", "cuttlefish", "jellyfish", "mantis shrimp"].contains(id) || MarineGroups.slugs.contains(id) { topics.insert(.armedKind) }
                if MarineGroups.byID[id]?.isBroad == false { topics.insert(.headHorns) }
                if id == "mantis shrimp" { topics.insert(.eyeStalks) }
                if MarineGroups.byID[id]?.isBroad == false, id != "crab", id != "crustacean" { topics.insert(.homeShell) }
                if MarineGroups.byID[id]?.isBroad == false { topics.formUnion([.bodyPlan]) }
            case .shape(let shape): topics.formUnion([.shape, .slugShape]); if shape == .serpentine { topics.insert(.animal) }
            case .color(_, let region, true) where [.fins, .dorsalFin, .pectoralFin, .pelvicFin, .analFin, .tail].contains(region):
                topics.insert(.finTips)
                if region == .dorsalFin { topics.insert(.backFinTip) } else if region == .tail { topics.insert(.tailEdge) }
            case .color(_, let region, let isEdge):
                switch region {
                case .body where !isEdge: topics.insert(.bodyColor)
                case .tail, .tailBase, .rear: topics.formUnion([.tailColor, .tailMarks])
                case .fins, .dorsalFin, .pectoralFin, .pelvicFin, .analFin: topics.insert(.finColor)
                case .head, .face, .front, .snout, .cheek: topics.insert(.headColor)
                case .legs, .claws: topics.insert(.limbColor)
                case .arms where isEdge: topics.insert(.tentacleTips)
                case .rhinophores where !isEdge: topics.insert(.hornColor)
                case .mantleEdge: topics.insert(.edgeColor)
                default: break
                }
            case .pattern(let kind, let colors, let region, let orientation, let count):
                // Bands on the tail or the legs say nothing about the body's markings.
                if item.isPresent, region != .tail || kind != .stripes, region != .legs { topics.insert(.markings) }
                if region == .tail { topics.insert(.tailMarks); if kind == .spots || kind == .eyespot { topics.insert(.tailSpots) } } else if region == .legs { topics.insert(.limbBands) }
                if kind == .stripes {
                    if orientation != nil || !item.isPresent { topics.insert(.stripeDirection) }
                    if count != nil || !item.isPresent { topics.insert(.stripeCount) }
                    if !colors.isEmpty || !item.isPresent { topics.insert(.stripeColor) }
                }
                if kind == .spots || kind == .eyespot {
                    if count != nil || !item.isPresent { topics.insert(.spotCount) }
                    if !colors.isEmpty || !item.isPresent { topics.insert(.spotColor) }
                    if region != nil || !item.isPresent { topics.insert(.spotPlace) }
                }
            case .feature(let feature):
                if tailShapes.contains(feature) { topics.insert(.tailShape) }
                if discShapes.contains(feature) { topics.insert(.discShape) }
                if tailLengths.contains(feature) { topics.insert(.tailLength) }
                if secondDorsals.contains(feature) { topics.insert(.backFins) }
                if shellKinds.contains(feature) { topics.formUnion([.shellKind, .bodyPlan]) }
                if armCounts.contains(feature) { topics.insert(.armCount) }
                if armShapes.contains(feature) { topics.insert(.armShape) }
                if tentacleShapes.contains(feature) { topics.insert(.tentacles) }
                switch feature {
                case .longSnout, .tubeMouth, .pointedHead, .bluntHead, .beak: topics.insert(.snout)
                case .barbels: topics.insert(.whiskers)
                case .longSpines: topics.formUnion([.spines, .surface])
                case .smoothSkin: topics.insert(.surface)
                case .bubbleTips: topics.insert(.tentacleTips)
                case .hostsFish, .hostsShrimp: topics.insert(.guests)
                case .borrowedShell: topics.formUnion([.homeShell, .bodyPlan])
                case .oneBigClaw: topics.formUnion([.clawSize, .claws])
                case .hairy: topics.insert(.hairy)
                case .gillPlume, .cerata: topics.insert(.backGrowth)
                case .clubs, .spears: topics.formUnion([.clawKind, .bodyPlan, .claws])
                case .stalkedEyes: topics.insert(.eyeStalks)
                case .horns, .humpHead, .headTufts, .hammerHead: topics.insert(.head)
                case .antennae: topics.formUnion([.antennae, .whiskers])
                case .claws: topics.formUnion([.claws, .bodyPlan])
                case .shell, .legs, .arms, .flippers, .stinger, .paddleLegs, .longLegs: topics.insert(.bodyPlan)
                case .longClaws: topics.formUnion([.claws, .bodyPlan])
                case .thorny: topics.insert(.rough)
                case .transparent: topics.insert(.seeThrough)
                case .bumpySkin: topics.formUnion([.skin, .surface])
                default: break
                }
            case .size(let range): topics.formUnion(range.basis == .width ? [.width, .size] : [.size, .width, .smallSize])
            case .depth: topics.insert(.depth)
            case .habitat(let place): if !["shallow", "deep", "lagoon"].contains(place) { topics.insert(.place) }
            case .behavior(let behavior): topics.insert(["schooling", "solitary", "pairs"].contains(behavior) ? .company : .activity)
            case .location: break
            }
        }
        // Both "no stripes" and "no spots" were said.
        if [PatternKind.stripes, .spots].allSatisfy({ wanted in parsed.observations.contains { if case .pattern(wanted, _, _, _, _) = $0.kind { return !$0.isPresent }; return false } }) { topics.insert(.markings) }
        for words in parsed.unobserved {
            if words.contains("tail") { topics.formUnion([.tailColor, .tailShape, .tailLength, .tailMarks, .tailEdge, .tailSpots]) }
            if words.contains("horn") || words.contains("antenna") { topics.formUnion([.hornColor, .headHorns]) }
            if words.contains("gill") || words.contains("back") { topics.insert(.backGrowth) }
            if words.contains("claw") || words.contains("arm") { topics.insert(.clawKind) }
            if words.contains("eye") { topics.insert(.eyeStalks) }
            if words.contains("edge") { topics.insert(.edgeColor) }
            if words.contains("fin") { topics.formUnion([.finColor, .finTips, .backFins, .backFinTip]) }
            if words.contains("head") || words.contains("face") { topics.formUnion([.headColor, .snout, .head, .whiskers]) }
            if words.contains("size") { topics.formUnion([.size, .width, .smallSize]) }
            if words.contains("colour") || words.contains("color") { topics.insert(.bodyColor) }
        }
        return topics
    }

    /// Without the questions about rays and sharks where the diver spoke of neither: a yellow tail
    /// is then no answer about the bands on a ray's.
    static func suiting(_ parsed: ParsedDescription, _ topics: Set<RefinementTopic>) -> Set<RefinementTopic> {
        let kinds = parsed.observations.compactMap { item -> String? in if item.isPresent, case .group(let id) = item.kind { return id }; return nil }
        func isAbout(_ animal: String) -> Bool { kinds.contains { $0 == MarineGroups.sharkOrRay || MarineGroups.relation(animal, $0) == .covers } }
        var topics = topics
        if !isAbout("ray") { topics.subtract([.discShape, .tailLength, .tailMarks, .width, .rough]) }
        for topic in topics { if let kinds = topic.isAbout, topic != .armedKind, topic != .homeShell, topic != .headHorns, topic != .eyeStalks, !kinds.contains(where: isAbout) { topics.remove(topic) } }
        if !isAbout("shark") { topics.subtract([.backFins, .backFinTip, .tailEdge]) }
        return topics
    }
}
