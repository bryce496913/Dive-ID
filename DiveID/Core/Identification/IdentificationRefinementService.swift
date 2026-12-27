import Foundation

/// A question whose answer would separate the species that still fit. Structured output for a
/// guided search; the app doesn't show these yet ("Add Details" keeps its fixed, neutral list).
struct RefinementQuestion: Hashable, Codable, Sendable, Identifiable {
    enum Topic: String, Codable, CaseIterable, Sendable {
        case shape, tailColor, finColor, headColor, stripes, stripeDirection, spots, spotColor, snout, tailShape, whiskers, horns, size, place, company, resting
    }
    struct Option: Hashable, Codable, Sendable {
        let key: String
        let label: String
        /// Added to the description when chosen; the parser reads it as this observation.
        let phrase: String
        /// Leading species whose record fits this answer.
        let species: [UUID]
    }
    let topic: Topic
    let prompt: String
    /// The diver can always answer "Not sure" (`RefinementAnswer.notSure`) as well.
    let options: [Option]
    /// How much an answer is expected to narrow the leading species, 0...1; for ordering only.
    let usefulness: Double
    var id: String { topic.rawValue }
}

enum RefinementAnswer: Hashable, Codable, Sendable { case option(String), notSure }

/// Picks the questions that best separate the leading species. Every option comes from what
/// their records say; a species whose record is silent on a topic makes its question less
/// useful and is never counted as "no".
struct IdentificationRefinementService: Sendable {
    /// Leading species compared.
    var considered = 8
    /// Below this a question isn't worth asking.
    var minimumUsefulness = 0.12

    func questions(for trace: EvidenceIdentificationEngine.Trace, index: SpeciesProfileIndex, asked: Set<RefinementQuestion.Topic> = [], limit: Int = 3) -> [RefinementQuestion] {
        let leading = Array(trace.ranked.prefix(considered)).filter { $0.evidence >= 0.75 || $0.namesSpecies }
        // A named or clearly leading species needs no questions.
        guard leading.count > 1, trace.result.candidates.first.map({ $0.score < 0.85 }) ?? false else { return [] }
        let best = leading[0].total
        let weights = leading.map { exp(($0.total - best) / 1.5) }, sum = weights.reduce(0, +)
        let profiles = leading.map { index.profiles[$0.index] }
        let answered = Self.answered(trace.parsed)
        return RefinementQuestion.Topic.allCases.filter { !asked.contains($0) && !answered.contains($0) }
            .compactMap { question($0, profiles: profiles, weights: weights.map { $0 / sum }) }
            .filter { $0.usefulness >= minimumUsefulness }
            .sorted { $0.usefulness == $1.usefulness ? $0.topic.rawValue < $1.topic.rawValue : $0.usefulness > $1.usefulness }
            .prefix(limit).map { $0 }
    }

    /// The description to search again with. "Not sure" adds nothing.
    static func description(_ original: String, adding answers: [(question: RefinementQuestion, answer: RefinementAnswer)]) -> String {
        let phrases = answers.compactMap { item -> String? in
            guard case .option(let key) = item.answer else { return nil }
            return item.question.options.first { $0.key == key }?.phrase
        }
        return phrases.isEmpty ? original : original + ". " + phrases.joined(separator: ". ") + "."
    }

    /// Topics the diver has already described, denied, or said they didn't see.
    static func answered(_ parsed: ParsedDescription) -> Set<RefinementQuestion.Topic> {
        var topics = Set<RefinementQuestion.Topic>()
        let tails: Set<AnatomyFeature> = [.forkedTail, .crescentTail, .roundedTail, .pointedTail, .squareTail, .whipTail]
        for item in parsed.observations {
            switch item.kind {
            case .shape: topics.insert(.shape)
            case .color(_, let region, _):
                switch region {
                case .tail, .tailBase, .rear: topics.insert(.tailColor)
                case .fins, .dorsalFin, .pectoralFin, .pelvicFin, .analFin: topics.insert(.finColor)
                case .head, .face, .front, .snout, .cheek: topics.insert(.headColor)
                default: break
                }
            case .pattern(let kind, let colors, _, let orientation, _):
                if kind == .stripes { topics.insert(.stripes); if orientation != nil || !item.isPresent { topics.insert(.stripeDirection) } }
                if kind == .spots || kind == .eyespot { topics.insert(.spots); if !colors.isEmpty || !item.isPresent { topics.insert(.spotColor) } }
            case .feature(let feature):
                if tails.contains(feature) { topics.insert(.tailShape) }
                if feature == .longSnout || feature == .tubeMouth { topics.insert(.snout) }
                if feature == .barbels || feature == .antennae { topics.insert(.whiskers) }
                if feature == .horns { topics.insert(.horns) }
            case .size: topics.insert(.size)
            case .habitat: topics.insert(.place)
            case .behavior(let behavior):
                if ["schooling", "solitary", "pairs"].contains(behavior) { topics.insert(.company) }
                if ["resting", "perching", "burrowing", "hovering", "crawling"].contains(behavior) { topics.insert(.resting) }
            default: break
            }
        }
        for words in parsed.unobserved {
            if words.contains("tail") { topics.formUnion([.tailColor, .tailShape]) }
            if words.contains("fin") { topics.insert(.finColor) }
            if words.contains("head") || words.contains("face") { topics.formUnion([.headColor, .snout, .horns, .whiskers]) }
            if words.contains("size") { topics.insert(.size) }
        }
        return topics
    }

    // MARK: One question

    private typealias Choice = (key: String, label: String, phrase: String)

    private func question(_ topic: RefinementQuestion.Topic, profiles: [SpeciesIdentificationProfile], weights: [Double]) -> RefinementQuestion? {
        // What each record says: nil when it says nothing.
        let values: [Choice?]
        let prompt: String
        /// How likely a diver is to have noticed and to remember it.
        var memorable = 1.0
        /// Yes/no topics: a record that doesn't mention it isn't a "no".
        var isPresence = false
        func color(_ colors: ColorSet?, _ part: String) -> Choice? {
            guard let color = colors?.colors.first else { return nil }
            return (color.name, color.name.capitalized, "\(color.name) \(part)")
        }
        func regional(_ profile: SpeciesIdentificationProfile, _ regions: Set<BodyRegion>) -> ColorSet? {
            profile.appearances[0].regional.first { regions.contains($0.region) && !$0.isEdge }?.colors
        }
        func presence(_ yes: Choice, _ no: Choice, _ has: (SpeciesIdentificationProfile) -> Bool) -> [Choice?] { isPresence = true; return profiles.map { has($0) ? yes : no } }
        func hasFeature(_ feature: AnatomyFeature) -> (SpeciesIdentificationProfile) -> Bool { { $0.features.union($0.nameFeatures).union($0.definingFeatures).contains(FeatureSet(feature)) } }

        switch topic {
        case .tailColor: prompt = "What colour was its tail?"; values = profiles.map { color(regional($0, [.tail]), "tail") }
        case .finColor: prompt = "What colour were its fins?"; values = profiles.map { color(regional($0, [.fins, .dorsalFin, .pectoralFin]), "fins") }; memorable = 0.7
        case .headColor: prompt = "What colour was its head?"; values = profiles.map { color(regional($0, [.head, .face]), "head") }; memorable = 0.8
        case .shape:
            prompt = "What shape was its body?"
            values = profiles.map { profile in
                guard let shape = profile.shapes.min(by: { $0.rawValue < $1.rawValue }) ?? profile.groupShapes.min(by: { $0.rawValue < $1.rawValue }) else { return nil }
                return switch shape {
                case .serpentine: ("snake", "Like a snake", "snake-like")
                case .elongated, .torpedo: ("long", "Long and slender", "slender")
                case .compressed, .round: ("tall", "Tall or round from the side", "round body")
                case .flat: ("flat", "Flat, like a pancake", "flat")
                case .boxy: ("box", "Like a box", "box shaped")
                case .leaflike: ("leaf", "Like a leaf", "leaf-like")
                case .lumpy: ("lumpy", "Lumpy, like a rock", "lumpy")
                }
            }
        case .stripes:
            prompt = "Did it have stripes or bars?"
            values = presence(("yes", "Yes", "stripes"), ("no", "No", "no stripes")) { $0.appearances[0].patterns.contains { $0.kind == .stripes } }
        case .stripeDirection:
            prompt = "Which way did its stripes run?"; memorable = 0.9
            values = profiles.map { profile in
                switch profile.appearances[0].patterns.first(where: { $0.kind == .stripes && $0.orientation != nil })?.orientation {
                case .vertical: ("vertical", "Up and down", "vertical stripes")
                case .horizontal: ("horizontal", "Along the body", "horizontal stripes")
                case .diagonal: ("diagonal", "Slanted", "diagonal stripes")
                default: nil
                }
            }
        case .spots:
            prompt = "Did it have spots?"
            values = presence(("yes", "Yes", "spots"), ("no", "No", "no spots")) { $0.appearances[0].patterns.contains { $0.kind == .spots || $0.kind == .eyespot } }
        case .spotColor:
            prompt = "What colour were its spots?"
            values = profiles.map { color($0.appearances[0].patterns.first { $0.kind == .spots && !$0.colors.isEmpty }?.colors, "spots") }
        case .snout:
            prompt = "Did it have a long, pointed nose?"
            values = presence(("yes", "Yes", "long nose"), ("no", "No", "no long nose")) { hasFeature(.longSnout)($0) || hasFeature(.tubeMouth)($0) }
        case .whiskers:
            prompt = "Did it have whiskers under its mouth?"; memorable = 0.8
            values = presence(("yes", "Yes", "whiskers"), ("no", "No", "no whiskers"), hasFeature(.barbels))
        case .horns:
            prompt = "Did it have horns on its head?"
            values = presence(("yes", "Yes", "horns"), ("no", "No", "no horns"), hasFeature(.horns))
        case .tailShape:
            prompt = "What shape was its tail?"; memorable = 0.8
            values = profiles.map { profile in
                guard profile.knowsTailShape else { return nil }
                if profile.features.contains(FeatureSet(.forkedTail)) { return ("forked", "Forked", "forked tail") }
                if profile.features.contains(FeatureSet(.crescentTail)) { return ("crescent", "Like a crescent", "crescent tail") }
                if profile.features.contains(FeatureSet(.roundedTail)) { return ("round", "Rounded", "rounded tail") }
                if profile.features.contains(FeatureSet(.pointedTail)) { return ("pointed", "Pointed", "pointed tail") }
                if profile.features.contains(FeatureSet(.squareTail)) { return ("square", "Straight across", "square tail") }
                return nil
            }
        case .size:
            prompt = "About how big was it?"; memorable = 0.9
            values = profiles.map { profile in
                guard let size = profile.maximumSize, !profile.sizeIsWidth else { return nil }
                return size <= 15 ? ("small", "Smaller than my hand", "about 8 cm long") : size <= 60 ? ("medium", "Hand to forearm length", "about 30 cm long") : ("large", "Longer than my arm", "about 90 cm long")
            }
        case .place:
            prompt = "Where was it?"; memorable = 0.9
            let places: [(String, Choice)] = [("anemone", ("anemone", "In an anemone", "in an anemone")), ("seagrass", ("seagrass", "In seagrass", "in the seagrass")), ("open water", ("water", "In open water", "in open water")), ("reef", ("reef", "On the reef", "on the reef")), ("sand", ("sand", "On sand", "on the sand"))]
            values = profiles.map { profile in places.first { profile.habitats.contains($0.0) }?.1 }
        case .company:
            prompt = "Was it alone or in a group?"
            values = profiles.map { profile in
                let company = profile.behaviors.intersection(["schooling", "solitary", "pairs"])
                guard company.count == 1, let only = company.first else { return nil }
                return switch only { case "schooling": ("school", "In a group", "in a school"); case "pairs": ("pair", "In a pair", "in a pair"); default: ("alone", "Alone", "alone") }
            }
        case .resting:
            prompt = "Was it resting on the bottom?"
            values = presence(("yes", "Yes", "resting on the bottom"), ("no", "No, it was swimming", "swimming, not resting")) { !$0.behaviors.union($0.groupBehaviors).isDisjoint(with: ["resting", "burrowing", "perching", "crawling"]) }
        }

        // The expected share of the leading species an answer rules out, among those recorded.
        var mass: [String: Double] = [:], order: [String] = [], options: [String: (Choice, [UUID])] = [:], known = 0.0
        for (offset, value) in values.enumerated() {
            guard let value else { continue }
            known += weights[offset]
            if options[value.key] == nil { order.append(value.key); options[value.key] = (value, []) }
            mass[value.key, default: 0] += weights[offset]; options[value.key]!.1.append(profiles[offset].id)
        }
        guard options.count > 1, known > 0 else { return nil }
        let split = 1 - mass.values.reduce(0) { $0 + ($1 / known) * ($1 / known) }
        let keys = isPresence ? order.sorted(by: >) : order
        return RefinementQuestion(topic: topic, prompt: prompt, options: keys.map { key in
            let (choice, species) = options[key]!
            // For a yes/no topic the "no" side is only "not recorded".
            return .init(key: key, label: choice.label, phrase: choice.phrase, species: isPresence && key == "no" ? [] : species)
        }, usefulness: split * known * memorable * (isPresence ? 0.6 : 1))
    }
}
