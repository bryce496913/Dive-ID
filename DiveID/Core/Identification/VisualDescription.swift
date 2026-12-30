import Foundation

/// What a diver chose in the visual builder. Only the choices are stored, by key; what each
/// means to the engine is worked out from `VisualTraits` every time, so nothing here is text
/// that was "described", and nothing goes through the text parser.
struct VisualDescription: Hashable, Codable, Sendable {
    /// Raw values are stored with saved sightings. A new kind of choice needs a new property:
    /// an older app must still open the file.
    enum Section: String, Codable, CaseIterable, Sendable {
        case animal, shape, colors, markings, features, size, habitat, behavior, depth
    }

    /// Colours of one part. Two are either both there ("blue and yellow") or one the diver
    /// can't settle on ("blue or green"), and the two mean different things to the search.
    struct PartColors: Hashable, Codable, Sendable {
        var colors: [String]
        var isEither = false
    }

    struct Marking: Hashable, Codable, Sendable, Identifiable {
        /// A `VisualTraits.markings` key; one of each.
        let pattern: String
        var colors: [String] = []
        var place: String?
        var count: String?
        var id: String { pattern }
    }

    struct Length: Hashable, Codable, Sendable { let value: Double; let unit: SearchRefinement.LengthUnit }

    /// Kinds of animal. Several mean "one of these".
    var animals: [String] = []
    var shape: String?
    /// By `VisualTraits.parts` key.
    var colors: [String: PartColors] = [:]
    var markings: [Marking] = []
    /// "No obvious markings": noted, and never evidence. Records list faint markings divers don't see.
    var isPlain = false
    var features: [String] = []
    var size: String?
    var length: Length?
    var habitats: [String] = []
    var behaviors: [String] = []
    var depthBand: String?
    var depth: Depth?
    /// Sections the diver marked "Not sure". Never evidence; they aren't asked about later.
    var unsure: Set<Section> = []

    var isEmpty: Bool { self == VisualDescription() }

    func isEmpty(_ section: Section) -> Bool { !unsure.contains(section) && !hasChoice(section) }

    func hasChoice(_ section: Section) -> Bool {
        switch section {
        case .animal: !animals.isEmpty
        case .shape: shape != nil
        case .colors: !colors.isEmpty
        case .markings: !markings.isEmpty || isPlain
        case .features: !features.isEmpty
        case .size: size != nil || length != nil
        case .habitat: !habitats.isEmpty
        case .behavior: !behaviors.isEmpty
        case .depth: depthBand != nil || depth != nil
        }
    }

    // MARK: Choosing

    mutating func clear(_ section: Section) {
        unsure.remove(section)
        switch section {
        case .animal: animals = []
        case .shape: shape = nil
        case .colors: colors = [:]
        case .markings: markings = []; isPlain = false
        case .features: features = []
        case .size: size = nil; length = nil
        case .habitat: habitats = []
        case .behavior: behaviors = []
        case .depth: depthBand = nil; depth = nil
        }
    }

    /// "Not sure" takes the section's choices away; choosing something takes "Not sure" away.
    mutating func toggleUnsure(_ section: Section) {
        let was = unsure.contains(section)
        clear(section)
        if !was { unsure.insert(section) }
    }

    /// Chooses an option, or takes it back when it was chosen.
    mutating func toggle(_ key: String, in section: Section) {
        unsure.remove(section)
        func flip(_ list: inout [String]) { if let index = list.firstIndex(of: key) { list.remove(at: index) } else { list.append(key) } }
        switch section {
        case .animal: flip(&animals)
        case .shape: shape = shape == key ? nil : key
        case .features:
            // A tail has one shape, and a sea star one number of arms.
            if !features.contains(key), let rivals = VisualTraits.exclusive.first(where: { $0.contains(key) }) { features.removeAll(where: rivals.contains) }
            flip(&features)
        case .habitat: flip(&habitats)
        case .behavior:
            // Alone, a pair or a group: one of them.
            if VisualTraits.companyKeys.contains(key), !behaviors.contains(key) { behaviors.removeAll(where: VisualTraits.companyKeys.contains) }
            flip(&behaviors)
        case .size: size = size == key ? nil : key; length = nil
        case .depth: depthBand = depthBand == key ? nil : key; depth = nil
        case .markings:
            if let index = markings.firstIndex(where: { $0.pattern == key }) { markings.remove(at: index) } else { markings.append(Marking(pattern: key)); isPlain = false }
        case .colors: break  // by part: `toggleColor`
        }
    }

    mutating func setLength(_ value: Length?) { length = value; if value != nil { size = nil; unsure.remove(.size) } }
    mutating func setDepth(_ value: Depth?) { depth = value; if value != nil { depthBand = nil; unsure.remove(.depth) } }

    mutating func togglePlain() {
        let was = isPlain
        clear(.markings)
        isPlain = !was
    }

    /// Adds or takes back a colour of a part. Beyond the part's limit the tap does nothing.
    @discardableResult
    mutating func toggleColor(_ key: String, part: String) -> Bool {
        var value = colors[part] ?? PartColors(colors: [])
        if let index = value.colors.firstIndex(of: key) { value.colors.remove(at: index) }
        else if value.colors.count < VisualTraits.colorLimit { value.colors.append(key) } else { return false }
        if value.colors.count < 2 { value.isEither = false }
        unsure.remove(.colors)
        colors[part] = value.colors.isEmpty ? nil : value
        return true
    }
    mutating func setEither(_ isEither: Bool, part: String) { if (colors[part]?.colors.count ?? 0) > 1 { colors[part]?.isEither = isEither } }

    /// Changes one marking's details. Choosing the same place or count again takes it back.
    mutating func update(_ pattern: String, _ change: (inout Marking) -> Void) {
        guard let index = markings.firstIndex(where: { $0.pattern == pattern }) else { return }
        change(&markings[index])
    }
    @discardableResult
    mutating func toggleMarkingColor(_ key: String, pattern: String) -> Bool {
        guard let index = markings.firstIndex(where: { $0.pattern == pattern }) else { return false }
        if let known = markings[index].colors.firstIndex(of: key) { markings[index].colors.remove(at: known); return true }
        guard markings[index].colors.count < VisualTraits.colorLimit else { return false }
        markings[index].colors.append(key)
        return true
    }
}

extension VisualDescription {
    /// Only what was chosen is written, and anything missing reads as not chosen.
    private enum CodingKeys: String, CodingKey { case animals, shape, colors, markings, isPlain, features, size, length, habitats, behaviors, depthBand, depth, unsure }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        animals = try c.decodeIfPresent([String].self, forKey: .animals) ?? []
        shape = try c.decodeIfPresent(String.self, forKey: .shape)
        colors = try c.decodeIfPresent([String: PartColors].self, forKey: .colors) ?? [:]
        markings = try c.decodeIfPresent([Marking].self, forKey: .markings) ?? []
        isPlain = try c.decodeIfPresent(Bool.self, forKey: .isPlain) ?? false
        features = try c.decodeIfPresent([String].self, forKey: .features) ?? []
        size = try c.decodeIfPresent(String.self, forKey: .size)
        length = try c.decodeIfPresent(Length.self, forKey: .length)
        habitats = try c.decodeIfPresent([String].self, forKey: .habitats) ?? []
        behaviors = try c.decodeIfPresent([String].self, forKey: .behaviors) ?? []
        depthBand = try c.decodeIfPresent(String.self, forKey: .depthBand)
        depth = try c.decodeIfPresent(Depth.self, forKey: .depth)
        unsure = Set((try c.decodeIfPresent([String].self, forKey: .unsure) ?? []).compactMap(Section.init(rawValue:)))
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        if !animals.isEmpty { try c.encode(animals, forKey: .animals) }
        try c.encodeIfPresent(shape, forKey: .shape)
        if !colors.isEmpty { try c.encode(colors, forKey: .colors) }
        if !markings.isEmpty { try c.encode(markings, forKey: .markings) }
        if isPlain { try c.encode(true, forKey: .isPlain) }
        if !features.isEmpty { try c.encode(features, forKey: .features) }
        try c.encodeIfPresent(size, forKey: .size)
        try c.encodeIfPresent(length, forKey: .length)
        if !habitats.isEmpty { try c.encode(habitats, forKey: .habitats) }
        if !behaviors.isEmpty { try c.encode(behaviors, forKey: .behaviors) }
        try c.encodeIfPresent(depthBand, forKey: .depthBand)
        try c.encodeIfPresent(depth, forKey: .depth)
        if !unsure.isEmpty { try c.encode(unsure.map(\.rawValue).sorted(), forKey: .unsure) }
    }
}

// MARK: What the choices mean

/// One line of the summary, and how to take it back.
struct VisualChoice: Hashable, Sendable, Identifiable {
    enum Source: Hashable, Sendable {
        case option(VisualDescription.Section, String), color(part: String), marking(String), plain, length, depth, unsure(VisualDescription.Section)
    }
    let source: Source
    let section: VisualDescription.Section
    /// "Blue body", "Black spots on the back".
    let text: String
    /// It makes no sense for the animal chosen, so it is kept and not used.
    var isSetAside = false
    var id: Source { source }
}

extension VisualDescription {
    /// Every choice in the order of the sections, for the summary and a saved sighting.
    var choices: [VisualChoice] {
        func options(_ section: Section, _ keys: [String]) -> [VisualChoice] {
            keys.map { key in
                let option = VisualTraits.option(key, in: section)
                return VisualChoice(source: .option(section, key), section: section, text: option?.label ?? key, isSetAside: option.map { !$0.suits(animals) } ?? false)
            }
        }
        var result = options(.animal, animals) + options(.shape, shape.map { [$0] } ?? [])
        for part in VisualTraits.parts {
            guard let value = colors[part.key] else { continue }
            result.append(VisualChoice(source: .color(part: part.key), section: .colors, text: "\(part.label): \(VisualTraits.names(value.colors, either: value.isEither))", isSetAside: !part.suits(animals)))
        }
        if isPlain { result.append(VisualChoice(source: .plain, section: .markings, text: VisualTraits.plainLabel)) }
        for marking in markings {
            let option = VisualTraits.option(marking.pattern, in: .markings)
            result.append(VisualChoice(source: .marking(marking.pattern), section: .markings, text: VisualTraits.text(marking).sentenceCased, isSetAside: option.map { !$0.suits(animals) } ?? false))
        }
        result += options(.features, features)
        if let length { result.append(VisualChoice(source: .length, section: .size, text: "About \(DiveForm.format(length.value)) \(length.unit.symbol) long")) }
        result += options(.size, size.map { [$0] } ?? []) + options(.habitat, habitats) + options(.behavior, behaviors)
        if let depth { result.append(VisualChoice(source: .depth, section: .depth, text: "At \(DiveForm.format(depth.value)) \(depth.unit == .feet ? "ft" : "m")")) }
        result += options(.depth, depthBand.map { [$0] } ?? [])
        return result + Section.allCases.filter(unsure.contains).map { VisualChoice(source: .unsure($0), section: $0, text: "\($0.title): not sure") }
    }

    mutating func remove(_ source: VisualChoice.Source) {
        switch source {
        case .option(let section, let key): if choices.contains(where: { $0.source == source }) { toggle(key, in: section) }
        case .color(let part): colors[part] = nil
        case .marking(let key): markings.removeAll { $0.pattern == key }
        case .plain: isPlain = false
        case .length: length = nil
        case .depth: depth = nil
        case .unsure(let section): unsure.remove(section)
        }
    }

    /// For a saved sighting and an export: only what was used, one line each.
    var summaryLines: [String] { choices.filter { !$0.isSetAside }.map { "\($0.section.title): \($0.text)" } }

    /// The choices as the engine compares them. Choices that don't suit the animal are left
    /// out, "Not sure" and "No obvious markings" add nothing, and one thing chosen in two
    /// places ("Eel" and "Snake-like") counts once.
    var observations: [DiverObservation] {
        var found: [DiverObservation] = []
        let outline = shape.flatMap { VisualTraits.option($0, in: .shape) }.flatMap { $0.suits(animals) ? $0 : nil }
        // "Crab" already says "crustacean".
        let namesKind = outline?.observations.contains { if case .group = $0.kind { return true }; return false } ?? false
        if !namesKind { found += VisualTraits.animalObservations(animals) }
        found += outline?.observations ?? []
        for part in VisualTraits.parts where part.suits(animals) {
            guard let value = colors[part.key] else { continue }
            found += VisualTraits.observations(value, part)
        }
        for marking in markings where VisualTraits.option(marking.pattern, in: .markings)?.suits(animals) == true { found += VisualTraits.observations(marking, animals) }
        for (section, keys) in [(Section.features, features), (.size, length == nil ? size.map { [$0] } ?? [] : []), (.habitat, habitats), (.behavior, behaviors), (.depth, depth == nil ? depthBand.map { [$0] } ?? [] : [])] {
            for option in keys.compactMap({ VisualTraits.option($0, in: section) }) where option.suits(animals) { found += option.observations }
        }
        if let length {
            let size = length.unit.centimetres(length.value)
            found.append(DiverObservation(kind: .size(.init(lower: size, upper: size, basis: .measured)), phrase: "\(DiveForm.format(length.value)) \(length.unit.symbol) long"))
        }
        if let depth {
            let metres = depth.unit == .feet ? depth.value * 0.3048 : depth.value
            found.append(DiverObservation(kind: .depth(.init(lower: metres, upper: metres, basis: .measured)), phrase: "\(DiveForm.format(depth.value)) \(depth.unit == .feet ? "ft" : "m") deep"))
        }
        var seen = Set<DiverObservation.Kind>()
        return found.filter { seen.insert($0.kind).inserted }
    }

    /// Something here can be compared with a record.
    var hasEvidence: Bool { !observations.isEmpty }

    /// Questions the choices settle whatever they count as. A cave is evidence that the animal
    /// hides and a mask is a head colour, but where it was and what markings it had are still
    /// answered. The rest follows from the evidence (`RefinementTopic.described`).
    var settled: Set<RefinementTopic> {
        var topics: Set<RefinementTopic> = isPlain ? [.markings] : []
        func isUsed(_ key: String, _ section: Section) -> Bool { VisualTraits.option(key, in: section)?.suits(animals) ?? false }
        if !animals.isEmpty { topics.insert(.animal) }
        if let shape, isUsed(shape, .shape) { topics.insert(.shape) }
        if markings.contains(where: { isUsed($0.pattern, .markings) }) { topics.insert(.markings) }
        if habitats.contains(where: { isUsed($0, .habitat) }) { topics.insert(.place) }
        for section in unsure {
            switch section {
            case .animal: topics.formUnion([.animal, .bodyPlan, .armedKind, .homeShell, .headHorns])
            case .shape: topics.formUnion([.shape, .discShape, .slugShape])
            case .colors: topics.formUnion([.bodyColor, .tailColor, .finColor, .finTips, .backFinTip, .tailEdge, .headColor, .limbColor, .hornColor, .edgeColor])
            case .markings: topics.formUnion([.markings, .tailMarks, .limbBands, .tailSpots])
            case .features: topics.formUnion([.backGrowth, .clawKind, .eyeStalks, .tailShape, .snout, .whiskers, .spines, .head, .antennae, .claws, .tailLength, .rough, .backFins, .seeThrough, .shellKind, .skin, .armCount, .armShape, .surface, .tentacles, .tentacleTips, .guests, .clawSize, .hairy])
            case .size: topics.formUnion([.size, .width, .smallSize])
            case .habitat: topics.insert(.place)
            case .behavior: topics.formUnion([.activity, .company])
            case .depth: topics.insert(.depth)
            }
        }
        return topics
    }

    /// Follow-up questions these choices answer.
    var answered: Set<RefinementTopic> {
        var parsed = ParsedDescription()
        parsed.observations = observations
        return settled.union(RefinementTopic.described(in: parsed))
    }

    /// Questions whose answer in `other` is no longer what these choices say, or the reverse.
    func changedTopics(from other: VisualDescription) -> Set<RefinementTopic> {
        let own = Set(observations), old = Set(other.observations)
        var parsed = ParsedDescription()
        parsed.observations = Array(own.subtracting(old))
        var whole = ParsedDescription()
        whole.observations = observations
        return RefinementTopic.suiting(whole, RefinementTopic.described(in: parsed)).union(settled.subtracting(other.settled))
    }
}
