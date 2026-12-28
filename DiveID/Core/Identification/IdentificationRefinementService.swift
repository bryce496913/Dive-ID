import Foundation

/// How a diver answers. "Something else" says the answers offered are wrong; "Not sure" says
/// nothing at all, and is never evidence.
enum RefinementAnswer: Hashable, Codable, Sendable { case option(String), somethingElse, notSure }

/// A follow-up question, chosen for the species that still fit.
struct RefinementQuestion: Hashable, Sendable, Identifiable {
    let topic: RefinementTopic
    /// The choices offered, in the topic's own order: the order never hints at an answer.
    let offered: [String]
    let offersSomethingElse: Bool
    /// How much an answer is expected to tell, in bits, after what divers notice and remember.
    var value = 0.0
    /// Share of the species that still fit, by weight, whose records say anything about it.
    var known = 1.0
    /// Choices already turned down with "Something else"; empty on the first page.
    var declined: [String] = []

    var id: String { declined.isEmpty ? topic.rawValue : topic.rawValue + "-more" }
    var prompt: String { topic.question }
    var choices: [RefinementChoice] { offered.compactMap(topic.choice) }

    /// The topic's other choices, for a diver who tapped "Something else": "yellow" says far
    /// more than "not black, blue, brown or grey". Nil when all of them were offered.
    var more: RefinementQuestion? {
        let rest = topic.choices.map(\.key).filter { !offered.contains($0) && !declined.contains($0) }
        guard declined.isEmpty, !rest.isEmpty else { return nil }
        return RefinementQuestion(topic: topic, offered: rest, offersSomethingElse: offersSomethingElse, value: value, known: known, declined: offered)
    }
}

/// Why no question is being asked.
enum RefinementStop: String, Codable, Sendable {
    /// The description names a species.
    case named
    /// The animal isn't one the catalogue has.
    case outsideCatalogue
    /// One species is clearly ahead. More questions are possible, and optional.
    case distinctive
    /// The species that still fit don't differ in anything a diver could tell.
    case noUsefulQuestion
    /// They may differ, and their records don't say.
    case notRecorded
    // The diver's side, decided by `GuidedIdentificationSession`.
    case limitReached, repeatedNotSure, dismissed
}

/// What to ask next, for one search.
struct RefinementGuidance: Sendable {
    /// The most useful question, even when `stop` advises against asking it.
    var question: RefinementQuestion? = nil
    var stop: RefinementStop? = nil
    /// Every question that was worth asking, best first, for diagnostics.
    var ranked: [RefinementQuestion] = []
    /// Answers kept and not used, because what they were about has changed.
    var setAside: Set<RefinementTopic> = []
    /// What the description itself says, so it can be corrected.
    var described = ParsedDescription()
    /// Species that still fit, by weight: 1 when one is certain, thousands after "fish".
    var plausible = 0.0
}

/// Chooses the question that is expected to narrow the species down the most.
///
/// Each species still in the running is weighted by its evidence. For each topic its record
/// gives the chance of each answer; a record that is silent gives none, so it neither gains
/// nor loses. The question's worth is the expected drop in uncertainty (information gain),
/// times how well divers notice and remember the thing, times how much it says about the
/// species. Docs/IDENTIFICATION_ENGINE.md#follow-up-questions gives the formula.
struct IdentificationRefinementService: Sendable {
    /// Evidence this far apart makes one species e times likelier than another. Softer than the
    /// evidence itself, which treats clues as independent when they partly aren't.
    var temperature = 1.5
    /// Species compared when some already fit: a question should tell these apart, not split
    /// the thousands far behind them.
    var considered = 40
    /// How much a likely "Something else" counts against a question: it takes a second tap.
    var openEndedCost = 0.25
    /// Below this many bits a question isn't worth a diver's time.
    var minimumValue = 0.09
    /// Records of at least this share must say something about the topic.
    var minimumKnown = 0.4
    /// For traits records mention only when they are there: the least share that must have one,
    /// so nobody is asked about something almost none of them have.
    var minimumKnownPresence = 0.06
    var mostChoices = 4

    func guidance(for trace: EvidenceIdentificationEngine.Trace, index: SpeciesProfileIndex, settled: Set<RefinementTopic> = [], setAside: Set<RefinementTopic> = []) -> RefinementGuidance {
        var result = RefinementGuidance(setAside: setAside)
        if trace.isNamed { result.stop = .named; return result }
        guard !trace.compared.isEmpty else { result.stop = .outsideCatalogue; return result }
        // "Not a fish" lowers thousands of fishes without excluding them. Together they would
        // still outweigh the rest here, and the next question would be about fishes.
        let kinds = [MarineGroups.sharkOrRay, MarineGroups.notFish].filter { kind in trace.parsed.observations.contains { $0.isPresent && $0.kind == .group(kind) } }
        let suited = kinds.isEmpty ? trace.compared : trace.compared.filter { item in kinds.allSatisfy(index.profiles[item.index].groups.contains) }
        let compared = suited.isEmpty ? trace.compared : suited, isNarrowed = !trace.result.candidates.isEmpty
        let candidates = Self.weights(isNarrowed ? Array(compared.prefix(considered)) : compared, temperature: temperature)
        result.plausible = 1 / candidates.reduce(0) { $0 + $1.weight * $1.weight }

        let asked = settled.union(RefinementTopic.described(in: trace.parsed)).subtracting(setAside)
        var isUnrecorded = false
        for topic in RefinementTopic.allCases where !asked.contains(topic) && !setAside.contains(topic) && topic.applies(to: trace.parsed) {
            switch evaluate(topic, candidates, index) {
            case .question(let question): result.ranked.append(question)
            case .notRecorded: isUnrecorded = true
            case .noDifference: break
            }
        }
        result.ranked.sort { $0.value == $1.value ? $0.topic.rawValue < $1.topic.rawValue : $0.value > $1.value }
        result.question = result.ranked.first
        if result.question == nil { result.stop = isUnrecorded ? .notRecorded : .noUsefulQuestion }
        else if Self.isDistinctive(trace.result.candidates) { result.stop = .distinctive }
        return result
    }

    /// One species well ahead of the next, by the same confidence the results show.
    static func isDistinctive(_ candidates: [DescriptionSearchCandidate]) -> Bool {
        guard let first = candidates.first else { return false }
        return first.score >= 0.85 || first.score >= 0.65 && first.orderingScore - (candidates.dropFirst().first?.orderingScore ?? 0) >= 1.8
    }

    /// The chance of each species, from its evidence. Those far behind are left out.
    static func weights(_ compared: [SpeciesEvidence], temperature: Double) -> [(index: Int, weight: Double)] {
        guard let best = compared.first?.total else { return [] }
        let kept = compared.prefix { best - $0.total < temperature * 6 }.map { ($0.index, exp(($0.total - best) / temperature)) }
        let sum = kept.reduce(0) { $0 + $1.1 }
        return kept.map { ($0.0, $0.1 / sum) }
    }

    // MARK: One question

    enum Evaluation { case question(RefinementQuestion), notRecorded, noDifference }

    func evaluate(_ topic: RefinementTopic, _ candidates: [(index: Int, weight: Double)], _ index: SpeciesProfileIndex) -> Evaluation {
        let count = topic.choices.count
        var readings: [(weight: Double, reading: TopicReading)] = []
        readings.reserveCapacity(candidates.count)
        var known = 0.0, suited = 0.0, recorded = 0.0, marginal = SIMD16<Double>.zero
        for (position, weight) in candidates {
            let reading = TopicReading(topic, index.profiles[position])
            if reading.isSuited { suited += weight }
            if reading.trust > 0 { known += weight; marginal += reading.shares * weight }
            if reading.trust >= 0.5 { recorded += weight }
            readings.append((weight, reading))
        }
        // Not about fins when some of the animals have none.
        guard suited >= 0.8 else { return .noDifference }
        let isPresence = topic.isPresence
        guard known >= minimumKnown, !isPresence || recorded >= minimumKnownPresence else { return .notRecorded }
        marginal /= known

        // The choices that the species still in the running make likely, in the topic's order.
        let offered: [Int]
        if topic.showsEveryChoice { offered = Array(0..<count) }
        else {
            offered = (0..<count).filter { marginal[$0] >= 0.04 }.sorted { marginal[$0] == marginal[$1] ? $0 < $1 : marginal[$0] > marginal[$1] }.prefix(mostChoices).sorted()
            guard offered.count > 1 else { return .noDifference }
        }

        // Chance of each answer from each species, then the expected drop in uncertainty.
        // "Something else" leads to the choices left out, so those count as answers too.
        let slots = topic.showsEveryChoice ? offered : offered + (0..<count).filter { !offered.contains($0) }
        let rest = slots.count, answers = topic.isExhaustive ? rest : rest + 1
        let floor = 1 / Double(answers)
        func chances(_ reading: TopicReading) -> [Double] {
            var values = [Double](repeating: 0, count: answers)
            var other = 1.0
            for (slot, choice) in slots.enumerated() { values[slot] = reading.shares[choice]; other -= reading.shares[choice] }
            if answers > rest { values[rest] = max(0, other) }
            // Divers and records are both wrong sometimes.
            return values.map { $0 * reading.trust * 0.88 + (1 - reading.trust * 0.88) * floor }
        }
        var before = 0.0, after = [Double](repeating: 0, count: answers), totals = [Double](repeating: 0, count: answers)
        for (weight, reading) in readings where weight > 0 && reading.trust > 0 {
            before -= weight * log2(weight)
            for (slot, chance) in chances(reading).enumerated() where chance > 0 {
                let joint = weight * chance
                totals[slot] += joint; after[slot] -= joint * log2(joint)
            }
        }
        // Among the species whose records say something: H(S) − Σ P(a) H(S | a).
        let entropyBefore = before + known * log2(known)
        let entropyAfter = zip(after, totals).reduce(0) { $0 + $1.0 + ($1.1 > 0 ? $1.1 * log2($1.1) : 0) }
        let gain = max(0, entropyBefore - entropyAfter)
        let other = totals.dropFirst(offered.count).reduce(0, +) / known
        let value = gain * topic.memorability * topic.diagnosticValue * (1 - openEndedCost * other)
        guard value >= minimumValue else { return known < 0.7 && !isPresence ? .notRecorded : .noDifference }
        return .question(RefinementQuestion(topic: topic, offered: offered.map { topic.choices[$0].key }, offersSomethingElse: !topic.isExhaustive || offered.count < count, value: value, known: isPresence ? recorded : known))
    }
}

/// What one species' record says about a topic.
struct TopicReading {
    /// The chance of each choice, by its position in the topic's list; sums to 1 when known.
    var shares = SIMD16<Double>.zero
    /// 0 when the record says nothing.
    var trust = 0.0
    /// False when the question makes no sense for the animal.
    var isSuited = true

    init(_ topic: RefinementTopic, _ profile: SpeciesIdentificationProfile) {
        let look = profile.appearances[0]
        let finless = profile.groups.contains(MarineGroups.notFish), hasFins = !finless && !profile.groups.contains("eel") && !profile.groups.contains("ray")
        switch topic {
        case .animal:
            let choice = finless ? 3 : profile.groups.contains(MarineGroups.sharkOrRay) ? 1 : profile.groups.contains("eel") ? 2 : 0
            set([choice], 1)
        case .bodyPlan:
            isSuited = finless
            let all = profile.features.union(profile.groupFeatures)
            let found = [all.isDisjoint(with: FeatureSet([.legs, .claws])) ? nil : 0, all.contains(FeatureSet(.shell)) ? 1 : nil, all.contains(FeatureSet(.arms)) ? 2 : nil].compactMap { $0 }
            // A group without any of them has none: a worm, a sea cucumber.
            if finless { set(found.isEmpty ? [3] : found, 0.9) }
        case .shape:
            let shapes = profile.shapes.isEmpty ? profile.groupShapes : profile.shapes
            set(shapes.map(Self.shape), profile.shapes.isEmpty ? 0.6 : 0.85)
        case .bodyColor:
            if !look.bodyColors.isEmpty { set(Self.palette(look.bodyColors), 0.95) }
            else if !look.nameColors.isEmpty { set(Self.palette(look.nameColors), 0.8) }
            // A list of every colour somewhere on the animal says less the longer it is.
            else if look.hasColors { set(Self.palette(look.colors), 0.75) }
        case .tailColor: isSuited = !finless; set(Self.palette(Self.region([.tail], look)), 0.95)
        case .finColor: isSuited = hasFins; set(Self.palette(Self.region([.fins, .dorsalFin, .pectoralFin], look)), 0.8)
        case .headColor: isSuited = !finless; set(Self.palette(Self.region([.head, .face], look)), 0.9)
        case .limbColor:
            isSuited = finless && !profile.features.union(profile.groupFeatures).isDisjoint(with: FeatureSet([.legs, .claws]))
            set(Self.palette(Self.region([.legs, .claws], look)), 0.9)
        case .markings:
            var found: [Int] = []
            for pattern in look.patterns {
                switch pattern.kind { case .stripes: found.append(0); case .spots, .eyespot: found.append(1); case .patches, .saddles, .net: found.append(2); case .marks: break }
            }
            set(Array(Set(found)), 0.8)
        case .stripeDirection:
            set(look.patterns.filter { $0.kind == .stripes }.compactMap { switch $0.orientation { case .vertical: 0; case .horizontal: 1; case .diagonal: 2; default: nil } }, 0.95)
        case .stripeCount: set(Self.counts(.stripes, look, [1...1, 2...3, 4...6, 7...1000]), 0.85)
        case .stripeColor: set(Self.palette(Self.patternColors(.stripes, look)), 0.9)
        case .spotCount: set(Self.counts(.spots, look, [1...1, 2...6, 7...1000]), 0.85)
        case .spotColor: set(Self.palette(Self.patternColors(.spots, look)), 0.9)
        case .spotPlace:
            set(look.patterns.filter { $0.kind == .spots || $0.kind == .eyespot }.compactMap { pattern -> Int? in
                switch pattern.region {
                case .tail, .tailBase, .rear: 0
                case .head, .face, .eye, .cheek, .gill, .snout, .forehead, .chin, .mouth: 1
                case .back, .dorsalFin: 2
                case .side, .body, .belly: 3
                default: nil
                }
            }, 0.85)
        case .tailShape:
            isSuited = hasFins
            guard profile.knowsTailShape else { return }
            let all = profile.features
            // A slightly curved edge ("emarginate") looks forked to some and straight to others.
            if all.contains(FeatureSet(.forkedTail)) { set([0], 0.95) } else if all.contains(FeatureSet(.crescentTail)) { set([0, 2], 0.8) }
            else if all.contains(FeatureSet(.roundedTail)) { set([1], 0.95) } else if all.contains(FeatureSet(.squareTail)) { set([2], 0.85) }
            else if all.contains(FeatureSet(.pointedTail)) { set([3], 0.95) }
        case .snout:
            isSuited = !finless
            presence(profile, [(.longSnout, 0), (.tubeMouth, 1)], otherwise: 2)
        case .whiskers: isSuited = !finless; presence(profile, [(.barbels, 0)], otherwise: 1)
        case .spines: presence(profile, [(.longSpines, 0)], otherwise: 1)
        case .head: isSuited = !finless; presence(profile, [(.humpHead, 0), (.horns, 1), (.headTufts, 2)], otherwise: 3)
        case .antennae: isSuited = finless; presence(profile, [(.antennae, 0)], otherwise: 1)
        case .claws: isSuited = finless; presence(profile, [(.claws, 0)], otherwise: 1)
        case .size:
            guard let maximum = profile.maximumSize, !profile.sizeIsWidth else { return }
            for (slot, choice) in topic.choices.enumerated() {
                if case .size(let range) = choice.observations[0].kind { shares[slot] = max(0, SpeciesEvidenceRanker.sizeProbability(range, logMaximum: log(maximum))) }
            }
            let sum = shares.sum()
            guard sum > 0 else { return }
            shares /= sum; trust = 0.9
        case .place:
            let places = ["reef": 0, "sand": 1, "open water": 2, "seagrass": 3, "mangrove": 4, "anemone": 5]
            let own = profile.habitats.compactMap { places[$0] }
            set(own.isEmpty ? profile.groupHabitats.compactMap { places[$0] } : own, own.isEmpty ? 0.5 : 0.7)
        case .activity:
            let known = ["resting": 0, "perching": 0, "hiding": 1, "burrowing": 2, "hovering": 3, "grazing": 4, "crawling": 5]
            set(Array(Set(profile.behaviors.union(profile.groupBehaviors).compactMap { known[$0] })), 0.6)
        case .company:
            let known = ["solitary": 0, "pairs": 1, "schooling": 2], own = profile.behaviors.compactMap { known[$0] }
            set(own.isEmpty ? profile.groupBehaviors.compactMap { known[$0] } : own, own.isEmpty ? 0.5 : 0.75)
        case .depth:
            guard let depth = profile.depth else { return }
            let bands = [0.0...10, 10...25, 25...45]
            for (slot, band) in bands.enumerated() { shares[slot] = max(0, min(depth.upperBound, band.upperBound) - max(depth.lowerBound, band.lowerBound)) }
            let sum = shares.sum()
            guard sum > 0 else { shares[2] = 1; trust = 0.7; return }
            shares /= sum; trust = 0.7
        }
    }

    /// Several recorded values share the chance: the diver may have met any of them.
    private mutating func set(_ choices: some Collection<Int>, _ trust: Double) {
        guard !choices.isEmpty else { return }
        for choice in choices { shares[choice] += 1 / Double(choices.count) }
        self.trust = trust
    }

    /// A trait that records only ever mention when it is there. Not mentioned is not "no": it
    /// is taken as a weak sign, and only for animals whose own group doesn't settle it.
    private mutating func presence(_ profile: SpeciesIdentificationProfile, _ traits: [(AnatomyFeature, Int)], otherwise no: Int) {
        let own = profile.features.union(profile.nameFeatures).union(profile.definingFeatures)
        let found = traits.filter { own.contains(FeatureSet($0.0)) }.map(\.1)
        if !found.isEmpty { set(found, 0.9); return }
        let group = traits.filter { profile.groupFeatures.contains(FeatureSet($0.0)) }.map(\.1)
        if !group.isEmpty { set(group, 0.5) } else { set([no], 0.3) }
    }

    private static func shape(_ shape: ShapeClass) -> Int {
        switch shape { case .serpentine: 0; case .elongated, .torpedo: 1; case .compressed, .round: 2; case .flat: 3; case .boxy: 4; case .leaflike: 5; case .lumpy: 6 }
    }

    /// `RefinementTopic.palette` positions. Olive is brown to some divers and green to others.
    private static func palette(_ colors: ColorSet) -> [Int] {
        var found = Set<Int>()
        for color in colors.colors {
            switch color {
            case .black: found.insert(0)
            case .white: found.insert(1)
            case .gray, .silver: found.insert(2)
            case .brown: found.insert(3)
            case .olive: found.formUnion([3, 7])
            case .red, .pink: found.insert(4)
            case .orange: found.insert(5)
            case .yellow: found.insert(6)
            case .green: found.insert(7)
            case .blue, .purple: found.insert(8)
            }
        }
        return Array(found)
    }

    private static func region(_ regions: Set<BodyRegion>, _ look: SpeciesIdentificationProfile.Appearance) -> ColorSet {
        look.regional.reduce(into: ColorSet()) { if regions.contains($1.region), !$1.isEdge { $0.formUnion($1.colors) } }
    }
    private static func patternColors(_ kind: PatternKind, _ look: SpeciesIdentificationProfile.Appearance) -> ColorSet {
        look.patterns.reduce(into: ColorSet()) { if $1.kind == kind { $0.formUnion($1.colors) } }
    }
    private static func counts(_ kind: PatternKind, _ look: SpeciesIdentificationProfile.Appearance, _ bands: [ClosedRange<Int>]) -> [Int] {
        guard let count = look.patterns.first(where: { ($0.kind == kind || kind == .spots && $0.kind == .eyespot) && $0.count != nil })?.count else { return [] }
        return bands.indices.filter { bands[$0].overlaps(count) }
    }
}

extension RefinementTopic {
    /// Traits records mention only when they are there.
    var isPresence: Bool {
        switch self { case .snout, .whiskers, .spines, .head, .antennae, .claws: true; default: false }
    }
}
