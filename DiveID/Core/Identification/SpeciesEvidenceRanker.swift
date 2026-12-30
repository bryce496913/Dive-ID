import Foundation

/// What one observation says about one species.
struct EvidenceContribution: Hashable, Codable, Sendable {
    enum Kind: String, Codable, Sendable { case name, group, color, regionalColor, pattern, shape, feature, size, depth, habitat, behavior, location, words }
    let kind: Kind
    /// In plain words, for the diver: "yellow tail".
    let summary: String
    /// Positive supports, negative counts against, in natural-log likelihood units.
    let value: Double
    /// The trait's source; nil when the evidence is not a recorded trait.
    var source: TraitSource? = nil
}

struct SpeciesEvidence: Sendable {
    let index: Int
    var contributions: [EvidenceContribution] = []
    /// Observations this record has nothing about: neither for nor against.
    var unrecorded: [String] = []
    var appearance = 0
    var namesSpecies = false
    var familiarity = 0.0
    /// How closely the record's own wording matches; orders near-equal species and is never evidence.
    var wording = 0.0
    /// What puts "Brown ray" first for "brown ray", though the words fit others as well. Only for the
    /// order: which question is worth asking doesn't depend on it.
    var nameFirst = 0.0
    /// What the follow-up answers count for once compared with the other likely species
    /// (`AnswerWeighing`), less what they count for on their own. 0 without answers.
    var answerBalance = 0.0
    /// An answer that most likely species share never makes one look surer than its own traits do.
    var evidence: Double { contributions.reduce(0) { $0 + $1.value } + min(0, answerBalance) }
    /// What the order uses.
    var total: Double { evidence + max(0, answerBalance) + familiarity + wording + nameFirst + (namesSpecies ? 100 : 0) }
}

/// The constants of the evidence model. Each is a stated belief about descriptions, not a
/// fitted weight; Docs/IDENTIFICATION_ENGINE.md gives the reasoning for each.
struct EvidenceWeights: Sendable {
    /// Chance that a diver mentions something the species doesn't show: mistakes, light, records.
    var noise = 0.12
    /// Chance that a stated group ("a ray") is right.
    var groupHit = 0.95, groupNoise = 0.012
    var habitat = 0.5, behavior = 0.55, location = 0.8, depth = 0.6
    var familiarity = 1.0
    /// The most a record's wording can add.
    var wording = 1.0
    /// How much whole-body traits count for a juvenile without a juvenile record.
    var unknownJuvenile = 0.45
    /// Whether a known body colour counts for more than one listed somewhere on the animal.
    var usesBodyColors = true
    /// Whether a colour in a lesser name gives way to a source that puts that colour on a part.
    var namesYieldToParts = true
    /// Whether a main name that says only a colour and a kind of animal, and fits several others of that
    /// kind as well, is a description.
    var sharedNamesDescribe = true
    /// How far the rest of the animal counts for a body colour: whether its tail, its fins and its
    /// markings are recorded in that colour too, or in another.
    var colorProminence = 1.0
    var aloneSame = 0.25, aloneOther = 0.12
    /// How much better a juvenile or other form must fit than the usual look before it is the one
    /// compared, where the diver said nothing about a life stage.
    var otherForm = 0.6
    /// What being known in every language counts for, before any clue: a diver has more likely met
    /// a species many people write about. As much as a record's own "common", and for all species.
    var renown = 1.2
    /// What a record's own "common" or "regular" counts for. Only a handful of records say so; it
    /// used to be the only thing of its kind, and set those before all the others.
    var occurrence = 1.0
    static let standard = EvidenceWeights()
}

/// Compares a description with every profile. For each observation the value is
/// log(chance of saying this about the species / chance of saying it about any species), so
/// - a trait few species have counts for more than one most have,
/// - a recorded difference counts against, gently, and
/// - a trait the record doesn't have counts for nothing either way.
struct SpeciesEvidenceRanker: Sendable {
    var weights = EvidenceWeights.standard

    init(weights: EvidenceWeights = .standard) { self.weights = weights }

    /// `fit` 0...1 is how well the species' recorded trait matches; `share` how common a match is.
    func ratio(fit: Double, share: Double, hit: Double, noise: Double? = nil) -> Double {
        let noise = noise ?? weights.noise
        let value = log((hit * fit + noise * (1 - fit)) / (hit * share + noise * (1 - share)))
        // A loose fit to a rare trait is still a loose fit.
        return value > 0 ? value * min(1, fit * 1.15) : value
    }

    private static let sharedNameFirst = 6.0

    /// Every species with its evidence, best first.
    func rank(_ query: ParsedDescription, index: SpeciesProfileIndex, among candidates: [Int]? = nil, wording: [Int: Double] = [:], balance: [Double] = []) throws -> [SpeciesEvidence] {
        let prepared = Prepared(query: query, index: index, weights: weights)
        let names = nameMatches(query, index: index)
        let words = wordMatches(query, index: index)
        try Task.checkCancellation()
        // Each species is compared on its own, so the cores share the catalogue.
        let results = (candidates ?? Array(index.profiles.indices)).concurrentMap { position -> (SpeciesEvidence, Double) in
            var evidence = score(prepared, profile: index.profiles[position], position: position, index: index)
            if let name = names[position] {
                evidence.namesSpecies = name.isDecisive
                evidence.contributions.append(EvidenceContribution(kind: .name, summary: "the name “\(name.name)”", value: name.value))
            } else if let word = words[position] {
                evidence.contributions.append(EvidenceContribution(kind: .words, summary: "the word “\(word.word)” in its name", value: word.value))
            }
            evidence.wording = (wording[position] ?? 0) * weights.wording
            // Exactly its name and nothing more, so far: it leads the others the words fit, and an answer can change that.
            if names[position]?.isShared == true, balance.isEmpty { evidence.nameFirst = Self.sharedNameFirst }
            if !balance.isEmpty { evidence.answerBalance = balance[position] }
            return (evidence, evidence.total)
        }
        try Task.checkCancellation()
        return results.sorted { a, b in
            if a.1 != b.1 { return a.1 > b.1 }
            return index.profiles[a.0.index].id.uuidString < index.profiles[b.0.index].id.uuidString
        }.map(\.0)
    }

    /// Every species' evidence and familiarity, by position, without names, wording or order.
    func totals(_ query: ParsedDescription, index: SpeciesProfileIndex) throws -> [Double] {
        let prepared = Prepared(query: query, index: index, weights: weights)
        try Task.checkCancellation()
        return Array(index.profiles.indices).concurrentMap { score(prepared, profile: index.profiles[$0], position: $0, index: index).total }
    }

    // MARK: One species

    /// Per-query values that don't depend on the species.
    struct Prepared: Sendable {
        let query: ParsedDescription
        let colorShare: [Double]
        let sizeBackground: Double
        /// Each distinct set of recorded regions against the described places: many records share one.
        let regionFit: [Set<String>: RegionCompatibility]
        let bodyColor: DescribedBodyColor?

        /// For the traits that need nothing worked out beforehand.
        static let none = Prepared()
        private init() { query = ParsedDescription(original: "", normalized: "", observations: []); colorShare = []; sizeBackground = 1; regionFit = [:]; bodyColor = nil }

        init(query: ParsedDescription, index: SpeciesProfileIndex, weights: EvidenceWeights) {
            self.query = query
            bodyColor = DescribedBodyColor(query)
            // The average fit of each described colour over the coloured records.
            colorShare = query.observations.map { item in
                let color: ColorDescription? = switch item.kind { case .color(let value, _, _): value; case .pattern(_, let values, _, _, _): values.first; default: nil }
                guard let color else { return 0 }
                var total = 0.0, count = 0.0
                for profile in index.profiles where profile.appearances[0].hasColors { total += color.fit(profile.appearances[0].colors); count += 1 }
                return (total + 1) / (count + 10)
            }
            var background = 1.0
            for item in query.observations { if case .size(let range) = item.kind {
                let sum = index.logSizes.reduce(0) { $0 + SpeciesEvidenceRanker.sizeProbability(range, logMaximum: $1) }
                background = (sum + 0.5) / Double(index.logSizes.count + 2)
            } }
            sizeBackground = background
            var fits: [Set<String>: RegionCompatibility] = [:]
            for item in query.observations { if case .location(let places) = item.kind {
                let named = places.filter { !$0.hasPrefix("@") }, resolver = RegionCompatibilityResolver()
                if !named.isEmpty { for profile in index.profiles where fits[profile.regions] == nil { fits[profile.regions] = resolver.compatibility(observedRegions: named, supportedRegions: profile.regions) } }
            } }
            regionFit = fits
        }
    }

    /// The body colours of a description taken together, and what else it gives a colour of its
    /// own: "black and white all over" is one statement about two colours.
    struct DescribedBodyColor: Sendable {
        var colors: [ColorDescription] = []
        var extent = ColorExtent.unspecified
        var certainty = 1.0
        /// Parts the diver gave a colour: compared on their own, never again here.
        var parts: Set<BodyRegion> = []
        var hasPatterns = false, hasEdges = false, hasOtherColors = false
        /// The body's is the only colour described, and no marking is. "Yellow, with a yellow tail"
        /// still is; the fins then say as much as they did before the tail was mentioned.
        var isAlone: Bool { !hasOtherColors && !hasPatterns && !hasEdges }

        init?(_ query: ParsedDescription) {
            for item in query.observations where item.isPresent {
                switch item.kind {
                case .color(let color, .body, false):
                    colors.append(color); certainty = min(certainty, item.certainty)
                    if item.extent.rank > extent.rank { extent = item.extent }
                case .color(_, let region, let isEdge): if isEdge { hasEdges = true } else { parts.insert(region) }
                case .pattern: hasPatterns = true
                default: break
                }
            }
            if colors.isEmpty { return nil }
            hasOtherColors = query.observations.contains { item in
                guard item.isPresent, case .color(let color, let region, false) = item.kind, region != .body else { return false }
                return !colors.contains { $0 == color }
            }
        }
        func fit(_ set: ColorSet) -> Double { colors.reduce(0) { max($0, $1.fit(set)) } }
        func describes(_ regions: [BodyRegion]) -> Bool { !parts.isDisjoint(with: regions) }
    }

    private func score(_ prepared: Prepared, profile: SpeciesIdentificationProfile, position: Int, index: SpeciesProfileIndex) -> SpeciesEvidence {
        var result = SpeciesEvidence(index: position)
        result.familiarity = (profile.familiarity + (profile.renown ?? 0) * weights.renown + profile.occurrence * weights.occurrence) * weights.familiarity
        for item in prepared.query.observations { structural(item, prepared, profile, index, &result) }
        // One real form is compared, the best of those the stated life stage allows.
        let stages = prepared.query.lifeStages
        // Another form than the usual one needs a little more to be preferred. Where only the forms
        // are described (a parrotfish's phases), they are what a diver usually sees.
        let hasUsualLook = profile.appearances[0].hasColors || !profile.appearances[0].patterns.isEmpty || !profile.appearances[0].regional.isEmpty || !weights.usesBodyColors
        var best: (index: Int, items: [EvidenceContribution], unrecorded: [String], total: Double)? = nil
        for (offset, appearance) in profile.appearances.enumerated() {
            if let stage = appearance.lifeStage, !stages.isEmpty, !stages.contains(stage) { continue }
            var items: [EvidenceContribution] = [], unrecorded: [String] = []
            for (observation, share) in zip(prepared.query.observations, prepared.colorShare) { look(observation, share, appearance, profile, index, &items, &unrecorded) }
            if let color = prepared.bodyColor, let item = prominence(color, appearance) { items.append(item) }
            if stages.contains(.juvenile), appearance.lifeStage != .juvenile {
                // The main record describes adults; a juvenile may look different.
                items = items.map { EvidenceContribution(kind: $0.kind, summary: $0.summary, value: $0.value * weights.unknownJuvenile, source: $0.source) }
            }
            let total = items.reduce(0) { $0 + $1.value } - (offset > 0 && stages.isEmpty && hasUsualLook ? weights.otherForm : 0) + (offset > 0 && !stages.isEmpty ? 0.3 : 0)
            if best == nil || total > best!.total { best = (offset, items, unrecorded, total) }
        }
        if let best {
            result.appearance = best.index; result.contributions += best.items; result.unrecorded += best.unrecorded
        }
        return result
    }

    /// What each thing described counts for in one ranked species, in the order described: nil where its
    /// record says nothing about it either way.
    func clues(_ query: ParsedDescription, _ item: SpeciesEvidence, _ index: SpeciesProfileIndex) -> [(value: Double, isFromName: Bool)?] {
        let profile = index.profiles[item.index], appearance = profile.appearances[item.appearance]
        return query.observations.map { observation in
            // The shares only scale a value; what is asked here is who is silent, and by how much the leader gained.
            var one = SpeciesEvidence(index: item.index), items: [EvidenceContribution] = [], unrecorded: [String] = []
            switch observation.kind {
            case .color, .pattern: look(observation, Self.usualColorShare, appearance, profile, index, &items, &unrecorded)
            case .size, .location: return (0, false)
            default: structural(observation, Prepared.none, profile, index, &one)
            }
            items += one.contributions
            let value = items.reduce(0) { $0 + $1.value }
            return !(unrecorded + one.unrecorded).isEmpty && value < 0.5 ? nil : (value, items.contains { $0.source == .nameDerived })
        }
    }
    private static let usualColorShare = 0.35

    private static let tailFeatures: Set<AnatomyFeature> = [.forkedTail, .crescentTail, .roundedTail, .pointedTail, .squareTail]

    /// Parts that have one shape or another, where a record of one speaks against the other: how strongly.
    /// What a family is known to have here counts nearly as much as a species' own record of it: a skate
    /// whose record doesn't mention its outline isn't less of a diamond than one whose does.
    /// A round and a diamond-shaped disc shade into each other, and so do a diamond and a wide one.
    private static let alternatives: [AnatomyFeature: [(AnatomyFeature, Double)]] = [
        .roundDisc: [(.wideDisc, 0.9), (.diamondDisc, 0.5)], .diamondDisc: [(.roundDisc, 0.5)], .wideDisc: [(.roundDisc, 0.9)],
        .shortTail: [(.longTail, 0.7), (.whipTail, 0.5)], .longTail: [(.shortTail, 0.7)], .whipTail: [(.shortTail, 0.5)],
        .equalDorsals: [(.smallSecondDorsal, 0.8)], .smallSecondDorsal: [(.equalDorsals, 0.8)],
        .spiralShell: [(.hingedShell, 2), (.earShell, 1)], .hingedShell: [(.spiralShell, 2), (.earShell, 1.5)], .earShell: [(.spiralShell, 1), (.hingedShell, 1.5)],
        // A sea star's number of arms is the plainest thing about it, though a few lose or regrow some.
        .fiveArms: [(.manyArms, 1.5)], .manyArms: [(.fiveArms, 1.5)],
        .longArms: [(.cushion, 1.5), (.shortArms, 0.9)], .shortArms: [(.longArms, 0.9), (.cushion, 0.4)], .cushion: [(.longArms, 1.5), (.shortArms, 0.6)],
        .smoothSkin: [(.longSpines, 1.2), (.bumpySkin, 0.9)], .bumpySkin: [(.smoothSkin, 0.9)],
        .carpet: [(.longTentacles, 1)], .longTentacles: [(.carpet, 1), (.shortTentacles, 0.6)], .shortTentacles: [(.longTentacles, 0.6)], .feathery: [(.carpet, 0.6)],
        // A sea slug has one or the other, and a mantis shrimp smashes or spears.
        .gillPlume: [(.cerata, 1.5)], .cerata: [(.gillPlume, 1.5)], .clubs: [(.spears, 1.2)], .spears: [(.clubs, 1.2)],
    ]
    /// An outline that whole families share: right for the animal, and no sign of which of them it is.
    static let outlines = Set(alternatives.keys.map(\.name) + [ShapeClass.flat.name])
    private static func contradiction(_ feature: AnatomyFeature, _ profile: SpeciesIdentificationProfile) -> Double? {
        guard let others = alternatives[feature] else { return nil }
        let own = profile.features.union(profile.definingFeatures)
        guard !own.contains(FeatureSet(feature)) else { return nil }
        return others.first { own.contains(FeatureSet($0.0)) }?.1
    }

    /// Animals a word is also used for, and how much less it fits them than the ones it is for.
    private static let loosely: [String: (kind: String, cost: Double)] = ["crab": ("hermit crab", 1.2), "shrimp": ("mantis shrimp", 1.2), "lobster": ("mantis shrimp", 2.5)]

    /// Traits all forms of the species share.
    private func structural(_ item: DiverObservation, _ prepared: Prepared, _ profile: SpeciesIdentificationProfile, _ index: SpeciesProfileIndex, _ result: inout SpeciesEvidence) {
        func add(_ kind: EvidenceContribution.Kind, _ summary: String, _ value: Double, _ source: TraitSource? = nil) {
            let scaled = value * item.certainty
            if abs(scaled) > 0.02 { result.contributions.append(EvidenceContribution(kind: kind, summary: item.isPresent ? summary : "no " + summary, value: scaled, source: source)) }
        }
        /// "It wasn't a shark", "no whiskers".
        func denied(_ kind: EvidenceContribution.Kind, _ summary: String, has: Bool, strength: Double, _ source: TraitSource? = nil) { if has { add(kind, summary, -strength, source) } }

        switch item.kind {
        case .group(let id):
            guard let group = MarineGroups.byID[id] else { return }
            let isMember = profile.groups.contains(id)
            guard item.isPresent else { return denied(.group, id, has: isMember, strength: group.isBroad ? 1.5 : 4) }
            if group.isBroad {
                // Divers call sharks and rays fish too.
                let isNearly = id == "fish" && !profile.groups.isDisjoint(with: ["shark", "ray"])
                add(.group, id, isMember ? 0.05 : isNearly ? -0.8 : -4)
                return
            }
            let share = SpeciesProfileIndex.share(index.groupSizes[id] ?? 0, index.profiles.count)
            // A hermit crab is a crab, but divers say "hermit crab" or "in a shell", so the plain word fits
            // it less: "a crab with a brown shell" has a shell of its own.
            // In the same way a mantis shrimp is no shrimp, and is called one, or taken for a small lobster.
            let loosely = Self.loosely[id].flatMap { profile.groups.contains($0.kind) ? $0.cost : nil }, fits = isMember || loosely != nil
            add(.group, fits ? "\(article(id)) \(id)" : id, max(-4.5, ratio(fit: fits ? 1 : 0, share: share, hit: weights.groupHit, noise: weights.groupNoise) - (fits ? loosely ?? 0 : 2.5)), fits ? .recordField : nil)

        case .shape(let shape):
            let recorded = profile.shapes.map { shape.fit($0) }.max(), known = profile.groupShapes.map { shape.fit($0) }.max() ?? 0
            guard item.isPresent else { return denied(.shape, shape.name, has: (recorded ?? 0) >= 0.85, strength: 1.2, .recordField) }
            let share = index.shapeShare[shape] ?? 0.1
            // Named as recorded when that isn't quite the shape described.
            func nearest(_ shapes: Set<ShapeClass>, _ value: Double) -> String {
                guard value > 0, let best = shapes.max(by: { (shape.fit($0), $1.rawValue) < (shape.fit($1), $0.rawValue) }), shape.fit(best) < 0.85 else { return shape.name }
                return best.name
            }
            // Divers' round, flat and tall-and-thin overlap; records mostly list one shape.
            // An unusual shape is rarely said of an animal without it.
            let noise = [.boxy, .leaflike, .lumpy, .flat, .serpentine].contains(shape) ? 0.06 : 0.15
            let byRecord = recorded.map { ratio(fit: $0, share: share, hit: 0.8, noise: noise) }
            let byGroup = known > 0 ? ratio(fit: known, share: share, hit: 0.8, noise: noise) * (shape == .flat && profile.groups.contains("ray") ? 1 : TraitSource.groupKnowledge.trust) : 0  // every ray is flat
            if let byRecord, byRecord >= byGroup || byGroup == 0 { add(.shape, nearest(profile.shapes, byRecord), max(-1.2, byRecord), .recordField) }
            else if byGroup > 0 { add(.shape, nearest(profile.groupShapes, byGroup), byGroup, .groupKnowledge) }
            else if byRecord == nil { result.unrecorded.append("body shape") }

        case .feature(let feature):
            let bit = FeatureSet(feature), share = index.featureShare[feature.rawValue]
            // What a family mostly has gives way to what the species' own record says instead.
            let source: TraitSource? = profile.features.contains(bit) ? (profile.unconfirmedFeatures.contains(bit) ? .unconfirmed : .recordText) : profile.nameFeatures.contains(bit) ? .nameDerived : profile.groupFeatures.contains(bit) && Self.contradiction(feature, profile) == nil ? .groupKnowledge : nil
            guard item.isPresent else { return denied(.feature, feature.name, has: source != nil, strength: source == .groupKnowledge ? 0.6 : 1.4, source) }
            if let source {
                add(.feature, feature.name, min(3, ratio(fit: 1, share: share, hit: 0.8, noise: 0.03)) * (source == .groupKnowledge && (profile.definingFeatures.contains(bit) || Self.alternatives[feature] != nil) ? 0.95 : source.trust), source)
            } else if Self.tailFeatures.contains(feature), profile.knowsTailShape {
                let isNear = feature == .crescentTail && profile.features.contains(FeatureSet(.forkedTail)) || feature == .forkedTail && profile.features.contains(FeatureSet(.crescentTail)) || feature == .roundedTail && profile.features.contains(FeatureSet(.squareTail))
                if !isNear { add(.feature, feature.name, -0.7, .recordField) }
            } else if let strength = Self.contradiction(feature, profile) { add(.feature, feature.name, -strength, .recordText)
            } else { result.unrecorded.append(feature.name) }

        case .size(let range):
            guard let maximum = profile.maximumSize else { result.unrecorded.append("size"); return }
            // A width beside a recorded length, or the reverse, says less: how wide a ray is for its length differs.
            let isAcross = range.basis == .width, isMixed = isAcross != profile.sizeIsWidth
            let trust = (range.basis == .measured ? 1.0 : range.basis == .word ? 0.6 : 0.85) * (isMixed ? 0.5 : 1)
            let probability = Self.sizeProbability(range, logMaximum: log(isAcross && isMixed ? maximum * 0.65 : maximum))
            var value = log((probability + 0.01) / (prepared.sizeBackground + 0.01))
            // Several stages are smaller than the adult the record measures.
            if prepared.query.lifeStages.contains(.juvenile), range.middle < maximum { value = max(value, -0.2) }
            // Longer than a recorded mantle or carapace is what the whole animal is.
            if profile.sizeIsPart { value = min(range.middle > maximum ? max(value, 0) : value, 0.5) }
            add(.size, value >= 0 ? "a size that fits" : "described size", max(-3, min(1.6, value)) * trust * (item.isPresent ? 1 : -0.3), .recordField)

        case .depth(let range):
            guard let depth = profile.depth else { return }
            let middle = (range.lower + range.upper) / 2, slack = 4 + middle * 0.25
            if middle >= depth.lowerBound - slack, middle <= depth.upperBound + slack { add(.depth, "a depth that fits", 0.25 * weights.depth, .recordField) }
            else {
                let distance = middle < depth.lowerBound ? depth.lowerBound - middle : middle - depth.upperBound
                add(.depth, "described depth", -min(1.6, 0.4 + distance / 40) * weights.depth, .recordField)
            }

        case .habitat(let habitat):
            let isRecorded = profile.habitats.contains(habitat) || habitat == "rock" && profile.habitats.contains("reef")
            let isGroup = !isRecorded && profile.groupHabitats.contains(habitat)
            guard item.isPresent else { return }
            let share = index.habitatShare[habitat] ?? 0.02
            // Living in an anemone is what a few species do; most places are only where it was.
            // Anemonefish always do; others are only recorded there, often as juveniles.
            let scale = habitat != "anemone" ? weights.habitat : profile.groupHabitats.contains(habitat) ? 1 : 0.75
            if isRecorded || isGroup {
                add(.habitat, habitat == "anemone" ? "lives with anemones" : "\(habitat) habitat", ratio(fit: 1, share: share, hit: 0.7, noise: 0.15) * scale * (isGroup ? TraitSource.groupKnowledge.trust : 1), isGroup ? .groupKnowledge : .recordField)
            } else if !profile.habitats.isEmpty, !["rock", "wreck", "deep", "shallow", "mud"].contains(habitat) {
                add(.habitat, "\(habitat) habitat", habitat == "anemone" ? -0.6 : -0.3, .recordField)
            }

        case .behavior(let behavior):
            guard item.isPresent else { return }
            let isRecorded = profile.behaviors.contains(behavior), isGroup = profile.groupBehaviors.contains(behavior)
            if isRecorded || isGroup {
                add(.behavior, Self.behaviorName(behavior), min(2.2, ratio(fit: 1, share: index.behaviorShare[behavior] ?? 0.02, hit: 0.6, noise: 0.1)) * weights.behavior * (isRecorded ? 1 : 0.9), isRecorded ? .recordField : .groupKnowledge)
            } else if behavior == "schooling" && profile.behaviors.contains("solitary") || behavior == "solitary" && profile.behaviors.contains("schooling") { add(.behavior, Self.behaviorName(behavior), -0.3, .recordField) }

        case .location(let places):
            guard item.isPresent else { return }
            let areas = Set(places.filter { $0.hasPrefix("@") }.map { String($0.dropFirst()) }), named = places.filter { !$0.hasPrefix("@") }
            var fits: Bool? = nil
            if !areas.isEmpty, !profile.subregions.isEmpty, profile.subregions.contains(where: { $0.contains("Pacific") || $0.contains("Atlantic") || $0.contains("Indian") || $0.contains("Sea") }) { fits = !profile.subregions.isDisjoint(with: areas) }
            if !named.isEmpty {
                switch prepared.regionFit[profile.regions] ?? .unspecified {
                case .compatible: fits = fits ?? true
                case .conflicting: fits = false
                case .unspecified: break
                }
            }
            // A stray is possible and a range can be incomplete: never more than a moderate doubt.
            if let fits { add(.location, fits ? "geographic range" : "described location", (fits ? 0.6 : -2) * weights.location, .recordField) }

        case .color, .pattern: break
        }
    }

    // MARK: Colours and patterns of one form

    private func look(_ item: DiverObservation, _ share: Double, _ look: SpeciesIdentificationProfile.Appearance, _ profile: SpeciesIdentificationProfile, _ index: SpeciesProfileIndex,
                      _ items: inout [EvidenceContribution], _ unrecorded: inout [String]) {
        func add(_ kind: EvidenceContribution.Kind, _ summary: String, _ value: Double, _ source: TraitSource) {
            let scaled = value * item.certainty
            if abs(scaled) > 0.02 { items.append(EvidenceContribution(kind: kind, summary: item.isPresent ? summary : "no " + summary, value: scaled, source: source)) }
        }
        switch item.kind {
        case .color(let color, let region, let isEdge):
            // Records list one to seven colours without saying which stand out: the more
            // listed, the less each one says.
            func certainty(_ colors: ColorSet) -> Double { let count = Double(max(1, colors.colors.count)); return max(0.5, 1.08 / count.squareRoot().squareRoot() / (1 + 0.07 * (count - 1))) }
            let colorCount = Double(max(1, look.colors.colors.count)), hit = certainty(look.colors)
            let listed = color.fit(look.colors)
            // Would the colour still be there, or be missed, without what nobody could check?
            let checked = look.colors.subtracting(look.unconfirmedColors)
            let isUnconfirmed = !look.unconfirmedColors.isEmpty && (listed > 0 ? color.fit(checked) < listed * 0.6 : checked.isEmpty)
            func origin(_ source: TraitSource) -> TraitSource { isUnconfirmed ? .unconfirmed : source }
            if region == .body, !isEdge {
                let named = color.fit(look.nameColors)
                guard item.isPresent else { if listed >= 0.9 { add(.color, color.words, -1.1, .recordField) }; return }
                // A lesser name's colour can be a tail's or a band's. It speaks of the body only where
                // no source says the body is another colour, or puts this one on some part alone.
                let isPart = !look.bodyColors.isEmpty ? color.fit(look.bodyColors) < 0.3 : listed >= 0.75 && colorCount > 1 && !color.main.isDisjoint(with: elsewhere(look))
                if named >= 0.75, !(weights.namesYieldToParts && isPart), named >= listed || colorCount > 2 {
                    add(.color, color.words, max(ratio(fit: named, share: share, hit: 0.9), listed > 0 ? ratio(fit: listed, share: share, hit: hit) : 0) , look.hasColors && listed >= 0.75 && !isUnconfirmed ? .recordField : .nameDerived)
                } else if weights.usesBodyColors, !look.bodyColors.isEmpty, case let own = color.fit(look.bodyColors), own >= listed || listed >= 0.75 {
                    // A source gives the body's own colour: that is what "a yellow fish" means.
                    let isBody = own >= listed * 0.6
                    add(.color, isBody && own > 0 && own < 0.6 ? Self.nearSummary(color, look.bodyColors, nil) : color.words, ratio(fit: isBody ? own : listed * 0.6, share: share, hit: isBody ? certainty(look.bodyColors) : hit), origin(isBody ? .supplement : .recordField))
                } else if look.hasColors {
                    // The record puts this colour only on the tail, a fin or the markings.
                    let isElsewhere = listed >= 0.75 && !color.main.isDisjoint(with: elsewhere(look)) && colorCount > 1
                    add(.color, listed > 0 && listed < 0.6 ? Self.nearSummary(color, look.colors, nil) : color.words, ratio(fit: listed * (isElsewhere ? 0.6 : 1), share: share, hit: hit), origin(.recordField))
                } else if !unrecorded.contains("colours") { unrecorded.append("colours") }
                return
            }
            let summary = isEdge ? "\(color.words) edge on the \(region.name)" : Self.regionalSummary(color.words, region)
            // "Black tips on its fins" is one statement about fins, and a record names them one by one.
            func overlap(_ place: BodyRegion) -> Double {
                let own = place.overlap(region)
                guard own < 1 else { return 1 }
                if (place == .fins) != (region == .fins), Self.finParts.contains(place), Self.finParts.contains(region) { return 0.85 }
                return isEdge && own == 0 && (place == .tail && region == .fins || place == .fins && region == .tail) ? 0.6 : own
            }
            let facts = look.regional.filter { overlap($0.region) > 0 }
            guard item.isPresent else {
                if facts.contains(where: { $0.region.overlap(region) == 1 && color.fit($0.colors) >= 0.9 }) { add(.regionalColor, summary, -1.5, .recordText) }
                return
            }
            var best: (value: Double, source: TraitSource, fact: SpeciesIdentificationProfile.RegionalColor)? = nil
            for fact in facts {
                let overlap = overlap(fact.region) * (fact.isEdge == isEdge ? 1 : 0.6), fit = color.fit(fact.colors)
                // Few species share a given colour on a given part.
                let value = fit >= 0.3 ? ratio(fit: fit * overlap, share: share * 0.2, hit: 0.85, noise: 0.08) * fact.source.trust : (overlap == 1 ? -0.9 : 0)
                if best == nil || value > best!.value { best = (value, fact.source, fact) }
            }
            // "Pale blue band at the base of the dorsal fin" also makes that fin partly pale blue.
            for fact in look.patterns where !fact.colors.isEmpty {
                guard let place = fact.region, case let fit = color.fit(fact.colors), fit >= 0.5 else { continue }
                let overlap = overlap(place) * (fact.kind == .spots ? 0.5 : 0.8)
                let value = ratio(fit: fit * overlap, share: share * 0.2, hit: 0.85, noise: 0.08) * fact.source.trust
                if value > max(0, best?.value ?? 0) { best = (value, fact.source, .init(region: place, colors: fact.colors, isEdge: isEdge, source: fact.source)) }
            }
            // Not recorded for that part: the colour being on the animal at all is a weaker sign.
            let general = look.hasColors ? (listed >= 0.5 ? max(0, ratio(fit: listed, share: share, hit: hit)) * (isEdge ? 0.4 : 0.75) : -0.45) : 0
            if let best, best.0 > max(0, general) || best.0 < 0 && general <= 0 {
                // A near colour is named as the record has it.
                let isNear = best.0 > 0 && color.fit(best.fact.colors) < 0.6
                add(.regionalColor, isNear ? Self.nearSummary(color, best.fact.colors, best.fact.region) : summary, min(best.0, 2.4), best.1); return
            }
            if general > 0 { add(.color, listed >= 0.6 ? "\(color.words) colouring" : Self.nearSummary(color, look.colors, nil), general, origin(.recordField)) }
            else if general < 0 { add(.regionalColor, summary, general, origin(.recordField)) }
            if best == nil { unrecorded.append(summary) }

        case .pattern(let kind, let colors, let region, let orientation, let count):
            let summary = Self.patternSummary(kind, colors, region, orientation, count)
            let known = look.patterns
            guard item.isPresent else {
                // "No markings" is about all of them. One on the belly or the mouth is easily missed.
                if kind == .marks, region == nil {
                    let seen = known.filter { ![.belly, .mouth, .eye].contains($0.region ?? .body) }
                    if !seen.isEmpty { add(.pattern, summary, seen.contains { ($0.region ?? .body) == .body } ? -0.8 : -0.3, .recordField) }
                    return
                }
                let hits = known.filter { kind.fit($0.kind) >= 0.8 && (region == nil || $0.region.map { $0.overlap(region!) > 0 } ?? false) && (colors.isEmpty || $0.colors.isEmpty || colors[0].fit($0.colors) > 0.5) }
                if !hits.isEmpty { add(.pattern, summary, -1.2, .recordField) } else if !known.isEmpty { items.append(EvidenceContribution(kind: .pattern, summary: "no \(kind.name)", value: 0.2 * item.certainty, source: .recordField)) }
                return
            }
            guard !known.isEmpty else {
                // A record with colours and no markings may just not mention them.
                if look.hasColors { add(.pattern, summary, -0.25, .recordField) }
                unrecorded.append(kind.name); return
            }
            let patternShare = index.patternShare[kind] ?? 0.3
            var best = -Double.infinity, bestSource = TraitSource.recordField, bestFact = known[0]
            for fact in known {
                let fit = kind.fit(fact.kind)
                var value = ratio(fit: fit, share: patternShare, hit: 0.75, noise: 0.15)
                if fit >= 0.35 {
                    if let region {
                        if let place = fact.region { let overlap = place.overlap(region); value += overlap > 0 ? 1.4 * overlap : -0.5 } else { value += 0 }
                    } else if fact.region != nil { value -= 0.35 }  // the record's is on one part only
                    if !colors.isEmpty {
                        if !fact.colors.isEmpty {
                            let fits = colors.map { $0.fit(fact.colors) }, mean = fits.reduce(0, +) / Double(fits.count)
                            value += mean >= 0.3 ? ratio(fit: mean, share: 0.25, hit: 0.85, noise: 0.15) : -0.6
                        } else if look.hasColors {
                            let mean = colors.map { $0.fit(look.colors) }.reduce(0, +) / Double(colors.count)
                            value += mean >= 0.5 ? max(0, ratio(fit: mean, share: share, hit: 0.7)) * 0.6 : -0.4
                        }
                    }
                    if let orientation, let recorded = fact.orientation { value += orientation == recorded ? 0.6 : -0.7 }
                    if let count, let recorded = fact.count {
                        let gap = count.overlaps(recorded) ? 0 : min(abs(count.lowerBound - recorded.upperBound), abs(recorded.lowerBound - count.upperBound))
                        value += gap == 0 ? 0.9 : gap == 1 ? 0.2 : -0.5
                    }
                    if fact.source == .nameDerived, value > 0 { value *= fact.source.trust }
                }
                if value > best { best = value; bestSource = fact.source; bestFact = fact }
            }
            // Support is worded by what the record itself says: a spot recorded without its place
            // supports "a black spot", never "a black spot on the tail".
            let place = region.flatMap { region in bestFact.region.flatMap { $0.overlap(region) > 0 ? region : nil } }
            let supported = best <= 0 ? summary : Self.patternSummary(kind, colors.filter { $0.fit(bestFact.colors) >= 0.6 }, place, orientation == bestFact.orientation ? orientation : nil, count.flatMap { count in bestFact.count.flatMap { count.overlaps($0) ? count : nil } })
            add(.pattern, supported, max(-1, min(4, best)), bestSource)
            if best > 0, region != nil, bestFact.region == nil { unrecorded.append("where its \(kind == .spots ? "spots are" : kind == .stripes ? "stripes are" : "markings are")") }
        default: break
        }
    }

    private static let finParts: [BodyRegion] = [.fins, .dorsalFin, .analFin, .pectoralFin, .pelvicFin]

    /// Whether the described body colour is also that of the tail, the fins and the markings.
    /// "A yellow fish" fits one that is yellow to its tail better than one with a blue tail nobody
    /// mentioned, and "completely yellow" fits the second badly. Only what is recorded counts: a
    /// species with no tail colour on record neither gains nor loses.
    func prominence(_ said: DescribedBodyColor, _ look: SpeciesIdentificationProfile.Appearance) -> EvidenceContribution? {
        guard weights.colorProminence > 0, look.hasColors, said.fit(look.bodyColors.isEmpty ? look.colors : look.bodyColors) >= 0.75 else { return nil }
        // What each part in the same colour adds, and each in another takes.
        let (same, other, marking): (Double, Double, Double) = switch said.extent {
        case .whole: (0.55, 0.7, 0.5)
        case .most: (0.3, 0.3, 0)
        // Only where nothing else was coloured: a diver who describes a fin or a band has shown
        // what they looked at, and not mentioning the tail then says little.
        case .unspecified: said.isAlone ? (weights.aloneSame, weights.aloneOther, 0) : (0, 0, 0)
        }
        var value = 0.0, agreeing: [String] = [], differing: [String] = []
        func compare(_ name: String, _ colors: ColorSet) {
            guard !colors.isEmpty else { return }
            let fit = said.fit(colors), others = colors.colors.filter { said.fit(ColorSet($0)) < 0.4 }.count
            if fit >= 0.75, others == 0 { value += same; agreeing.append(name) }
            else if fit < 0.4 { value -= other; differing.append(name) }
        }
        func colors(of parts: [BodyRegion]) -> ColorSet { look.regional.reduce(into: ColorSet()) { if parts.contains($1.region), !$1.isEdge { $0.formUnion($1.colors) } } }
        if !said.describes([.tail]) { compare("tail", colors(of: [.tail])) }
        if !said.describes(Self.finParts) { compare("fins", colors(of: Self.finParts)) }
        if said.extent != .unspecified {
            let others = look.bodyColors.colors.filter { said.fit(ColorSet($0)) < 0.4 }.count
            if !look.bodyColors.isEmpty { value += others == 0 ? same : -other * Double(min(others, 2)) / 2 }
            if marking > 0, !said.hasPatterns, look.patterns.contains(where: { !$0.colors.isEmpty && said.fit($0.colors) < 0.4 }) { value -= marking; differing.append("markings") }
        }
        value *= weights.colorProminence * said.certainty
        guard abs(value) > 0.02 else { return nil }
        let words = said.colors.map(\.words).joined(separator: " and ")
        let summary = value > 0 ? (agreeing.isEmpty ? "\(words) body" : "\(words) \(agreeing.joined(separator: " and ")) too") : said.extent == .unspecified ? "\(words) as its only colour" : "\(words) all over"
        return EvidenceContribution(kind: .color, summary: summary, value: value, source: .supplement)
    }

    /// Colours the record gives only to a part or a marking.
    private func elsewhere(_ look: SpeciesIdentificationProfile.Appearance) -> ColorSet {
        var set = ColorSet()
        for fact in look.regional where [.tail, .tailBase, .dorsalFin, .pectoralFin, .pelvicFin, .analFin, .fins, .eye, .mouth, .mantleEdge, .rhinophores, .gillPlume, .cerata].contains(fact.region) || fact.isEdge { set.formUnion(fact.colors) }
        for fact in look.patterns { set.formUnion(fact.colors) }
        return set
    }

    // MARK: Size

    /// The chance of meeting an individual in this range: most are about 40–90% of the
    /// longest ever recorded, and an estimate under water is easily a third off.
    static func sizeProbability(_ range: MeasuredRange, logMaximum: Double) -> Double {
        let mean = logMaximum - 0.45, spread = 0.48
        let slack = range.basis == .measured ? 1.2 : 1.1
        return normal((log(range.upper * slack) - mean) / spread) - normal((log(max(range.lower / slack, 0.05)) - mean) / spread)
    }
    private static func normal(_ z: Double) -> Double { 0.5 * erfc(-z / 2.0.squareRoot()) }

    // MARK: Names

    /// Species the description names. A name of ordinary trait and group words ("blue tang")
    /// may be a description, so unless it is all that was written it only adds evidence.
    func nameMatches(_ query: ParsedDescription, index: SpeciesProfileIndex) -> [Int: (name: String, isDecisive: Bool, isShared: Bool, value: Double)] {
        let words = query.words.enumerated().flatMap { position, word in (MarineObservationParser.compound(word) ?? [word]).map { (position, $0) } }
        var found: [(range: Range<Int>, key: String, owners: [Int])] = []
        for length in stride(from: min(6, words.count), through: 1, by: -1) {
            for start in 0...(words.count - length) {
                let range = start..<start + length
                if found.contains(where: { $0.range.lowerBound <= range.lowerBound && $0.range.upperBound >= range.upperBound }) { continue }
                if range.contains(where: { query.excludedWords.contains(words[$0].0) }) { continue }
                let key = range.map { words[$0].1 }.joined(separator: " ")
                if let owners = index.names[key], !isBesideAnother(words.map(\.1), before: start) { found.append((range, key, owners)) }
            }
        }
        let ignorable: Set<String> = ["a", "an", "the", ".", ",", "it", "was", "is", "maybe", "i", "saw", "think", "fish", "looked", "like", "in", "on"]
        var result: [Int: (String, Bool, Bool, Double)] = [:]
        for item in found {
            let isPlain = item.range.allSatisfy { MarineVocabulary.lexicon[words[$0].1] != nil }
            let isWhole = words.indices.allSatisfy { item.range.contains($0) || ignorable.contains(words[$0].1) }
            // Two different animals named: neither is certain.
            // One word that is a name to someone ("chunk") is one here only on its own or as "a …".
            let isLoose = item.range.count == 1 && !(item.range.lowerBound > 0 && ["a", "an", "the"].contains(words[item.range.lowerBound - 1].1))
            // "A blue dragon-like slug" resembles one; "clownfish like a small …" still names it.
            let after = words.dropFirst(item.range.upperBound).prefix(2).map(\.1), isResemblance = after.count == 2 && after[0] == "like" && !["a", "an", "the", "this", "that"].contains(after[1])
            let isDecisive = isWhole || !isPlain && !isLoose && !isResemblance
            // "A starfish … like a comet": a likeness to another kind of animal, not the fish of that name.
            let isLikeness = !query.subjectGroups.isEmpty && item.range.lowerBound > 1 && words[..<item.range.lowerBound].suffix(2).contains { $0.1 == "like" }
            for owner in item.owners where !(isLikeness && index.profiles[owner].groups.isDisjoint(with: query.subjectGroups)) && result[owner].map({ !$0.1 }) ?? true {
                // "Brown ray" is a ray's name and also what anyone calls thirty others. It comes first, and stays open.
                let isShared = weights.sharedNamesDescribe && isDecisive && index.plainNames[item.key]?.contains(owner) == true
                let names = isDecisive && !isShared && index.describingNames[item.key]?.contains(owner) != true
                result[owner] = (item.key, names, isShared, names ? 8 : isShared ? 3 : item.range.count > 2 ? 2 : 0.5)
            }
        }
        // "Nembrotha", "a chromodoris something": half of a scientific name leads to all that share it, and settles none.
        let said = words.map(\.1).filter { !ignorable.contains($0) }
        if result.isEmpty, said.count <= 2, let genus = said.first, MarineVocabulary.lexicon[genus] == nil {
            for owner in index.genera[genus] ?? [] { result[owner] = (genus, false, false, 2) }
        }
        return result
    }

    /// "Eating a …", "near a …": the name is of something else.
    private func isBesideAnother(_ words: [String], before start: Int) -> Bool {
        var index = start - 1
        while index >= 0, ["a", "an", "the", "some", "large", "small", "big"].contains(words[index]) { index -= 1 }
        guard index >= 0 else { return false }
        let last = words[index], two = index > 0 ? words[index - 1] + " " + last : last
        return ["near", "following", "eating", "chasing", "riding", "beside", "under", "behind", "than", "cleaning"].contains(last) || ["on to", "next to", "stuck to", "attached to", "clinging to", "wrapped in", "covered in", "covered with", "living in"].contains(two)
    }

    /// Words no rule used that are part of species' names ("napoleon"): weak, capped evidence.
    private func wordMatches(_ query: ParsedDescription, index: SpeciesProfileIndex) -> [Int: (word: String, value: Double)] {
        var result: [Int: (String, Double)] = [:]
        // A nickname in a name ("convict", "leopard") counts beside the pattern it describes.
        let nicknames = query.words.enumerated().filter { !query.excludedWords.contains($0.offset) && Self.nicknames.contains($0.element) }.map(\.element)
        for word in Set(query.unusedWords + nicknames) where word.count > 3 && !MarineVocabulary.everydayWords.contains(word) {
            guard let owners = index.nameWordOwners[word], owners.count <= 60 else { continue }
            let value = min(1.8, log(Double(index.profiles.count + 20) / Double(owners.count + 10)) * 0.3)
            for owner in owners { result[owner] = (result[owner]?.0 ?? word, min(2.2, (result[owner]?.1 ?? 0) + value)) }
        }
        return result
    }

    private static let nicknames: Set<String> = ["convict", "zebra", "leopard", "honeycomb", "tiger", "polka", "maze", "scribbled", "scrawled", "marbled", "leaf", "ribbon", "whale", "trumpet", "sailfin", "thresher", "hammerhead", "crocodile"]

    // MARK: Words

    private func article(_ word: String) -> String { "aeiou".contains(word.first ?? "x") ? "an" : "a" }
    static func behaviorName(_ behavior: String) -> String {
        switch behavior { case "schooling": "seen in schools"; case "solitary": "seen alone"; case "pairs": "seen in pairs"; case "camouflage": "well camouflaged"; case "vertical": "hangs upright"; case "mouthbrooding": "carries eggs in its mouth"; case "mound": "stays by a rubble mound"; case "attacking": "can be aggressive"; case "flying": "glides through the water"; default: behavior }
    }
    /// "Orange tail, close to red": what the record says when it isn't quite what was described.
    static func nearSummary(_ described: ColorDescription, _ recorded: ColorSet, _ region: BodyRegion?) -> String {
        let nearest = recorded.colors.max { described.weights[$0.rawValue] < described.weights[$1.rawValue] }
        let color = nearest?.name ?? described.words
        return (region.map { regionalSummary(color, $0) } ?? color) + ", close to \(described.words)"
    }
    static func regionalSummary(_ color: String, _ region: BodyRegion) -> String {
        switch region { case .side: "\(color) sides"; case .front, .rear, .tailBase: "\(color) \(region.name)"; default: "\(color) \(region.name)" }
    }
    static func patternSummary(_ kind: PatternKind, _ colors: [ColorDescription], _ region: BodyRegion?, _ orientation: PatternOrientation?, _ count: ClosedRange<Int>?) -> String {
        var words: [String] = []
        if let count { words.append(count.lowerBound == count.upperBound ? "\(count.lowerBound)" : count.lowerBound >= 6 ? "many" : "\(count.lowerBound)–\(count.upperBound)") }
        if let orientation, orientation != .ring { words.append(orientation.rawValue) }
        words += colors.count > 1 ? [colors.map(\.words).joined(separator: " and ")] : colors.map(\.words)
        let one = count == 1...1
        let noun = switch kind { case .stripes: one ? "stripe" : "stripes"; case .spots: one ? "spot" : "spots"; case .patches: one ? "patch" : "patches"; case .eyespot: "eye-like spot"; default: kind.name }
        words.append(noun)
        return words.joined(separator: " ") + (region.map { " on the \($0.name)" } ?? "")
    }
}
