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
    /// Every topic that was weighed up, asked or not, for diagnostics.
    var assessments: [IdentificationRefinementService.Assessment] = []
    /// Answers kept and not used, because what they were about has changed.
    var setAside: Set<RefinementTopic> = []
    /// What the description itself says, so it can be corrected.
    var described = ParsedDescription()
    /// Species that still fit, by weight: 1 when one is certain, thousands after "fish".
    var plausible = 0.0
}

/// Chooses the question that is expected to narrow the species down the most.
///
/// Each species still in the running is weighted by its evidence: a weight for comparing
/// questions, not a probability to show. For each topic its record gives the chance of each
/// answer; a record that is silent gives none, so it neither gains nor loses, and a question few
/// records can tell apart is worth little by itself. The question's worth is half the expected drop
/// in uncertainty and half the expected change among the first three, less what only repeats the
/// body's colour, times how well divers notice and remember the thing, times how much it says
/// about the species. Docs/IDENTIFICATION_ENGINE.md#follow-up-questions gives the formula.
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
    /// The same for the colour of the fins, which few records give.
    var minimumKnownFins = 0.8
    /// For traits records mention only when they are there: the least share that must have one,
    /// so nobody is asked about something almost none of them have.
    var minimumKnownPresence = 0.06
    var mostChoices = 4
    /// How an answer counts once it is given.
    var weighing = AnswerWeighing()
    /// Trusts a record as far as records on that topic agree with field guides
    /// (`RefinementTopic.agreement`), and not the same for all.
    var usesAgreement = true
    /// Once there are answers, gives every species its own text score: with a cut at the best 50, two
    /// that fit equally well were half a point apart for being 50th and 51st.
    var comparesAllWording = true
    /// What is left of the worth of a close look at a shark or ray after "not sure" about another:
    /// who couldn't say whether it was round seldom knows how long its tail was.
    var afterUnsure = 0.5
    /// See `RefinementTopic.noSaysNothing`.
    var ignoresEmptyNo = true
    /// Whether visual choices are also looked up in the records' own wording, as follow-up answers are.
    var visualAddsWording = false
    /// Questions never asked, for comparing policies.
    var omitted: Set<RefinementTopic> = []
    /// How much a question loses where its answer repeats what is known: fins the colour of the body.
    var repetitionCost = 0.6
    /// Doesn't ask for a shape the animal's name gives: "stingray", "eel".
    var knowsGroupShape = true
    /// How much a question is judged by whether the first three would change, 0...1; the rest by the
    /// uncertainty it takes away. Uncertainty alone also favours sorting out species far behind.
    var looksAhead = 0.5

    /// How questions were chosen and answers counted before CC-007B, for comparing the two.
    static let cc007A = IdentificationRefinementService(weighing: .asDescribed, usesAgreement: false, comparesAllWording: false,
                                                        ignoresEmptyNo: false, repetitionCost: 0, knowsGroupShape: false, looksAhead: 0)

    func guidance(for trace: EvidenceIdentificationEngine.Trace, index: SpeciesProfileIndex, settled: Set<RefinementTopic> = [], setAside: Set<RefinementTopic> = [], unsure: Set<RefinementTopic> = []) -> RefinementGuidance {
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

        var asked = settled.union(RefinementTopic.described(in: trace.parsed)).subtracting(setAside)
        if knowsGroupShape, trace.parsed.observations.contains(where: { if case .group(let id) = $0.kind { return $0.isPresent && MarineGroups.byID[id].map { !$0.shapes.isEmpty && !$0.isBroad } ?? false }; return false }) { asked.insert(.shape) }
        var isUnrecorded = false
        for topic in RefinementTopic.allCases where !omitted.contains(topic) && !asked.contains(topic) && !setAside.contains(topic) && topic.applies(to: trace.parsed) {
            if let kinds = topic.isAbout, !kinds.contains(where: { index.groupSizes[$0] != nil }) { continue }
            let assessment = assess(topic, candidates, index)
            result.assessments.append(assessment)
            switch assessment.outcome {
            case .question(var question):
                if topic.isCloseLook, unsure.contains(where: \.isCloseLook) { question.value *= afterUnsure }
                if question.value >= minimumValue { result.ranked.append(question) }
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
        let totals = compared.map { ($0.index, $0.total - $0.nameFirst) }
        guard let best = totals.map(\.1).max() else { return [] }
        let kept = totals.filter { best - $0.1 < temperature * 6 }.map { ($0.0, exp(($0.1 - best) / temperature)) }
        let sum = kept.reduce(0) { $0 + $1.1 }
        return kept.map { ($0.0, $0.1 / sum) }
    }

    // MARK: One question

    enum Evaluation: Sendable { case question(RefinementQuestion), notRecorded, noDifference }

    /// One topic weighed up for one search: every figure behind its value, for the diagnostics
    /// panel and tests. All shares are by weight among the species that still fit.
    struct Assessment: Sendable {
        let topic: RefinementTopic
        /// Species compared, and those whose records say something.
        var candidates = 0, speaking = 0
        /// Weight of the species the question makes sense for, of those whose records say something
        /// (`unknown` is the rest), and of those whose record is set aside until it is verified.
        var suited = 0.0, known = 0.0, setAside = 0.0
        var unknown: Double { max(0, 1 - known) }
        /// How likely each choice is, from the records that say something, by its key.
        var answers: [(key: String, chance: Double)] = []
        /// Uncertainty an answer is expected to take away, in bits; and weight it is expected to add to the first three.
        var gain = 0.0, lead = 0.0
        /// Share of the answers that would only repeat the body's colour, and that need "Something else".
        var repetition = 0.0, open = 0.0
        /// How far a record that says something is trusted.
        var reliability = 0.0
        var value = 0.0
        /// Why it can or can't be asked, in a few words.
        var reason = ""
        var outcome = Evaluation.noDifference
    }

    func evaluate(_ topic: RefinementTopic, _ candidates: [(index: Int, weight: Double)], _ index: SpeciesProfileIndex) -> Evaluation {
        assess(topic, candidates, index).outcome
    }

    func assess(_ topic: RefinementTopic, _ candidates: [(index: Int, weight: Double)], _ index: SpeciesProfileIndex) -> Assessment {
        var result = Assessment(topic: topic, candidates: candidates.count)
        result.reliability = usesAgreement ? topic.agreement : 0.88
        func leave(_ outcome: Evaluation, _ reason: String) -> Assessment { result.outcome = outcome; result.reason = reason; return result }
        let count = topic.choices.count
        var readings: [(weight: Double, reading: TopicReading)] = []
        readings.reserveCapacity(candidates.count)
        var known = 0.0, suited = 0.0, recorded = 0.0, marginal = SIMD16<Double>.zero
        for (position, weight) in candidates {
            let reading = TopicReading(topic, index.profiles[position])
            if reading.isSuited { suited += weight }
            if reading.trust > 0 { known += weight; marginal += reading.shares * weight; result.speaking += 1 }
            if reading.isSetAside { result.setAside += weight }
            if reading.trust >= 0.5 { recorded += weight }
            readings.append((weight, reading))
        }
        result.suited = suited; result.known = known
        // Not about fins when some of the animals have none.
        guard suited >= 0.8 else { return leave(.noDifference, "makes no sense for some of them") }
        let isPresence = topic.isPresence
        guard known >= (topic == .finColor ? minimumKnownFins : minimumKnown), !isPresence || recorded >= minimumKnownPresence else { return leave(.notRecorded, "too few records say") }
        marginal /= known
        result.answers = topic.choices.indices.map { (topic.choices[$0].key, marginal[$0]) }

        // The choices that the species still in the running make likely, in the topic's order.
        let offered: [Int]
        if topic.showsEveryChoice { offered = Array(0..<count) }
        else {
            offered = (0..<count).filter { marginal[$0] >= 0.04 }.sorted { marginal[$0] == marginal[$1] ? $0 < $1 : marginal[$0] > marginal[$1] }.prefix(mostChoices).sorted()
            guard offered.count > 1 else { return leave(.noDifference, "the records all say the same") }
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
            let sure = usesAgreement ? min(reading.trust * 0.95, topic.agreement) : reading.trust * 0.88
            values = values.map { $0 * sure + (1 - sure) * floor }
            guard ignoresEmptyNo, topic.noSaysNothing else { return values }
            // One diver in three saw no markings, whatever the record says.
            // "None" stands last where the list is complete, and among the choices where a colour may be missing.
            let no = topic.isExhaustive ? answers - 1 : slots.firstIndex { topic.choices[$0].observations.isEmpty } ?? answers - 1, others = 1 - values[no]
            return values.indices.map { $0 == no ? 0.33 : values[$0] * 0.67 / others }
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
        result.gain = gain; result.open = other
        var worth = gain
        if looksAhead > 0 {
            // The weight of the first three now, and what it is expected to be after the answer. A silent
            // record is as likely to go with one answer as with another, so it stays where it is.
            let share = totals.map { $0 / known }, leading = readings.sorted { $0.weight > $1.weight }.prefix(considered).map { ($0.weight, $0.reading.trust > 0 ? chances($0.reading) : share) }
            var after = 0.0
            for slot in 0..<answers {
                var first = SIMD3<Double>.zero
                for (weight, chances) in leading {
                    let joint = weight * chances[slot]
                    if joint > first[0] { first = [joint, first[0], first[1]] } else if joint > first[1] { first = [first[0], joint, first[1]] } else if joint > first[2] { first[2] = joint }
                }
                after += first.sum()
            }
            let before = leading.prefix(3).reduce(0) { $0 + $1.0 }
            result.lead = max(0, after - before)
            // A quarter more weight on the first three is worth about a bit.
            worth = gain * (1 - looksAhead) + result.lead * 4 * looksAhead
        }
        if repetitionCost > 0 { result.repetition = repetition(topic, candidates, index, known) }
        worth *= 1 - repetitionCost * result.repetition
        let value = worth * topic.memorability * topic.diagnosticValue * (1 - openEndedCost * other)
        result.value = value
        guard value >= minimumValue else { return leave(known < 0.7 && !isPresence ? .notRecorded : .noDifference, "an answer would change too little") }
        return leave(.question(RefinementQuestion(topic: topic, offered: offered.map { topic.choices[$0].key }, offersSomethingElse: !topic.isExhaustive || offered.count < count, value: value, known: isPresence ? recorded : known)), "useful")
    }

    /// Share of the likely species whose part has the colour of the body: asking again says little.
    private func repetition(_ topic: RefinementTopic, _ candidates: [(index: Int, weight: Double)], _ index: SpeciesProfileIndex, _ known: Double) -> Double {
        guard [.tailColor, .finColor, .headColor, .limbColor].contains(topic), known > 0 else { return 0 }
        return candidates.reduce(0) { sum, item in
            let part = TopicReading(topic, index.profiles[item.index]), body = TopicReading(.bodyColor, index.profiles[item.index])
            guard part.trust > 0, body.trust > 0 else { return sum }
            return sum + item.weight * (0..<16).reduce(0) { $0 + min(part.shares[$1], body.shares[$1]) }
        } / known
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
    /// The record has an answer that is wrong too often to use, so it counts as saying nothing.
    var isSetAside = false
    /// The record itself says something. A trait merely not mentioned is a weak sign, not a record.
    var isRecorded: Bool { trust >= 0.5 && isSuited }

    init(_ topic: RefinementTopic, _ profile: SpeciesIdentificationProfile) {
        let look = profile.appearances[0]
        let isFixed = !profile.groups.isDisjoint(with: ["starfish", "sea anemone"])
        let isSlug = profile.groups.contains("sea slug"), isMantis = profile.groups.contains("mantis shrimp")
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
        case .tailColor: isSuited = !finless || isMantis; set(Self.palette(Self.region([.tail], look)), 0.95)
        case .finColor: isSuited = hasFins; set(Self.palette(Self.region([.fins, .dorsalFin, .pectoralFin], look)), 0.8)
        case .finTips:
            // Mentioned only where they are there, so a record without them says nothing.
            isSuited = hasFins
            let edges = look.regional.reduce(into: ColorSet()) { if $1.isEdge, [.fins, .dorsalFin, .pectoralFin, .pelvicFin, .analFin, .tail].contains($1.region) { $0.formUnion($1.colors) } }
            let found = edges.colors.compactMap { color -> Int? in
                switch color { case .black, .brown: 0; case .white, .silver, .gray: 1; case .yellow, .orange, .blue, .purple: 2; default: nil }
            }
            if found.isEmpty { set([3], 0.3) } else { set(Array(Set(found)), 0.8) }
        case .headColor: isSuited = !finless; set(Self.palette(Self.region([.head, .face], look)), 0.9)
        case .limbColor:
            isSuited = finless && !profile.features.union(profile.groupFeatures).isDisjoint(with: FeatureSet([.legs, .claws]))
            set(Self.palette(Self.region([.legs, .claws], look)), 0.9)
        case .markings:
            var found: [Int] = []
            for pattern in look.patterns {
                switch pattern.kind { case .stripes: found.append(0); case .spots, .eyespot: found.append(1); case .patches, .saddles, .net: found.append(2); case .marks: break }
            }
            // One small spot at the base of the tail: a diver may well see no markings at all.
            let isSlight = look.patterns.allSatisfy { [.tailBase, .gill, .eye, .mouth, .chin].contains($0.region) && ($0.count?.upperBound ?? 1) <= 2 }
            set(Array(Set(found)) + (isSlight && !found.isEmpty ? [3] : []), 0.8)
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
            guard profile.knowsTailShape else { isSetAside = profile.tailIsSetAside; return }
            let all = profile.features
            // A slightly curved edge ("emarginate") looks forked to some and straight to others.
            if all.contains(FeatureSet(.forkedTail)) { set([0], 0.95) } else if all.contains(FeatureSet(.crescentTail)) { set([0, 2], 0.8) }
            else if all.contains(FeatureSet(.roundedTail)) { set([1], 0.95) } else if all.contains(FeatureSet(.squareTail)) { set([2], 0.85) }
            else if all.contains(FeatureSet(.pointedTail)) { set([3], 0.95) }
        case .snout:
            isSuited = !finless
            presence(profile, [(.longSnout, 0), (.tubeMouth, 1)], otherwise: 2)
        case .whiskers: isSuited = !finless; presence(profile, [(.barbels, 0)], otherwise: 1)
        // A sea star's surface has a question of its own.
        case .spines: isSuited = !profile.groups.contains("starfish"); presence(profile, [(.longSpines, 0)], otherwise: 1)
        case .head: isSuited = !finless; presence(profile, [(.humpHead, 0), (.horns, 1), (.headTufts, 2)], otherwise: 3)
        case .antennae: isSuited = finless && !isFixed; presence(profile, [(.antennae, 0)], otherwise: 1)
        case .claws: isSuited = finless && !isFixed; presence(profile, [(.claws, 0)], otherwise: 1)
        case .discShape:
            isSuited = profile.groups.contains("ray")
            if !profile.groups.isDisjoint(with: ["guitarfish", "sawfish"]) { set([3], 0.85) }
            else { either(profile, [(.roundDisc, 0), (.diamondDisc, 1), (.wideDisc, 2)]) }
        case .tailLength:
            isSuited = profile.groups.contains("ray")
            either(profile, [(.longTail, 0), (.whipTail, 0), (.shortTail, 1)])
        case .tailMarks:
            // Mentioned only where they are there, as fin tips are.
            isSuited = profile.groups.contains("ray")
            let colors = Self.region([.tail], look)
            let found = [look.patterns.contains { $0.kind == .stripes && $0.region == .tail && $0.orientation != .horizontal } ? 0 : nil, colors.contains(ColorSet(.white)) ? 1 : nil, colors.contains(ColorSet(.black)) ? 2 : nil].compactMap { $0 }
            if found.isEmpty { set([3], 0.3) } else { set(found, 0.8) }
        case .width:
            isSuited = profile.groups.contains("ray")
            guard let maximum = profile.maximumSize, profile.sizeIsWidth else { return }
            sizes(topic, maximum)
        case .rough: isSuited = profile.groups.contains("ray"); presence(profile, [(.thorny, 0)], otherwise: 1)
        case .backFins: isSuited = profile.groups.contains("shark"); either(profile, [(.equalDorsals, 0), (.smallSecondDorsal, 1)])
        case .backFinTip, .tailEdge:
            isSuited = profile.groups.contains("shark")
            let part: BodyRegion = topic == .tailEdge ? .tail : .dorsalFin
            // "White-tipped fins" says it of each of them, a little less surely.
            let own = Self.edges([part], look), found = Self.darkOrWhite(own.isEmpty ? Self.edges([.fins], look) : own)
            if found.isEmpty { set([2], 0.3) } else { set(found, own.isEmpty ? 0.6 : 0.85) }
        case .limbBands:
            isSuited = finless && !profile.features.union(profile.groupFeatures).isDisjoint(with: FeatureSet([.legs, .claws]))
            if look.patterns.contains(where: { $0.kind == .stripes && [.legs, .claws].contains($0.region) }) { set([0], 0.8) } else { set([1], 0.3) }
        case .seeThrough: isSuited = finless; presence(profile, [(.transparent, 0)], otherwise: 1)
        case .shellKind:
            isSuited = profile.groups.contains("mollusk") && !profile.groups.contains("cuttlefish") && !isSlug
            either(profile, [(.spiralShell, 0), (.hingedShell, 1), (.earShell, 2)])
        case .skin:
            isSuited = !profile.groups.isDisjoint(with: ["octopus", "cuttlefish", "sea cucumber", "sea slug"])
            presence(profile, [(.bumpySkin, 1), (.smoothSkin, 0)], otherwise: 0)
        case .armedKind:
            isSuited = finless
            set([profile.groups.contains("starfish") ? 0 : profile.groups.contains("sea anemone") ? 1 : profile.groups.contains("jellyfish") ? 2 : 3], 1)
        case .armCount: isSuited = profile.groups.contains("starfish"); either(profile, [(.fiveArms, 0), (.manyArms, 1)])
        case .armShape: isSuited = profile.groups.contains("starfish"); either(profile, [(.longArms, 0), (.shortArms, 1), (.cushion, 2)])
        case .surface: isSuited = profile.groups.contains("starfish"); either(profile, [(.smoothSkin, 0), (.bumpySkin, 1), (.longSpines, 2)])
        case .tentacles: isSuited = profile.groups.contains("sea anemone"); either(profile, [(.longTentacles, 0), (.shortTentacles, 1), (.carpet, 2), (.feathery, 3)])
        case .tentacleTips:
            // Mentioned only where they are there, as fin tips are.
            isSuited = profile.groups.contains("sea anemone")
            let found = [profile.features.contains(FeatureSet(.bubbleTips)) ? 0 : nil, look.regional.contains { $0.isEdge && $0.region == .arms } ? 1 : nil].compactMap { $0 }
            if found.isEmpty { set([2], 0.3) } else { set(found, 0.8) }
        case .guests: isSuited = profile.groups.contains("sea anemone"); presence(profile, [(.hostsFish, 0), (.hostsShrimp, 1)], otherwise: 2)
        case .homeShell: isSuited = profile.groups.contains("crustacean"); set([profile.groups.contains("hermit crab") ? 0 : 1], 1)
        case .clawSize: isSuited = profile.groups.contains("hermit crab"); presence(profile, [(.oneBigClaw, 0)], otherwise: 1)
        case .hairy: isSuited = profile.groups.contains("hermit crab"); presence(profile, [(.hairy, 0)], otherwise: 1)
        case .headHorns: isSuited = finless; set([isSlug ? 0 : 1], 1)
        case .hornColor: isSuited = isSlug; set(Self.palette(Self.region([.rhinophores], look)), 0.9)
        case .backGrowth: isSuited = isSlug; presence(profile, [(.gillPlume, 0), (.cerata, 1)], otherwise: 2)
        case .edgeColor:
            // Mentioned only where it is another colour.
            isSuited = isSlug
            let found = Self.palette(look.regional.reduce(into: ColorSet()) { if $1.region == .mantleEdge { $0.formUnion($1.colors) } })
            if found.isEmpty { set([RefinementTopic.palette.count], 0.3) } else { set(found, 0.85) }
        case .slugShape:
            isSuited = isSlug
            set(Array(Set(profile.shapes.map { [.elongated, .torpedo, .serpentine].contains($0) ? 1 : 0 })), 0.85)
        case .eyeStalks: isSuited = profile.groups.contains("crustacean"); presence(profile, [(.stalkedEyes, 0)], otherwise: 1)
        case .clawKind: isSuited = isMantis; either(profile, [(.clubs, 0), (.spears, 1)])
        case .tailSpots:
            isSuited = isMantis
            if look.patterns.contains(where: { ($0.kind == .spots || $0.kind == .eyespot) && $0.region == .tail }) { set([0], 0.8) } else { set([1], 0.3) }
        case .size, .smallSize:
            guard let maximum = profile.maximumSize, !profile.sizeIsWidth, !profile.sizeIsPart else { return }
            sizes(topic, maximum)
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

    private mutating func sizes(_ topic: RefinementTopic, _ maximum: Double) {
        for (slot, choice) in topic.choices.enumerated() {
            if case .size(let range) = choice.observations[0].kind { shares[slot] = max(0, SpeciesEvidenceRanker.sizeProbability(range, logMaximum: log(maximum))) }
        }
        let sum = shares.sum()
        guard sum > 0 else { return }
        shares /= sum; trust = 0.9
    }

    /// One of several shapes a part always has. Silent when neither the record nor the family says.
    private mutating func either(_ profile: SpeciesIdentificationProfile, _ traits: [(AnatomyFeature, Int)]) {
        func found(_ features: FeatureSet) -> Set<Int> { Set(traits.filter { features.contains(FeatureSet($0.0)) }.map(\.1)) }
        let own = found(profile.features.union(profile.nameFeatures).union(profile.definingFeatures))
        if own.isEmpty { set(found(profile.groupFeatures), 0.6) } else { set(own, 0.85) }
    }

    private static func edges(_ regions: Set<BodyRegion>, _ look: SpeciesIdentificationProfile.Appearance) -> ColorSet {
        look.regional.reduce(into: ColorSet()) { if $1.isEdge, regions.contains($1.region) { $0.formUnion($1.colors) } }
    }
    private static func darkOrWhite(_ colors: ColorSet) -> [Int] {
        [colors.isDisjoint(with: [ColorSet(.black), ColorSet(.brown)]) ? nil : 0, colors.isDisjoint(with: [ColorSet(.white), ColorSet(.silver)]) ? nil : 1].compactMap { $0 }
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
        switch self { case .snout, .whiskers, .spines, .head, .antennae, .claws, .finTips, .tailMarks, .rough, .backFinTip, .tailEdge, .limbBands, .seeThrough, .skin, .tentacleTips, .guests, .clawSize, .hairy, .backGrowth, .edgeColor, .eyeStalks, .tailSpots: true; default: false }
    }
}
