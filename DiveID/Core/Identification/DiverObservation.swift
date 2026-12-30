import Foundation

// The structured form of what a diver saw. The same types describe what a species record
// says, so both sides are read by one parser and compared like for like.

enum MarineColor: Int, CaseIterable, Codable, Sendable {
    case black, blue, brown, gray, green, olive, orange, red, silver, white, yellow, pink, purple
    var name: String { String(describing: self) }
}

struct ColorSet: OptionSet, Hashable, Codable, Sendable {
    let rawValue: UInt16
    init(rawValue: UInt16) { self.rawValue = rawValue }
    init(_ color: MarineColor) { rawValue = 1 << UInt16(color.rawValue) }
    init(names: some Sequence<String>) {
        self = names.reduce(into: ColorSet()) { set, name in
            if let color = MarineColor.allCases.first(where: { $0.name == name.lowercased() }) { set.insert(ColorSet(color)) }
        }
    }
    var colors: [MarineColor] { MarineColor.allCases.filter { contains(ColorSet($0)) } }
}

/// One colour as described. "Blue" is blue; "turquoise" could be blue or green; "dark" is
/// mostly black or brown. Each weight says how well a recorded colour would fit the words.
struct ColorDescription: Hashable, Codable, Sendable {
    let words: String
    /// Indexed by `MarineColor.rawValue`, 0...1.
    let weights: [Double]

    init(words: String, _ pairs: [MarineColor: Double]) {
        self.words = words
        weights = MarineColor.allCases.map { pairs[$0] ?? 0 }
    }
    init(_ color: MarineColor) { self.init(words: color.name, Self.near[color]!) }

    /// How well the best of `recorded` fits.
    func fit(_ recorded: ColorSet) -> Double {
        var best = 0.0
        for color in MarineColor.allCases where recorded.contains(ColorSet(color)) { best = max(best, weights[color.rawValue]) }
        return best
    }
    /// The colours that fit at full strength.
    var main: ColorSet { MarineColor.allCases.reduce(into: ColorSet()) { if weights[$1.rawValue] >= 0.75 { $0.insert(ColorSet($1)) } } }

    /// "Blue-green", "reddish brown": either may be how the record puts it.
    func merged(_ other: ColorDescription) -> ColorDescription {
        ColorDescription(words: words + " " + other.words,
                         Dictionary(uniqueKeysWithValues: MarineColor.allCases.map { ($0, max(weights[$0.rawValue], other.weights[$0.rawValue])) }))
    }

    /// Colours that people swap under water, or that records name differently. The catalogue's
    /// colour lists have no pink or purple: the source's are stored as red and blue.
    static let near: [MarineColor: [MarineColor: Double]] = [
        .black: [.black: 1, .brown: 0.4, .gray: 0.25, .blue: 0.15],
        .blue: [.blue: 1, .purple: 0.6, .green: 0.35, .gray: 0.15, .black: 0.1],
        .brown: [.brown: 1, .olive: 0.6, .red: 0.35, .orange: 0.25, .gray: 0.3, .black: 0.3, .yellow: 0.15],
        .gray: [.gray: 1, .silver: 0.7, .white: 0.35, .brown: 0.3, .black: 0.25, .olive: 0.25, .blue: 0.2],
        .green: [.green: 1, .olive: 0.7, .blue: 0.35, .yellow: 0.2, .brown: 0.1],
        .olive: [.olive: 1, .green: 0.7, .brown: 0.7, .gray: 0.3, .yellow: 0.2],
        .orange: [.orange: 1, .red: 0.5, .yellow: 0.45, .pink: 0.3, .brown: 0.25],
        .red: [.red: 1, .orange: 0.5, .pink: 0.55, .brown: 0.35, .purple: 0.2],
        .silver: [.silver: 1, .gray: 0.75, .white: 0.5, .blue: 0.15],
        .white: [.white: 1, .silver: 0.5, .gray: 0.35, .yellow: 0.1, .pink: 0.15],
        .yellow: [.yellow: 1, .orange: 0.4, .green: 0.15, .white: 0.1, .brown: 0.1, .olive: 0.2],
        .pink: [.pink: 1, .red: 0.85, .orange: 0.45, .purple: 0.4, .white: 0.3],
        .purple: [.purple: 1, .blue: 0.8, .pink: 0.5, .red: 0.45, .brown: 0.2, .black: 0.1],
    ]
}

enum BodyRegion: Int, CaseIterable, Codable, Sendable {
    case body, head, face, eye, mouth, snout, forehead, chin, cheek, gill, back, belly, side, front, rear
    case dorsalFin, pectoralFin, pelvicFin, analFin, fins, tail, tailBase
    /// Crustaceans', octopuses' and sea slugs' parts. `antennae` includes a sea slug's horns, and
    /// `arms` an octopus's or a jellyfish's tentacles.
    case claws, legs, antennae, arms, mantleEdge
    /// CC-007I. The middle of a sea star or of a sea anemone's upper side, and an anemone's stalk.
    case disc, column
    /// CC-007J. A sea slug's two horns, the tuft of gills on the back of some, and the finger-like growths on the
    /// back of others. Words for these are read this way only where a sea slug is described.
    case rhinophores, gillPlume, cerata

    /// The part's plain name.
    var name: String {
        switch self {
        case .dorsalFin: "back fin"
        case .pectoralFin: "side fins"
        case .pelvicFin: "belly fins"
        case .analFin: "rear underside fin"
        case .tailBase: "tail base"
        case .rear: "rear half"
        case .front: "front half"
        case .antennae: "feelers"
        case .mantleEdge: "edge of the mantle"
        case .disc: "middle"
        case .column: "stalk"
        case .rhinophores: "horns"
        case .gillPlume: "feathery gills"
        case .cerata: "finger-like growths"
        default: String(describing: self)
        }
    }

    /// How far a statement about `other` can stand for one about this part.
    func overlap(_ other: BodyRegion) -> Double {
        if self == other { return 1 }
        for group in Self.related where group.contains(self) && group.contains(other) { return 0.6 }
        return 0
    }
    private static let related: [Set<BodyRegion>] = [
        [.head, .face, .forehead, .cheek, .snout, .chin, .mouth], [.face, .eye, .cheek, .head], [.gill, .cheek, .side, .front],
        [.fins, .dorsalFin, .pectoralFin, .pelvicFin, .analFin], [.back, .dorsalFin], [.belly, .pelvicFin, .analFin],
        [.tail, .tailBase, .rear], [.front, .head], [.body, .side, .back], [.claws, .legs], [.body, .column],
        [.rhinophores, .antennae], [.rhinophores, .head], [.gillPlume, .gill], [.cerata, .back], [.cerata, .arms],
    ]
}

enum PatternKind: Int, CaseIterable, Codable, Sendable {
    /// `marks` is a diver's "markings" or "bits": some pattern, unspecified.
    case stripes, spots, eyespot, patches, saddles, net, marks
    var name: String {
        switch self {
        case .stripes: "stripes or bars"
        case .net: "a net-like pattern"
        case .eyespot: "eye-like spot"
        case .marks: "markings"
        default: String(describing: self)
        }
    }
    /// How well a recorded pattern explains a described one.
    func fit(_ recorded: PatternKind) -> Double {
        if self == recorded { return 1 }
        switch (self, recorded) {
        case (.spots, .eyespot), (.eyespot, .spots): return 0.8
        case (.patches, .spots), (.patches, .saddles), (.saddles, .patches): return 0.5
        case (.spots, .patches), (.net, .spots), (.net, .patches), (.saddles, .stripes): return 0.4
        case (.stripes, .saddles): return 0.35
        case (.net, .stripes): return 0.3
        case (.marks, _): return 0.7
        default: return 0
        }
    }
}

enum PatternOrientation: String, Codable, Sendable { case vertical, horizontal, diagonal, ring }

enum ShapeClass: Int, CaseIterable, Codable, Sendable {
    case serpentine, elongated, torpedo, compressed, round, flat, boxy, leaflike, lumpy
    var name: String {
        switch self {
        case .serpentine: "snake-like body"
        case .elongated: "long, slender body"
        case .torpedo: "torpedo-shaped body"
        case .compressed: "tall, thin body"
        case .round: "round body"
        case .flat: "flat body"
        case .boxy: "box-shaped body"
        case .leaflike: "leaf-like body"
        case .lumpy: "lumpy, rock-like body"
        }
    }
    func fit(_ recorded: ShapeClass) -> Double {
        if self == recorded { return 1 }
        switch (self, recorded) {
        case (.elongated, .serpentine): return 0.85
        case (.serpentine, .elongated): return 0.45
        case (.elongated, .torpedo): return 0.35
        case (.torpedo, .elongated): return 0.6
        case (.compressed, .round), (.round, .compressed): return 0.7
        case (.flat, .compressed): return 0.55
        case (.flat, .round), (.round, .flat): return 0.4
        case (.boxy, .round): return 0.3
        case (.leaflike, .compressed), (.lumpy, .round): return 0.3
        default: return 0
        }
    }
}

/// Anatomy a diver can describe without its technical name.
enum AnatomyFeature: Int, CaseIterable, Codable, Sendable {
    case beak, longSnout, tubeMouth, barbels, longSpines, tallDorsal, streamer, forkedTail, crescentTail, roundedTail, pointedTail
    case squareTail, longTail, whipTail, tailSpine, cheekSpine, upturnedMouth, projectingJaw, bigTeeth, shell, flippers, humpHead
    case bluntHead, horns, headTufts, wings, claws, antennae, arms, bigEyes, thickLips, inflates, ridges, hammerHead, saw, smallMouth
    case eyesOneSide, bigMouth, fanFins, sucker, legs, pointedHead, stinger, frill
    // CC-007E. New ones go at the end: a raw value is a position in a set. The set holds 128.
    case diamondDisc, roundDisc, wideDisc, shortTail, tailFlap, projectingHead, thorny, equalDorsals, smallSecondDorsal, transparent, decorated
    case paddleLegs, longLegs, longClaws, stalkedEyes, spiralShell, hingedShell, earShell, bumpySkin
    // CC-007I. Sea stars: how many arms and what they are like.
    case fiveArms, manyArms, longArms, shortArms, cushion, smoothSkin
    // Sea anemones: their tentacles, and who lives in them.
    case longTentacles, shortTentacles, bubbleTips, carpet, feathery, hostsFish, hostsShrimp
    // Hermit crabs.
    case borrowedShell, oneBigClaw, hairy, carriesAnemone
    // CC-007J. Sea slugs: what they have on their backs. Mantis shrimps: what they strike with.
    case gillPlume, cerata, clubs, spears

    var name: String {
        switch self {
        case .beak: "beak-like mouth"
        case .longSnout: "long snout"
        case .tubeMouth: "tube-like mouth"
        case .barbels: "whiskers"
        case .longSpines: "long spines"
        case .tallDorsal: "tall back fin"
        case .streamer: "long trailing fin"
        case .forkedTail: "forked tail"
        case .crescentTail: "crescent tail"
        case .roundedTail: "rounded tail"
        case .pointedTail: "pointed tail"
        case .squareTail: "square-ended tail"
        case .longTail: "long tail"
        case .whipTail: "whip-like tail"
        case .tailSpine: "sharp spine by the tail"
        case .cheekSpine: "spine on the cheek"
        case .upturnedMouth: "upturned mouth"
        case .projectingJaw: "jutting lower jaw"
        case .bigTeeth: "obvious teeth"
        case .shell: "shell"
        case .flippers: "flippers"
        case .humpHead: "hump on the head"
        case .bluntHead: "blunt head"
        case .horns: "horns"
        case .headTufts: "tufts or tentacles on the head"
        case .wings: "wing-like fins"
        case .claws: "claws"
        case .antennae: "long antennae"
        case .arms: "arms or tentacles"
        case .bigEyes: "large eyes"
        case .thickLips: "thick lips"
        case .inflates: "puffs up"
        case .ridges: "ridges along the back"
        case .diamondDisc: "diamond-shaped body"
        case .roundDisc: "round body"
        case .wideDisc: "very wide body"
        case .shortTail: "short tail"
        case .tailFlap: "flap of skin on the tail"
        case .projectingHead: "head that sticks out in front"
        case .thorny: "thorns on the back"
        case .equalDorsals: "two back fins the same size"
        case .smallSecondDorsal: "small second back fin"
        case .transparent: "see-through body"
        case .decorated: "covered in seaweed or sponge"
        case .paddleLegs: "back legs like paddles"
        case .longLegs: "long, thin legs"
        case .longClaws: "long, thin claws"
        case .stalkedEyes: "eyes on stalks"
        case .spiralShell: "spiral shell"
        case .hingedShell: "shell in two halves"
        case .earShell: "ear-shaped shell"
        case .bumpySkin: "bumpy skin"
        case .fiveArms: "five arms"
        case .manyArms: "more than five arms"
        case .longArms: "long, thin arms"
        case .shortArms: "short, thick arms"
        case .cushion: "hardly any arms"
        case .smoothSkin: "smooth skin"
        case .longTentacles: "long tentacles"
        case .shortTentacles: "short tentacles"
        case .bubbleTips: "tentacles with swollen tips"
        case .carpet: "wide and flat, like a carpet"
        case .feathery: "feathery top"
        case .hostsFish: "fish living in it"
        case .hostsShrimp: "shrimps or crabs living in it"
        case .borrowedShell: "lives in a borrowed shell"
        case .oneBigClaw: "one claw much larger"
        case .hairy: "hairy legs or claws"
        case .carriesAnemone: "sea anemones on its shell"
        case .gillPlume: "feathery tuft on its back"
        case .cerata: "finger-like growths on its back"
        case .clubs: "front arms like clubs"
        case .spears: "front arms like spears"
        case .hammerHead: "hammer-shaped head"
        case .saw: "saw-like snout"
        case .smallMouth: "small mouth"
        case .eyesOneSide: "both eyes on one side"
        case .bigMouth: "wide mouth"
        case .fanFins: "large fan-like fins"
        case .sucker: "clings to other animals"
        case .legs: "legs or leg-like fins"
        case .pointedHead: "pointed head"
        case .stinger: "stinging tentacles"
        case .frill: "frilly edge around the body"
        }
    }
}

/// A set of features in two words. Every species is compared with every clue, so this stays as
/// cheap as the single word it was until there were more than 64 (CC-007I).
struct FeatureSet: SetAlgebra, Hashable, Sendable {
    private var low: UInt64 = 0, high: UInt64 = 0

    init() {}
    private init(low: UInt64, high: UInt64) { self.low = low; self.high = high }
    init(_ feature: AnatomyFeature) {
        if feature.rawValue < 64 { low = 1 << UInt64(feature.rawValue) } else { high = 1 << UInt64(feature.rawValue - 64) }
    }
    init(_ features: [AnatomyFeature]) { for feature in features { formUnion(FeatureSet(feature)) } }
    init(arrayLiteral elements: FeatureSet...) { for element in elements { formUnion(element) } }

    var isEmpty: Bool { low | high == 0 }
    /// All of `other`, as an option set takes it.
    func contains(_ other: FeatureSet) -> Bool { low & other.low == other.low && high & other.high == other.high }
    func isDisjoint(with other: FeatureSet) -> Bool { low & other.low | high & other.high == 0 }
    func union(_ other: FeatureSet) -> FeatureSet { FeatureSet(low: low | other.low, high: high | other.high) }
    func intersection(_ other: FeatureSet) -> FeatureSet { FeatureSet(low: low & other.low, high: high & other.high) }
    func symmetricDifference(_ other: FeatureSet) -> FeatureSet { FeatureSet(low: low ^ other.low, high: high ^ other.high) }
    mutating func formUnion(_ other: FeatureSet) { self = union(other) }
    mutating func formIntersection(_ other: FeatureSet) { self = intersection(other) }
    mutating func formSymmetricDifference(_ other: FeatureSet) { self = symmetricDifference(other) }
    @discardableResult
    mutating func insert(_ new: FeatureSet) -> (inserted: Bool, memberAfterInsert: FeatureSet) {
        let known = contains(new)
        formUnion(new)
        return (!known, new)
    }
    @discardableResult
    mutating func remove(_ member: FeatureSet) -> FeatureSet? {
        let known = intersection(member)
        self = FeatureSet(low: low & ~member.low, high: high & ~member.high)
        return known.isEmpty ? nil : known
    }
    @discardableResult
    mutating func update(with new: FeatureSet) -> FeatureSet? {
        let known = intersection(new)
        formUnion(new)
        return known.isEmpty ? nil : known
    }
}

/// A range of centimetres or metres; how it was given decides how much it is trusted.
struct MeasuredRange: Hashable, Codable, Sendable {
    /// `width` is a ray's, from wing tip to wing tip; the others are lengths, or don't say.
    enum Basis: String, Codable, Sendable { case measured, comparison, word, width }
    let lower: Double
    let upper: Double
    let basis: Basis
    var middle: Double { (lower * upper).squareRoot() }
}

struct DiverObservation: Hashable, Codable, Sendable {
    enum Kind: Hashable, Codable, Sendable {
        case color(ColorDescription, region: BodyRegion, edge: Bool)
        case pattern(PatternKind, colors: [ColorDescription], region: BodyRegion?, orientation: PatternOrientation?, count: ClosedRange<Int>?)
        case shape(ShapeClass)
        case feature(AnatomyFeature)
        /// A `MarineGroup` id.
        case group(String)
        case habitat(String)
        case behavior(String)
        case size(MeasuredRange)
        case depth(MeasuredRange)
        case location(Set<String>)
    }
    var kind: Kind
    /// False for "no stripes", "it wasn't a shark".
    var isPresent = true
    /// 1 when stated, lower for "maybe", "sort of", "I think".
    var certainty = 1.0
    /// The diver's own words this came from.
    var phrase = ""
    /// How much of the part, or of the whole animal, a colour covered, where the diver said.
    var extent = ColorExtent.unspecified
}

extension DiverObservation {
    /// Observations stored before `extent` existed don't have it.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(kind: try values.decode(Kind.self, forKey: .kind), isPresent: try values.decodeIfPresent(Bool.self, forKey: .isPresent) ?? true,
                  certainty: try values.decodeIfPresent(Double.self, forKey: .certainty) ?? 1, phrase: try values.decodeIfPresent(String.self, forKey: .phrase) ?? "",
                  extent: try values.decodeIfPresent(ColorExtent.self, forKey: .extent) ?? .unspecified)
    }
}

/// How much of it a colour covers. Never a number: neither divers nor sources measure it.
enum ColorExtent: String, Codable, Sendable {
    case unspecified
    /// "Mostly", "mainly": other colours are there too.
    case most
    /// "Completely", "all over", "plain".
    case whole

    var rank: Int { switch self { case .unspecified: 0; case .most: 1; case .whole: 2 } }
}

/// Everything read from one description.
struct ParsedDescription: Sendable, Codable, Equatable {
    var original = ""
    var normalized = ""
    var observations: [DiverObservation] = []
    /// What the diver said they could not see or remember. Never evidence.
    var unobserved: [String] = []
    /// Words corrected to a known term, as "written → read as".
    var corrections: [String] = []
    /// Words no rule used, which may still be part of a species' name.
    var unusedWords: [String] = []
    /// Normalized words, for matching species names.
    var words: [String] = []
    /// Positions in `words` under a negation, or naming something other than the animal.
    var excludedWords: Set<Int> = []
    var lifeStages: Set<SpeciesLifeStage> = []
    /// Animals named as the subject that no catalogue record belongs to are found through this.
    var subjectGroups: [String] = []
    /// Where a later answer differs from the description. Empty for a description alone.
    var conflicts: [ObservationConflict] = []
    /// What later answers said, and which described words they took back. The description's
    /// own text stays as it is; only the comparison with the records' wording uses these.
    var laterPhrases: [String] = []
    var withdrawnWords: Set<String> = []

    /// The words to look for in the records' own wording.
    var wordingQuery: String {
        guard !laterPhrases.isEmpty || !withdrawnWords.isEmpty else { return normalized }
        return (normalized.split(separator: " ").map(String.init).filter { !withdrawnWords.contains($0) } + laterPhrases).joined(separator: " ")
    }
}
