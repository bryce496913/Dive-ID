import Foundation

/// Reads a description into observations, keeping which colour belongs to which part or
/// pattern, what was denied, what was doubtful and what was not seen. Deterministic and
/// offline: phrases come from `MarineVocabulary`, and a few word-order rules join them.
///
/// Species names and features are read by the same rules, so "Yellow tail" in a record and
/// "its tail was yellow" from a diver become the same observation.
struct MarineObservationParser: Sendable {
    typealias Concept = MarineVocabulary.Concept

    /// Words that must never be corrected: those used in the searched catalogue's names.
    var knownWords: Set<String> = []
    /// Words of species' names, by first letter: "napolean" → "napoleon".
    var nameWords: [Character: [[UInt8]]] = [:]

    func parse(_ text: String) -> ParsedDescription { read(text, isRecord: false) }

    /// Reads one phrase of a species record (a name or a distinguishing feature).
    func parseRecordPhrase(_ text: String) -> [DiverObservation] { read(text, isRecord: true).observations }

    // MARK: Units

    /// A matched phrase, an unknown word, or a separator.
    private struct Unit {
        var words: String
        var range: Range<Int>
        var concepts: [Concept]
        var separator: Separator? = nil
        var isPresent = true
        var certainty = 1.0
        var isUnobserved = false
        var isUsed = false

        enum Separator { case comma, end }

        func first<T>(_ pick: (Concept) -> T?) -> T? { for concept in concepts { if let value = pick(concept) { return value } }; return nil }
        var color: ColorDescription? { first { if case .color(let value) = $0 { return value }; return nil } }
        var region: BodyRegion? { first { if case .region(let value) = $0 { return value }; return nil } }
        var pattern: (kind: PatternKind, orientation: PatternOrientation?)? { first { if case .pattern(let kind, let orientation, _) = $0 { return (kind, orientation) }; return nil } }
        var orientation: PatternOrientation? { first { if case .orientation(let value) = $0 { return value }; return nil } }
        var shape: ShapeClass? { first { if case .shape(let value) = $0 { return value }; return nil } }
        var feature: AnatomyFeature? { first { if case .feature(let value) = $0 { return value }; return nil } }
        /// Legs, claws, feelers and arms: features that also have a colour.
        var limb: BodyRegion? { region == nil ? feature.flatMap { MarineObservationParser.limbs[$0] } : nil }
        var group: String? { first { if case .group(let value) = $0 { return value }; return nil } }
        var habitat: String? { first { if case .habitat(let value) = $0 { return value }; return nil } }
        var behavior: String? { first { if case .behavior(let value) = $0 { return value }; return nil } }
        var extent: ColorExtent? { first { if case .extent(let value) = $0 { return value }; return nil } }
        var number: Int? { first { if case .number(let value) = $0 { return value }; return nil } }
        var size: (Double, Double)? { first { if case .size(let a, let b) = $0 { return (a, b) }; return nil } }
        var adjective: MarineVocabulary.Adjective? {
            first { concept in
                switch concept {
                case .adjective(let value): return value
                case .shape(.flat): return .flat
                case .shape(.round): return .round
                default: return nil
                }
            }
        }
        var lifeStage: Bool { concepts.contains { if case .lifeStage = $0 { return true }; return false } }
        func has(_ concept: Concept) -> Bool { concepts.contains(concept) }
        /// Words that add detail to the noun after them.
        var isModifier: Bool { adjective != nil || size != nil || number != nil || orientation != nil || has(.many) || has(.copula) }
        /// "Hole", "cave": a word before it describes the place. Before "sticking out" it describes the animal.
        var isHidingPlace: Bool { behavior == "hiding" && ["hole", "crevice", "crack", "cave", "ledge", "overhang"].contains(words) }
        var isFiller: Bool { separator == nil && (has(.skip) || has(.copula) || has(.uncertain)) }
    }

    private func read(_ text: String, isRecord: Bool) -> ParsedDescription {
        var result = ParsedDescription()
        result.original = text
        var tokens = DescriptionNormalizer.tokens(text)
        if !isRecord {
            for index in tokens.indices where tokens[index].isWord {
                let isKnown = { (word: String) in MarineVocabulary.phraseWords.contains(word) || knownWords.contains(word) || Self.compound(word) != nil }
                guard let fixed = DescriptionNormalizer.corrected(tokens[index].word, isKnown: isKnown) ?? correctedName(tokens[index].word, isKnown: isKnown) else { continue }
                result.corrections.append("\(tokens[index].word) → \(fixed)")
                tokens[index].word = fixed
            }
        }
        result.normalized = tokens.map(\.word).joined(separator: " ")
        // Compounds ("yellowtail", "twospot") are read as their parts; name matching keeps them whole.
        result.words = tokens.map { $0.isWord ? $0.word : "." }
        var words: [(token: DescriptionNormalizer.Token, position: Int)] = []
        for (position, token) in tokens.enumerated() {
            if token.isWord, MarineVocabulary.lexicon[token.word] == nil, let parts = Self.compound(token.word) {
                words += parts.map { (DescriptionNormalizer.Token(word: $0), position) }
            } else { words.append((token, position)) }
        }
        if !isRecord { Self.readHalves(&words) }

        var consumed = Set<Int>()
        if !isRecord { readMeasurements(words, &consumed, &result) }
        readLocations(words, &consumed, &result, isRecord: isRecord)
        var units = makeUnits(words, consumed: consumed)
        let kind = isRecord ? nil : Self.adapt(&units)
        markScopes(&units)
        readColorsAndPatterns(&units, &result, isRecord: isRecord)
        readModifiers(&units, &result, isRecord: isRecord)
        readGroups(&units, &result)
        readRemaining(&units, &result)
        for unit in units where unit.isUnobserved && !unit.concepts.isEmpty && !unit.has(.unobserved) && !unit.isFiller && unit.separator == nil {
            result.unobserved.append(unit.words)
        }
        result.unusedWords = units.filter { $0.separator == nil && $0.concepts.isEmpty && Double($0.words) == nil }.map(\.words)
        result.excludedWords = Set(units.filter { !$0.isPresent || $0.isUnobserved }.flatMap { unit in unit.range.map { words[$0].position } })
        if !isRecord { Self.readOutline(&result) }
        if let kind { Self.readParts(kind, units, &result) }
        else if !isRecord, let home = result.observations.first(where: { $0.kind == .feature(.borrowedShell) }), !result.subjectGroups.contains("crab") {
            // "A creature moving in a shell" can be a sea snail as well.
            result.observations.append(DiverObservation(kind: .feature(.shell), isPresent: home.isPresent, certainty: home.certainty, phrase: home.phrase))
        }
        result.observations = Self.merged(result.observations)
        return result
    }

    /// "Purple in front and yellow behind" is a purple front half and a yellow rear half. Only where both are
    /// said, each right after a colour: "a black bar in front of the tail" is a place, not a half.
    private static func readHalves(_ words: inout [(token: DescriptionNormalizer.Token, position: Int)]) {
        func isColor(_ index: Int) -> Bool {
            guard words.indices.contains(index), let concepts = MarineVocabulary.lexicon[words[index].token.word] else { return false }
            return concepts.contains { if case .color = $0 { true } else { false } }
        }
        func ends(_ index: Int) -> Bool { !words.indices.contains(index) || !words[index].token.isWord || ["and", "but", "with"].contains(words[index].token.word) }
        guard let front = words.indices.first(where: { words[$0].token.word == "in" && isColor($0 - 1) && words.indices.contains($0 + 1) && words[$0 + 1].token.word == "front" && ends($0 + 2) }) else { return }
        for index in words.indices where ends(index + 1) {
            let isRear = words[index].token.word == "behind" && isColor(index - 1)
                || ["back", "rear"].contains(words[index].token.word) && index >= 3 && words[index - 1].token.word == "the" && words[index - 2].token.word == "at" && isColor(index - 3)
            guard isRear else { continue }
            words[index].token.word = "rear"
            words[front].token.word = "front"
            words[front + 1].token.word = "half"
            return
        }
    }

    /// "Diamond shaped", "a round ray", "a bumpy sea cucumber": words that mean a fish's outline from the
    /// side, and something of their own for an animal that is flat or soft.
    private static func readOutline(_ result: inout ParsedDescription) {
        let kinds = result.observations.compactMap { item -> String? in if item.isPresent, case .group(let id) = item.kind { return id }; return nil }
        let isRay = kinds.contains(where: MarineGroups.isDiscShaped), isSoft = kinds.contains { ["octopus", "cuttlefish", "sea cucumber", "starfish"].contains($0) || MarineGroups.slugs.contains($0) }
        // "A squid looking thing" may well not be one.
        for (position, item) in result.observations.enumerated() {
            guard item.isPresent, case .group = item.kind, result.normalized.contains("\(item.phrase) looking ") else { continue }
            result.observations[position].certainty = min(item.certainty, 0.6)
        }
        // A ray's "fat tail" is no outline of a tail fin: it is thick.
        if isRay { result.observations.removeAll { $0.kind == .feature(.roundedTail) } }
        for item in result.observations {
            guard case .shape(let shape) = item.kind else { continue }
            let words = Set(item.phrase.split(separator: " "))
            let feature: AnatomyFeature? = if shape == .flat, !words.isDisjoint(with: ["diamond", "kite"]), isRay || kinds.isEmpty { .diamondDisc }
                else if isRay, shape == .round || !words.isDisjoint(with: ["disc", "disk", "oval"]) { .roundDisc }
                else if isSoft, !words.isDisjoint(with: ["bumpy", "warty", "knobbly", "lumpy"]) { .bumpySkin } else { nil }
            // One word, one clue: a ray's "round" is its disc, not also a round fish's body.
            if feature != nil, isRay { result.observations.removeAll { $0.kind == item.kind } }
            if let feature { result.observations.append(DiverObservation(kind: .feature(feature), isPresent: item.isPresent, certainty: item.certainty, phrase: item.phrase)) }
        }
    }

    // MARK: Words that depend on the animal

    /// Animals whose parts go by everyday words that mean something else on a fish.
    private enum Kind { case star, anemone, hermit, slug, mantis }

    /// Where an anemone is what was seen: "green anemone with bubble tips", not "a fish in an anemone".
    /// Most descriptions that name one are of a fish, so it has to come before any other animal.
    private static func anemone(_ units: [Unit]) -> Int? {
        guard let index = units.firstIndex(where: { $0.group != nil && !($0.group == "coral") }), units[index].group == "sea anemone", units[index].isPresent, !units[index].isUnobserved else { return nil }
        // "On an anemone", "with anemones": a place, or something it carries.
        var before = index - 1
        while before >= 0, units[before].separator == nil {
            let unit = units[before]
            if unit.has(.place) || unit.has(.other) || unit.has(.like) || unit.words == "with" { return nil }
            before -= 1
        }
        if units[..<index].contains(where: { $0.has(.animalNoun) }) { return nil }
        // "Anemone shrimp", "anemone, orange fish": the other animal is the one described.
        for (position, unit) in units.enumerated().dropFirst(index + 1) {
            guard let id = unit.group, !sceneGroups.contains(id) else { continue }
            let isGuest = units[(index + 1)..<position].contains { $0.words == "with" || $0.words == "where" || $0.words == "that" || $0.has(.other) || $0.has(.place) }
                || units.dropFirst(position + 1).contains { $0.words == "in" || $0.words == "inside" || $0.words == "live" || $0.words == "living" }
            if !isGuest { return nil }
        }
        return index
    }

    /// "Purple star with skinny arms": divers leave out "fish". Only where no other animal is named and
    /// the word isn't part of a marking or a likeness ("star pattern", "like a star").
    private static func nameStar(_ units: inout [Unit]) {
        guard let index = units.firstIndex(where: { $0.words == "star" && $0.isPresent }), !units[..<index].contains(where: { $0.has(.animalNoun) }) else { return }
        // "Eating mussels" names no other subject.
        var isOther = false
        for unit in units {
            if unit.has(.other) { isOther = true; continue }
            if !isOther, let id = unit.group, !sceneGroups.contains(id) { return }
            if !unit.isModifier, !unit.has(.skip), unit.color == nil { isOther = false }
        }
        if index + 1 < units.count, units[index + 1].separator == nil, units[index + 1].pattern != nil || units[index + 1].region != nil || units[index + 1].has(.shaped) { return }
        var before = index - 1
        while before >= 0, units[before].separator == nil {
            if units[before].has(.like) || units[before].has(.place) || units[before].has(.other) || units[before].words == "with" { return }
            before -= 1
        }
        units[index].concepts = [.group("starfish")]
    }

    /// A crab "in a shell" lives in one it found: a hermit crab. "With a hard shell" is any crab.
    private static func nameHermit(_ units: inout [Unit]) {
        guard let crab = units.firstIndex(where: { $0.group != nil }), units[crab].group == "crab", units[crab].isPresent else { return }
        let isHome = units.indices.contains { index -> Bool in
            if units[index].has(.feature(.borrowedShell)) { return units[index].isPresent }
            guard units[index].feature == .shell, units[index].isPresent else { return false }
            var before = index - 1
            while before > crab, units[before].separator == nil, units[before].words != "in", units[before].words != "inside", units[before].has(.skip) || units[before].isModifier || units[before].color != nil || units[before].concepts.isEmpty { before -= 1 }
            return before > crab && ["in", "inside"].contains(units[before].words)
        }
        if isHome { units[crab].concepts = [.group("hermit crab")] }
    }

    // What divers call the parts of a sea slug, whose real names few know.
    private static let slugHorns: Set<String> = ["horn", "horned", "ear", "bunny ear", "rabbit ear", "antenna", "antennae", "feeler", "antler", "stalk", "rhinophore", "eye stalk"]
    private static let slugTufts: Set<String> = ["gill", "tuft", "feather", "feathery", "plume", "fluff", "fluffy", "flower", "pompom", "rosette", "bush", "tree"]
    private static let slugFingers: Set<String> = ["finger", "tentacle", "projection", "growth", "tassel", "frond", "noodle", "spike", "spine", "spiky", "appendage", "outgrowth", "arm", "leg"]
    private static let slugFrills: Set<String> = ["frilly", "frilled", "ruffled", "ruffle", "ruffly", "frill", "skirt", "wavy", "flap"]
    private static let slugEdges: Set<String> = ["edge", "edged", "edging", "border", "bordered", "margin", "margined", "rim", "rimmed", "trim", "trimmed", "outline", "outlined", "fringe", "frilly edge", "wavy edge"]
    private static let bumps: Set<String> = ["bump", "knob", "wart", "lump", "nodule", "tubercle", "stud", "papilla", "papillae", "pimple"]

    /// A sea slug, named or not: only they have a tuft of gills or finger-like growths on their backs.
    private static func isSlug(_ first: String?, _ units: [Unit]) -> Bool {
        if let first { return MarineGroups.slugs.contains(first) }
        return units.contains { $0.region == .rhinophores || $0.feature == .gillPlume || $0.feature == .cerata }
    }
    /// A mantis shrimp, or a "shrimp" with what only those have.
    private static func isMantis(_ first: String?, _ units: [Unit]) -> Bool {
        if first == "mantis shrimp" { return true }
        guard first == nil || ["shrimp", "lobster", "crustacean"].contains(first) else { return false }
        return units.contains { $0.feature == .clubs || $0.feature == .spears || first != nil && ["club", "glove", "spear", "sword"].contains($0.words) }
    }

    /// "Big" and "tiny" for an animal of a few centimetres.
    private static func resize(_ units: inout [Unit], _ sizes: [(like: String, Double, Double)]) {
        for index in units.indices where units[index].size != nil {
            guard let own = sizes.first(where: { size in MarineVocabulary.lexicon[size.like]!.contains { if case .size(let low, let high) = $0 { return units[index].size! == (low, high) }; return false } }) else { continue }
            units[index].concepts = units[index].concepts.map { if case .size = $0 { return .size(own.1, own.2) }; return $0 }
        }
    }

    /// Gives words the meaning they have for the animal named: a starfish's "legs" are its arms, and
    /// an anemone's "feelers" its tentacles.
    private static func adapt(_ units: inout [Unit]) -> Kind? {
        nameStar(&units); nameHermit(&units)
        let first = units.first { unit in unit.group.map { !sceneGroups.contains($0) } ?? false }?.group
        let kind: Kind? = anemone(units) != nil ? .anemone : first == "starfish" ? .star : first == "hermit crab" ? .hermit : isSlug(first, units) ? .slug : isMantis(first, units) ? .mantis : nil
        switch kind {
        case .star:
            for index in units.indices {
                switch units[index].words {
                case "leg", "finger", "limb", "tentacle", "point", "little leg": units[index].concepts = [.feature(.arms)]
                case "middle", "center", "centre", "disc", "disk", "central disc", "central disk": units[index].concepts = [.region(.disc)]
                case "bump", "knob", "wart", "lump", "nodule", "tubercle", "stud", "plate", "tile", "horn", "scale": units[index].concepts = [.pattern(.spots, nil, nil)]
                case "smooth", "leathery", "velvety", "soft": units[index].concepts = [.feature(.smoothSkin)]
                case "bristle": units[index].concepts = [.feature(.longSpines)]
                case "cushion", "pillow", "pincushion", "pentagon", "webbed": units[index].concepts = [.feature(.cushion)]
                default: break
                }
            }
        case .anemone:
            for index in units.indices {
                switch units[index].words {
                case "feeler", "finger", "arm", "stinging tentacle": units[index].concepts = [.feature(.arms)]
                case "column", "stalk", "trunk", "stem", "foot", "base": units[index].concepts = [.region(.column)]
                case "middle", "center", "centre", "mouth", "disc", "disk", "oral disc": units[index].concepts = [.region(.disc)]
                case "bead", "beadlet", "wart", "bump": units[index].concepts = [.pattern(.spots, nil, nil)]
                default: break
                }
            }
        case .hermit:
            for index in units.indices {
                switch units[index].words {
                case "arm": units[index].concepts = [.feature(.claws)]
                case "bristle", "bristly", "hair": units[index].concepts = [.feature(.hairy)]
                default: break
                }
            }
        case .slug:
            for index in units.indices {
                let word = units[index].words, next = index + 1 < units.count ? units[index + 1].words : ""
                if slugHorns.contains(word) { units[index].concepts = [.region(.rhinophores)] }
                // "Feathery horns" are horns, and a back that is fluffy all over is covered in growths, not one tuft.
                else if slugTufts.contains(word) { units[index].concepts = slugHorns.contains(next) ? [.skip] : [.region(["fluffy", "feathery"].contains(word) && next == "back" ? .cerata : .gillPlume)] }
                else if slugFingers.contains(word) || word == "spike on its back" || units[index].feature == .longSpines { units[index].concepts = [.region(.cerata)] }
                // "Orange tipped cerata", "white feathers on its back": the part has a colour as well as being there.
                else if units[index].feature == .cerata { units[index].concepts = [.region(.cerata)] }
                else if units[index].feature == .gillPlume { units[index].concepts = [.region(.gillPlume), .feature(.gillPlume)] }
                else if bumps.contains(word) { units[index].concepts = [.pattern(.spots, nil, nil)] }
                else if slugEdges.contains(word) { units[index].concepts = [.region(.mantleEdge)] }
                else if slugFrills.contains(word) { units[index].concepts = [.feature(.frill)] }
                else {
                    switch word {
                    case "mantle", "foot", "body", "back": if slugEdges.contains(next) { units[index].concepts = [.skip] } else if word == "mantle" { units[index].concepts = [.region(.back)] } else if word == "foot" { units[index].concepts = [.region(.mantleEdge)] }
                    case "smooth": units[index].concepts = [.feature(.smoothSkin)]
                    case "oval", "round", "oval shaped": units[index].concepts = [.shape(.flat)]
                    default: break
                    }
                }
            }
            resize(&units, [("tiny", 0.3, 2.5), ("small", 0.8, 5), ("big", 7, 40), ("huge", 15, 60)])
        case .mantis:
            for index in units.indices {
                switch units[index].words {
                case "club", "glove", "hammer", "fist", "mallet", "boxer", "smasher": units[index].concepts = [.feature(.clubs)]
                case "spear", "sword", "scythe", "comb", "harpoon", "blade", "knife", "saw", "spearer": units[index].concepts = [.feature(.spears)]
                case "arm", "front leg", "front arm", "front claw", "front limb", "dactyl": units[index].concepts = [.region(.claws)]
                case "fan", "tail fan", "fan tail", "fan shaped tail", "uropod", "telson": units[index].concepts = [.region(.tail)]
                case "paddle", "ear", "flap", "antennal", "scale", "eyebrow", "eyelash": units[index].concepts = [.region(.antennae)]
                default: break
                }
            }
            resize(&units, [("tiny", 1, 5), ("small", 2, 9), ("big", 13, 40), ("huge", 20, 50)])
        case nil: break
        }
        return kind
    }

    /// What the parts of a sea star, an anemone or a hermit crab were like, once the rest is read.
    private static func readParts(_ kind: Kind, _ units: [Unit], _ result: inout ParsedDescription) {
        func add(_ feature: AnatomyFeature, _ unit: Unit, _ phrase: String) {
            guard !unit.isUnobserved, !result.observations.contains(where: { $0.kind == .feature(feature) }) else { return }
            result.observations.append(DiverObservation(kind: .feature(feature), isPresent: unit.isPresent, certainty: unit.certainty, phrase: phrase))
        }
        func drop(_ test: (DiverObservation) -> Bool) { result.observations.removeAll(where: test) }
        /// The words just before a part that say how many there are and what they are like.
        func described(_ index: Int) -> [Unit] {
            var found: [Unit] = [], before = index - 1
            while before >= 0, units[before].separator == nil, units[before].isModifier || units[before].color != nil || units[before].has(.skip) || units[before].has(.and) || units[before].shape != nil || units[before].pattern != nil || units[before].has(.many)
                || ["wavy", "snaky", "see", "through", "smooth", "webbed", "stiff"].contains(units[before].words) || units[before].feature == .transparent || units[before].feature == .smoothSkin || Int(units[before].words) != nil || larger[units[before].words] != nil { found.append(units[before]); before -= 1 }
            return found
        }
        func isLong(_ words: [Unit]) -> Bool { words.contains { $0.adjective == .long || $0.adjective == .thin || $0.shape == .elongated || $0.shape == .serpentine } }
        func isShort(_ words: [Unit]) -> Bool { words.contains { $0.adjective == .short || $0.adjective == .thick || $0.adjective == .blunt || $0.words == "fat" || $0.words == "chubby" } }

        if kind == .slug {
            for unit in units {
                if slugTufts.contains(unit.words), let region = unit.region { add(region == .cerata ? .cerata : .gillPlume, unit, unit.words) }
                else if unit.feature == .gillPlume { add(.gillPlume, unit, unit.words) }
                else if unit.region == .cerata { add(.cerata, unit, unit.words) }
                else if bumps.contains(unit.words) { add(.bumpySkin, unit, unit.words) }
                else if slugFrills.contains(unit.words) || unit.words == "frilly edge" || unit.words == "wavy edge" { add(.frill, unit, unit.words) }
            }
            // Nothing else has these parts, so they name the animal nearly as well as its name does.
            if result.subjectGroups.isEmpty, let unit = units.first(where: { $0.isPresent && ($0.region == .rhinophores || $0.region == .gillPlume || $0.feature == .gillPlume || $0.feature == .cerata) }) {
                result.observations.append(DiverObservation(kind: .group("sea slug"), certainty: 0.8, phrase: unit.words)); result.subjectGroups.append("sea slug")
            }
            // "With a yellow edge" is the edge of its mantle: it has no fins.
            for (position, item) in result.observations.enumerated() {
                guard case .color(let color, let region, let isEdge) = item.kind, region == .mantleEdge || region == .fins && isEdge else { continue }
                result.observations[position].kind = .color(color, region: .mantleEdge, edge: false)
            }
            return
        }
        if kind == .mantis {
            // Every mantis shrimp has these, so they say no more than its name.
            if result.subjectGroups.contains("mantis shrimp") { drop { item in [.claws, .legs, .antennae, .shell].contains { item.kind == .feature($0) } } }
            return
        }
        if kind != .hermit {
            for (index, unit) in units.enumerated() where unit.feature == .arms {
                let words = described(index), phrase = (words.reversed().filter { !$0.isFiller }.map(\.words) + [unit.words]).joined(separator: " ")
                if kind == .star {
                    if let count = words.compactMap({ $0.number ?? Int($0.words) ?? larger[$0.words] }).first {
                        if count > 5 { add(.manyArms, unit, phrase) } else if count == 5 { add(.fiveArms, unit, phrase) }
                    } else if words.contains(where: { $0.has(.many) }) { add(.manyArms, unit, phrase) }
                    if isLong(words) { add(.longArms, unit, phrase) } else if isShort(words) { add(.shortArms, unit, phrase) }
                    // "No arms", "hardly any arms": the shape of a cushion star, not a star without arms.
                    if !unit.isPresent || ["hardly any", "barely any", "almost no"].contains(where: { result.normalized.contains("\($0) \(unit.words)") }) {
                        result.observations.append(DiverObservation(kind: .feature(.cushion), certainty: unit.certainty, phrase: "hardly any arms"))
                    }
                } else if isShort(words) { add(.shortTentacles, unit, phrase) } else if isLong(words) { add(.longTentacles, unit, phrase) }
            }
            // Every one of them has arms or tentacles, so having them tells nothing.
            drop { $0.kind == .feature(.arms) }
            // The words above are about the arms, not the outline of the whole animal.
            drop { item in if case .shape(let shape) = item.kind { return shape == .elongated || shape == .serpentine || shape == .lumpy || shape == .compressed }; return false }
        }
        // "Carpet anemone", "cushion star": the name says what it looks like.
        if kind == .anemone, let carpet = units.first(where: { $0.group == "sea anemone" && $0.words.contains("carpet") }) { add(.carpet, carpet, carpet.words) }
        if kind == .star, let cushion = units.first(where: { $0.group == "starfish" && $0.words.contains("cushion") }) { add(.cushion, cushion, cushion.words) }
        if kind == .star {
            if let bump = units.first(where: { ["bump", "knob", "wart", "lump", "nodule", "tubercle", "stud", "horn"].contains($0.words) }) { add(.bumpySkin, bump, bump.words) }
        }
        if kind == .anemone {
            for unit in units {
                guard let id = unit.group else { continue }
                if ["anemonefish", "fish", "damselfish"].contains(id) { add(.hostsFish, unit, unit.words + " living in it") }
                else if ["shrimp", "crab", "crustacean"].contains(id), unit.isPresent { add(.hostsShrimp, unit, unit.words + " living in it") }
            }
            // The fish's own size, place and habits are not the anemone's.
            drop { $0.kind == .habitat("anemone") }
        }
        // A shell, legs and claws say no more than "hermit crab".
        if kind == .hermit { drop { item in [.borrowedShell, .shell, .legs, .claws].contains { item.kind == .feature($0) } } }
        // "Stuck to a rock" is how they all live, and nothing like a remora's sucker.
        else { drop { $0.kind == .feature(.sucker) } }
    }
    /// Numbers of arms beyond the ten the lexicon has.
    private static let larger: [String: Int] = ["eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16, "twenty": 20, "dozen": 12]

    /// One edit from exactly one word used in the catalogue's names.
    private func correctedName(_ word: String, isKnown: (String) -> Bool) -> String? {
        guard word.count >= 7, let first = word.first, let terms = nameWords[first], !MarineVocabulary.everydayWords.contains(word), !isKnown(word), word.allSatisfy(\.isLetter) else { return nil }
        let letters = Array(word.utf8)
        let close = terms.lazy.filter { abs($0.count - letters.count) <= 1 && DescriptionNormalizer.isOneEdit(letters, $0) }.prefix(2)
        return close.count == 1 ? close.first.map { String(decoding: $0, as: UTF8.self) } : nil
    }

    /// Same observation twice is one observation: repeating "blue" adds nothing.
    static func merged(_ observations: [DiverObservation]) -> [DiverObservation] {
        var result: [DiverObservation] = []
        let observations = joined(observations)
        for (position, item) in observations.enumerated() {
            // "Black vertical bars, like a convict": the second says nothing the first doesn't.
            if observations.enumerated().contains(where: { $0.offset != position && adds(nothing: item, to: $0.element) && ($0.offset < position || !adds(nothing: $0.element, to: item)) }) { continue }
            if let index = result.firstIndex(where: { $0.kind == item.kind && $0.isPresent == item.isPresent }) {
                // "A green moray, all green" is one green, and it covers all of it.
                let extent = [result[index].extent, item.extent].max { $0.rank < $1.rank } ?? .unspecified
                if item.certainty > result[index].certainty { result[index] = item }
                result[index].extent = extent
            } else { result.append(item) }
        }
        return result
    }

    /// "Black and white bands, zebra stripes": one pattern, its colours said first and its
    /// direction after. Read as two it would count twice.
    private static func joined(_ observations: [DiverObservation]) -> [DiverObservation] {
        var result = observations
        for (position, item) in observations.enumerated().reversed() {
            guard item.isPresent, case .pattern(let kind, let colors, nil, let orientation?, nil) = item.kind, colors.isEmpty,
                  let other = result.indices.first(where: { index in
                      guard index != position, result[index].isPresent, case .pattern(kind, _, nil, nil, _) = result[index].kind else { return false }
                      return true
                  }), case .pattern(_, let named, _, _, let count) = result[other].kind else { continue }
            result[other].kind = .pattern(kind, colors: named, region: nil, orientation: orientation, count: count)
            result[other].certainty = min(result[other].certainty, item.certainty)
            result.remove(at: position)
        }
        return result
    }

    private static func adds(nothing item: DiverObservation, to other: DiverObservation) -> Bool {
        guard item.isPresent, other.isPresent, item != other, case .pattern(let kind, let colors, let region, let orientation, let count) = item.kind,
              case .pattern(let otherKind, let otherColors, let otherRegion, let otherOrientation, let otherCount) = other.kind else { return false }
        return (kind == otherKind || kind == .marks) && (colors.isEmpty || colors == otherColors) && (region == nil || region == otherRegion)
            && (orientation == nil || orientation == otherOrientation) && (count == nil || count == otherCount)
    }

    private func makeUnits(_ words: [(token: DescriptionNormalizer.Token, position: Int)], consumed: Set<Int>) -> [Unit] {
        var units: [Unit] = [], index = 0
        while index < words.count {
            let token = words[index].token
            if !token.isWord {
                units.append(Unit(words: token.word, range: index..<index + 1, concepts: [], separator: token.isComma ? .comma : .end)); index += 1; continue
            }
            if consumed.contains(index) { index += 1; continue }
            var matched = false
            var length = min(MarineVocabulary.longestPhraseStarting[token.word] ?? 0, words.count - index)
            while length >= 1 {
                let span = index..<index + length
                if span.allSatisfy({ words[$0].token.isWord && !consumed.contains($0) }) {
                    let key = span.map { words[$0].token.word }.joined(separator: " ")
                    if let concepts = MarineVocabulary.lexicon[key] {
                        units.append(Unit(words: key, range: span, concepts: concepts)); index += length; matched = true; break
                    }
                }
                length -= 1
            }
            if !matched {
                let value = Int(token.word).map { [Concept.number($0)] } ?? []
                units.append(Unit(words: token.word, range: index..<index + 1, concepts: value)); index += 1
            }
        }
        return units
    }

    // MARK: Compounds

    private static let prefixes: [String] = {
        let colors = ["black", "blue", "brown", "gray", "green", "olive", "orange", "red", "silver", "white", "yellow", "pink", "purple", "gold", "golden", "violet", "dark", "pale", "scarlet"]
        let numbers = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
        let forms = ["long", "short", "big", "large", "small", "thick", "blunt", "sharp", "round", "flat", "high", "many", "half", "ring", "spot", "bar", "band", "stripe"]
        return (colors + numbers + forms).sorted { $0.count > $1.count }
    }()
    private static let prefixesByLetter = Dictionary(grouping: prefixes) { $0.utf8.first! }
    private static let suffixes: Set<String> = {
        Set(MarineVocabulary.lexicon.compactMap { key, concepts -> String? in
            guard !key.contains(" "), key.count >= 3 else { return nil }
            return concepts.contains { if case .region = $0 { return true }; if case .pattern = $0 { return true }; if case .edge = $0 { return true }; if case .feature = $0 { return true }; return false } ? key : nil
        })
    }()
    private static let notCompounds: Set<String> = ["silverside", "bigeye", "flathead", "roundhead", "blueline", "greeneye", "hardhead"]

    /// "Yellowtail" → yellow, tail. Nil unless both parts are terms.
    static func compound(_ word: String) -> [String]? {
        guard word.count >= 6, !notCompounds.contains(word) else { return nil }
        for prefix in prefixesByLetter[word.utf8.first!] ?? [] where word.hasPrefix(prefix) {
            let rest = String(word.dropFirst(prefix.count))
            if suffixes.contains(rest) { return [prefix, rest] }
        }
        return nil
    }

    // MARK: Negation, doubt, and what was not seen

    private func markScopes(_ units: inout [Unit]) {
        var negated = false, sawContent = false, certainty = 1.0, unobserved = false, clauseStart = 0
        func isDoubtful(_ unit: Unit) -> Double {
            ["sort of", "kind of", "kinda", "sorta", "slightly", "a bit", "almost", "quite", "a little bit", "roughly", "some kind of", "some sort of"].contains(unit.words) ? 0.8 : 0.5
        }
        for index in units.indices {
            let unit = units[index]
            if unit.separator != nil || unit.has(.stop) {
                negated = false; certainty = 1; unobserved = false; sawContent = false; clauseStart = index + 1
                continue
            }
            if unit.has(.and) { negated = false; continue }
            if unit.has(.negator) { negated = true; sawContent = false; continue }
            if unit.has(.rather) { negated = true; sawContent = false; continue }
            if unit.has(.unobserved) { unobserved = true; continue }
            if unit.has(.uncertain) {
                certainty = min(certainty, isDoubtful(unit))
                // "A baby angelfish, I think": the doubt is about what came before it.
                let following = units[(index + 1)...].first { !$0.isFiller }
                if following == nil || following?.separator != nil, index > clauseStart {
                    for earlier in clauseStart..<index { units[earlier].certainty = min(units[earlier].certainty, isDoubtful(unit)) }
                }
                continue
            }
            // "It wasn't brown it was blue": a new statement ends the denial.
            if negated, sawContent, ["it", "there", "i"].contains(unit.words) { negated = false }
            units[index].isPresent = !negated
            units[index].certainty = min(unit.certainty, certainty)
            units[index].isUnobserved = unobserved
            if !unit.isFiller, !unit.concepts.isEmpty { sawContent = true }
        }
    }

    // MARK: Colours, patterns and where they are

    private func readColorsAndPatterns(_ units: inout [Unit], _ result: inout ParsedDescription, isRecord: Bool) {
        func observe(_ kind: DiverObservation.Kind, _ source: Unit, _ phrase: Range<Int>, _ extent: ColorExtent = .unspecified) {
            guard !source.isUnobserved else { return }
            // "Not completely black" is mostly black, not a denial of black.
            let isPartly = !source.isPresent && extent != .unspecified, extent = isPartly ? ColorExtent.unspecified : extent
            result.observations.append(DiverObservation(kind: kind, isPresent: source.isPresent || isPartly, certainty: isPartly ? min(source.certainty, 0.8) : source.certainty,
                                                        phrase: units[phrase].filter { $0.separator != .end }.map(\.words).joined(separator: " "), extent: extent))
        }
        /// "Back of its tail", "side of the head": the part it belongs to.
        func partNamed(after index: Int) -> Int? {
            guard [.back, .side, .front, .rear].contains(units[index].region), index + 1 < units.count, units[index + 1].words == "of" else { return nil }
            var next = index + 2
            while next < units.count, units[next].has(.skip), next < index + 4 { next += 1 }
            guard next < units.count, let region = units[next].region, region != .body, units[next].color == nil else { return nil }
            return next
        }
        /// Parts listed from `start`: "dorsal and anal fins", "face, belly and tail".
        func regions(from start: Int) -> (regions: [BodyRegion], end: Int) {
            var found: [BodyRegion] = [], index = start, end = start
            while index < units.count {
                let unit = units[index]
                // "The back of its tail" is on the tail.
                if let whole = partNamed(after: index) { index = whole; continue }
                if let region = unit.region { found.append(region); units[index].isUsed = true; end = index + 1; index += 1; continue }
                let joins = unit.has(.and) || unit.has(.or) || unit.separator == .comma
                if joins, !found.isEmpty {
                    var next = index + 1
                    while next < units.count, units[next].has(.and) || units[next].has(.skip) { next += 1 }
                    if next < units.count, units[next].region != nil, units[next].color == nil { index = next; continue }
                }
                break
            }
            // "Anal fin" and "fins": the general word after a named fin only finishes the phrase.
            if found.count > 1, found.last == .fins { found.removeLast() }
            return (found, end)
        }
        /// How much of the animal a colour phrase says it covers: "completely yellow", "the whole
        /// fish was orange", "blue all over". Words beside a part or a pattern don't come here.
        func extent(before start: Int, after end: Int) -> ColorExtent {
            var index = start - 1
            while index >= 0, index >= start - 6, units[index].separator == nil {
                let unit = units[index]
                if let found = unit.extent { return found }
                guard unit.isFiller || unit.isModifier || unit.has(.animalNoun) || unit.group != nil || unit.region == .body else { break }
                index -= 1
            }
            index = end
            while index < units.count, index < end + 4, units[index].separator == nil {
                let unit = units[index]
                if ["all over", "overall", "throughout", "everywhere", "all over with"].contains(unit.words) { return .whole }
                guard unit.isFiller || unit.isModifier || unit.has(.animalNoun) || unit.group != nil || unit.region == .body || unit.lifeStage else { break }
                index += 1
            }
            return .unspecified
        }
        /// A part named shortly after `start`: "spot near the tail", "line through its eye". With
        /// `tips`, "on the tips of its fins" is a place too, and `sawEdge` tells.
        func placedRegion(after start: Int, tips: Bool = false, sawEdge: inout Bool) -> (BodyRegion, Int)? {
            var index = start, sawPlace = false
            while index < units.count, index < start + 8 {
                let unit = units[index]
                if tips, sawPlace, unit.has(.edge), unit.separator == nil { sawEdge = true; index += 1; continue }
                if unit.has(.place) || unit.words == "of" || unit.words == "to" || unit.words == "each" { sawPlace = true; index += 1; continue }
                if let whole = partNamed(after: index) { index = whole; continue }
                if let region = unit.region ?? unit.limb { return sawPlace ? (region, index) : nil }
                if unit.has(.skip) || unit.isModifier, unit.separator == nil, unit.color == nil { index += 1; continue }
                return nil
            }
            return nil
        }
        func count(before start: Int) -> ClosedRange<Int>? {
            var index = start - 1, high: Int? = nil
            while index >= 0, index >= start - 5 {
                let unit = units[index]
                if unit.has(.many) { units[index].isUsed = true; return 6...60 }
                if let number = unit.number {
                    units[index].isUsed = true
                    if high == nil, index >= 2, units[index - 1].has(.or) || units[index - 1].words == "to", let low = units[index - 2].number { units[index - 2].isUsed = true; return min(low, number)...max(low, number) }
                    if number == 3, unit.words == "a few" { return 2...5 }
                    high = number
                    return number > 0 && number < 60 ? number...number : nil
                }
                guard unit.isModifier || unit.color != nil || unit.has(.and) else { return nil }
                index -= 1
            }
            return nil
        }
        /// "On a yellow …", "next to an orange …".
        func isPlaced(before start: Int) -> Bool {
            var index = start - 1
            while index >= 0, units[index].separator == nil, units[index].has(.skip) || units[index].isModifier { index -= 1 }
            return index >= 0 && units[index].separator == nil && (units[index].has(.place) || units[index].has(.other))
        }
        func orientation(around span: Range<Int>, implied: PatternOrientation?) -> PatternOrientation? {
            for index in max(0, span.lowerBound - 4)..<min(units.count, span.upperBound + 3) {
                if index < span.lowerBound || index >= span.upperBound, units[index].separator != nil { continue }
                if let value = units[index].orientation { units[index].isUsed = true; return value }
            }
            return implied
        }
        func readPattern(at index: Int, colors: [ColorDescription], start: Int, region given: BodyRegion? = nil) {
            guard let pattern = units[index].pattern else { return }
            units[index].isUsed = true
            for modifier in start..<index where units[modifier].adjective != nil || units[modifier].size != nil { units[modifier].isUsed = true }
            var before = start - 1
            while before >= 0, units[before].isModifier { if units[before].adjective != nil || units[before].size != nil { units[before].isUsed = true }; before -= 1 }
            var isEdge = false
            let place = given.map { ($0, index) } ?? placedRegion(after: index + 1, sawEdge: &isEdge)
            if let place, units[place.1].limb == nil { units[place.1].isUsed = true }  // legs are also a feature
            let end = max(index, place?.1 ?? index) + 1
            observe(.pattern(pattern.kind, colors: colors, region: place?.0 == .body ? nil : place?.0,
                             orientation: orientation(around: start..<index + 1, implied: pattern.orientation), count: count(before: start) ?? (start < index ? count(before: index) : nil)),
                    units[index], start..<end)
        }

        // "Green anemone" is a green animal, "a fish in a green anemone" isn't.
        let anemone = isRecord ? nil : Self.anemone(units)
        var index = 0
        while index < units.count {
            guard units[index].color != nil, !units[index].isUsed else { index += 1; continue }
            // Gather the colour phrase: "blue", "dark blue", "red-orange", "black, white and yellow".
            struct Part { var color: ColorDescription; var unit: Int; var join: Join }
            enum Join { case start, adjacent, and, or, comma }
            var parts = [Part(color: units[index].color!, unit: index, join: .start)], next = index + 1
            while next < units.count {
                if let color = units[next].color { parts.append(Part(color: color, unit: next, join: .adjacent)); next += 1; continue }
                let unit = units[next]
                let join: Join? = unit.has(.and) ? .and : unit.has(.or) ? .or : unit.separator == .comma ? .comma : nil
                guard let join else { break }
                var after = next + 1
                if join == .comma, after < units.count, units[after].has(.and) || units[after].has(.or) { after += 1 }
                guard after < units.count, let color = units[after].color else { break }
                parts.append(Part(color: color, unit: after, join: join)); next = after + 1
            }
            for part in parts { units[part.unit].isUsed = true }
            let isList = parts.contains { $0.join == .and || $0.join == .comma }
            var colors: [(color: ColorDescription, unit: Int, afterComma: Bool)] = []
            for part in parts {
                if let last = colors.last, part.join == .adjacent {
                    let previous = last.color.words
                    if previous == part.color.words { continue }  // "blue blue blue" is blue
                    if ["dark", "pale"].contains(previous) || previous.hasSuffix("ish") && !isList {
                        // "Dark blue" is blue; "reddish brown" is either.
                        colors[colors.count - 1].color = ["dark", "pale"].contains(previous) ? ColorDescription(words: previous + " " + part.color.words, weightsOf: part.color) : last.color.merged(part.color)
                        continue
                    }
                    if !isList || previous.hasSuffix("ish") || previous.hasSuffix("y") { colors[colors.count - 1].color = last.color.merged(part.color); continue }
                } else if let last = colors.last, part.join == .or { colors[colors.count - 1].color = last.color.merged(part.color); continue }
                colors.append((part.color, part.unit, part.join == .comma))
            }

            /// "Blue all over, including the tail."
            func alsoColors(_ colors: [ColorDescription], from start: Int) {
                guard !isRecord, let also = (start..<max(start, min(units.count, start + 4))).first(where: { units[$0].has(.including) }) else { return }
                var place = also + 1
                while place < units.count, units[place].isFiller { place += 1 }
                let found = regions(from: place)
                for region in found.regions where region != .body { for color in colors { observe(.color(color, region: region, edge: false), units[index > 0 ? index - 1 : 0], also..<found.end) } }
                if !found.regions.isEmpty { index = max(index, found.end) }
            }
            // What the colours describe.
            var noun = next
            while noun < units.count, units[noun].separator == nil, units[noun].color == nil, units[noun].region == nil, units[noun].pattern == nil,
                  units[noun].adjective != nil || units[noun].size != nil || units[noun].orientation != nil || units[noun].number != nil { noun += 1 }
            // In "orange, red eyes" only the last colour is the eyes'.
            let hasAnd = parts.contains { $0.join == .and }
            func attached() -> (own: [ColorDescription], body: [Int]) {
                guard !hasAnd, let cut = colors.lastIndex(where: \.afterComma) else { return (colors.map(\.color), []) }
                return (colors[cut...].map(\.color), Array(0..<cut))
            }
            func body(_ which: [Int]) {
                guard !which.isEmpty else { return }
                let covers = isRecord ? .unspecified : extent(before: index, after: next)
                for item in which { observe(.color(colors[item].color, region: .body, edge: false), units[colors[item].unit], colors[item].unit..<colors[item].unit + 1, covers) }
            }
            let target = noun < units.count ? units[noun] : nil
            if let target, target.separator == nil, target.has(.edge) {
                units[noun].isUsed = true
                let (own, rest) = attached(); body(rest)
                var place = noun + 1
                while place < units.count, units[place].has(.place) || units[place].has(.skip) || units[place].isModifier { place += 1 }
                var found = regions(from: place)
                if found.regions.isEmpty {  // "a tail that has a yellow edge"
                    var owner = index - 1
                    while owner >= 0, units[owner].isFiller || units[owner].isModifier || units[owner].has(.other) { owner -= 1 }
                    if owner >= 0, let region = units[owner].region ?? units[owner].feature.flatMap({ Self.regionOfFeature[$0] }), region != .body { found.regions = [region] }
                }
                // "Borders at the fin bases" are bands along the body, not the fins' rims.
                let isAtBase = !found.regions.isEmpty && !own.isEmpty && units[noun + 1..<min(units.count, found.end + 1)].contains { $0.words == "base" || $0.words.hasSuffix(" base") }
                for region in found.regions.isEmpty ? [.fins] : found.regions {
                    if isAtBase, region != .tailBase { observe(.pattern(.stripes, colors: own, region: region, orientation: nil, count: nil), units[index], index..<max(noun + 1, found.end)); continue }
                    for color in own { observe(.color(color, region: region, edge: true), units[index], index..<max(noun + 1, found.end)) }
                }
                index = max(noun + 1, found.end); continue
            }
            if let target, target.separator == nil, target.region != nil, target.pattern == nil {
                for modifier in next..<noun where units[modifier].adjective != nil { _ = modifier }
                let (own, rest) = attached(); body(rest)
                if noun + 1 < units.count, units[noun + 1].pattern != nil {  // "white head bar"
                    units[noun].isUsed = true
                    readPattern(at: noun + 1, colors: own, start: index, region: target.region)
                    index = noun + 2; continue
                }
                let found = regions(from: noun)
                let isEdge = found.end < units.count && units[found.end].has(.edge)  // "pink tail margin"
                if isEdge { units[found.end].isUsed = true }
                let covers = isRecord || isEdge || found.regions != [.body] ? .unspecified : extent(before: index, after: noun)
                for color in own { for region in found.regions { observe(.color(color, region: region, edge: isEdge), units[parts.last!.unit], index..<found.end + (isEdge ? 1 : 0), covers) } }
                index = found.end + (isEdge ? 1 : 0)
                if found.regions == [.body] { alsoColors(own, from: index) }
                continue
            }
            if let target, target.separator == nil, target.pattern != nil {
                let (own, rest) = attached(); body(rest)
                readPattern(at: noun, colors: own, start: index)
                index = noun + 1; continue
            }
            // "A yellow spine beside its tail", "white whiskers": the colour of that part.
            if let target, target.separator == nil, let feature = target.feature, feature != .shell, !target.has(.scenery) {
                let (own, rest) = attached(); body(rest)
                let isTip = noun + 1 < units.count && units[noun + 1].has(.edge) && units[noun + 1].separator == nil  // "black claw tips"
                if isTip { units[noun + 1].isUsed = true }
                if let region = Self.regionOfFeature[feature] { for color in own { observe(.color(color, region: region, edge: isTip), units[index], index..<noun + (isTip ? 2 : 1)) } }
                index = noun + (isTip ? 2 : 1); continue
            }
            // The colour of a rock, a sponge or the water is not the animal's.
            if let target, target.separator == nil, noun != anemone, target.has(.scenery) || target.habitat != nil || target.group.map(Self.sceneGroups.contains) == true && isPlaced(before: index) {
                let after = noun + 1 < units.count ? units[noun + 1] : nil
                let isDescribingAnimal = after?.separator == nil && (after?.group != nil || after?.has(.animalNoun) == true || after?.behavior == "grazing")
                if !isDescribingAnimal { index = noun + 1; continue }
            }
            // "White front": the word alone is a place ("in front of"), so only after a colour.
            if let target, target.separator == nil, target.words == "front", !(noun + 1 < units.count && units[noun + 1].words == "of") {
                let (own, rest) = attached(); body(rest)
                for color in own { observe(.color(color, region: .front, edge: false), units[index], index..<noun + 1) }
                index = noun + 1; continue
            }
            // "Bands edged in black", "tail edged with white": the border's colour, not the animal's.
            var border = index - 1
            while border >= 0, units[border].separator == nil, ["in", "with", "by"].contains(units[border].words) || units[border].isFiller { border -= 1 }
            if border > 0, border < index - 1, units[border].separator == nil, units[border].has(.edge), !units[border].isUsed {
                units[border].isUsed = true
                var owner = border - 1
                while owner > 0, units[owner].isFiller { owner -= 1 }
                if let region = units[owner].region ?? units[owner].limb, region != .body { units[owner].isUsed = units[owner].region != nil; for item in colors { observe(.color(item.color, region: region, edge: true), units[item.unit], owner..<next) } }
                index = next; continue
            }
            // "A little yellow around the mouth", "orange on its tail".
            var isTip = false
            if next < units.count, let place = placedRegion(after: next, tips: true, sawEdge: &isTip), place.0 != .body {
                if units[place.1].limb == nil { units[place.1].isUsed = true }
                let (own, rest) = attached(); body(rest)
                for color in own { observe(.color(color, region: place.0, edge: isTip), units[index], index..<place.1 + 1) }
                index = place.1 + 1; continue
            }
            // "Its tail was bright yellow", "the spots were white".
            var before = index - 1, sawCopula = false
            while before >= 0, units[before].isFiller || units[before].adjective != nil || units[before].has(.negator) { if ["is", "was", "were", "are", "looked", "wasn't", "isn't"].contains(units[before].words) { sawCopula = true }; before -= 1 }
            let isLastWord = next >= units.count || units[next].separator != nil || units[next].has(.stop) || units[next].has(.and) || units[next].isFiller || units[next].has(.negator) || units[next].has(.other)
            if before >= 0, units[before].separator == nil, sawCopula || isLastWord, !(units[before].isUsed && units[before].region != nil && !sawCopula) {
                if units[before].region ?? units[before].limb ?? .body != .body, units[before].region != nil || sawCopula {  // "its claws were bright blue"
                    // "The tips of the dorsal and tail fins were black."
                    var found: [BodyRegion] = [], first = before, cursor = before
                    while cursor >= 0, units[cursor].separator != .end {
                        if let region = units[cursor].region ?? units[cursor].limb, region != .body, !units[cursor].isUsed || cursor == before { found.append(region); first = cursor; if units[cursor].limb == nil { units[cursor].isUsed = true }; cursor -= 1; continue }
                        guard units[cursor].has(.and) || units[cursor].separator == .comma || units[cursor].has(.skip), sawCopula else { break }
                        cursor -= 1
                    }
                    var edge = first - 1
                    while edge >= 0, units[edge].separator == nil, units[edge].has(.skip) || units[edge].has(.many) || units[edge].number != nil { edge -= 1 }
                    let isEdge = edge >= 0 && units[edge].has(.edge) && !units[edge].isUsed
                    if isEdge { units[edge].isUsed = true; first = edge }
                    if found.count > 1, found.first == .fins { found.removeFirst() }
                    for region in found.reversed() { for item in colors { observe(.color(item.color, region: region, edge: isEdge), units[item.unit], first..<next) } }
                    index = next; continue
                }
                if units[before].pattern != nil, sawCopula {
                    readPattern(at: before, colors: colors.map(\.color), start: before)
                    index = next; continue
                }
            }
            body(Array(colors.indices))
            index = max(next, index + 1)
            alsoColors(colors.map(\.color), from: index)
        }
        // Patterns with no colour given.
        for index in units.indices where units[index].pattern != nil && !units[index].isUsed { readPattern(at: index, colors: [], start: index) }
    }

    // MARK: Sizes, shapes and features given by an adjective and a part

    private static let partFeatures: [MarineVocabulary.Adjective: [(Set<BodyRegion>, AnatomyFeature)]] = [
        .long: [([.tail, .tailBase], .longTail), ([.snout], .longSnout), ([.dorsalFin], .tallDorsal), ([.fins], .streamer)],
        .big: [([.eye], .bigEyes), ([.mouth], .bigMouth), ([.forehead], .humpHead), ([.head], .bluntHead), ([.dorsalFin], .tallDorsal), ([.fins, .pectoralFin], .fanFins), ([.snout], .longSnout)],
        .small: [([.mouth], .smallMouth)],
        .tall: [([.dorsalFin, .fins, .back], .tallDorsal), ([.forehead], .bluntHead)],
        .wide: [([.mouth], .bigMouth), ([.pectoralFin, .fins], .fanFins)],
        .pointed: [([.snout, .head, .face, .mouth], .pointedHead), ([.tail], .pointedTail)],
        .blunt: [([.head, .forehead, .face, .snout], .bluntHead)],
        .round: [([.head, .forehead], .bluntHead), ([.tail], .roundedTail)],
        .short: [([.tail], .shortTail)], .forked: [([.tail], .forkedTail)], .curved: [([.tail], .crescentTail)],
        .thick: [([.mouth], .thickLips)],
    ]

    private func readModifiers(_ units: inout [Unit], _ result: inout ParsedDescription, isRecord: Bool) {
        func feature(_ adjective: MarineVocabulary.Adjective, _ region: BodyRegion, _ regionWords: String) -> AnatomyFeature? {
            if region == .mouth, regionWords.hasPrefix("lip"), adjective == .big || adjective == .thick || adjective == .round { return .thickLips }
            return Self.partFeatures[adjective]?.first { $0.0.contains(region) }?.1
        }
        for index in units.indices {
            guard let adjective = units[index].adjective, !units[index].isUsed else { continue }
            // The next thing it could describe, past other modifiers and colours.
            var next = index + 1
            while next < units.count, units[next].separator == nil, units[next].region == nil, units[next].pattern == nil, units[next].feature == nil,
                  units[next].isModifier && !units[next].has(.copula) || units[next].shape != nil || units[next].color != nil || units[next].has(.and) && next + 1 < units.count && units[next + 1].adjective != nil { next += 1 }
            if next < units.count, units[next].separator == nil {
                let unit = units[next]
                if let region = unit.region, region != .body {
                    units[index].isUsed = true
                    if let found = feature(adjective, region, unit.words), !unit.isUnobserved {
                        result.observations.append(DiverObservation(kind: .feature(found), isPresent: unit.isPresent, certainty: unit.certainty, phrase: "\(units[index].words) \(unit.words)"))
                    }
                    continue
                }
                if unit.pattern != nil || unit.feature != nil || unit.has(.scenery) || unit.habitat != nil && !(next + 1 < units.count && (units[next + 1].group != nil || units[next + 1].has(.animalNoun)))
                    || unit.behavior == "schooling" || unit.isHidingPlace { units[index].isUsed = true; continue }
            }
            // "The tail was really long".
            var before = index - 1, sawCopula = false
            while before >= 0, units[before].isFiller || units[before].adjective != nil { if units[before].has(.copula) { sawCopula = true }; before -= 1 }
            if sawCopula, before >= 0, units[before].separator == nil, let region = units[before].region, region != .body {
                units[index].isUsed = true
                if let found = feature(adjective, region, units[before].words), !units[index].isUnobserved {
                    result.observations.append(DiverObservation(kind: .feature(found), isPresent: units[index].isPresent, certainty: units[index].certainty, phrase: "\(units[before].words) \(units[index].words)"))
                }
            }
        }
        guard !isRecord else { return }
        let hasSize = result.observations.contains { if case .size = $0.kind { return true }; return false }
        for index in units.indices where !units[index].isUsed && !units[index].isUnobserved {
            let unit = units[index]
            if case .adjective(let adjective)? = unit.concepts.first(where: { if case .adjective = $0 { return true }; return false }) {
                let shape: (ShapeClass, Double)? = switch adjective { case .long: (.elongated, 0.9); case .thin: (.elongated, 0.6); case .tall: (.compressed, 0.6); case .wide: (.flat, 0.4); default: nil }
                if let shape { result.observations.append(DiverObservation(kind: .shape(shape.0), isPresent: unit.isPresent, certainty: unit.certainty * shape.1, phrase: unit.words)) }
            }
            if let size = unit.size, !hasSize {
                result.observations.append(DiverObservation(kind: .size(MeasuredRange(lower: size.0, upper: size.1, basis: .word)), isPresent: unit.isPresent, certainty: unit.certainty, phrase: unit.words))
            }
        }
    }

    /// Where a coloured feature is, for comparison with records. Others have no region of their own.
    private static let regionOfFeature: [AnatomyFeature: BodyRegion] = [
        .tailSpine: .tailBase, .longSpines: .dorsalFin, .tallDorsal: .dorsalFin, .streamer: .dorsalFin, .beak: .mouth, .longSnout: .snout, .tubeMouth: .mouth, .thickLips: .mouth,
        .forkedTail: .tail, .crescentTail: .tail, .roundedTail: .tail, .pointedTail: .tail, .squareTail: .tail, .longTail: .tail, .whipTail: .tail, .shortTail: .tail, .tailFlap: .tail, .equalDorsals: .dorsalFin, .smallSecondDorsal: .dorsalFin, .humpHead: .forehead, .bigEyes: .eye, .fanFins: .pectoralFin, .wings: .pectoralFin,
    ].merging(limbs) { own, _ in own }
    private static let limbs: [AnatomyFeature: BodyRegion] = [.claws: .claws, .legs: .legs, .antennae: .antennae, .arms: .arms, .frill: .mantleEdge, .longLegs: .legs, .paddleLegs: .legs, .longClaws: .claws, .clubs: .claws, .spears: .claws, .gillPlume: .gillPlume, .cerata: .cerata]

    // MARK: Which animal it was

    /// Groups whose words more often name the surroundings.
    private static let sceneGroups: Set<String> = ["coral", "sponge", "land animal", "bird", "sea anemone"]

    private func readGroups(_ units: inout [Unit], _ result: inout ParsedDescription) {
        var subjects: [(index: Int, id: String)] = []
        func previous(_ index: Int) -> Unit? {
            var before = index - 1
            while before >= 0, units[before].separator == nil {
                let unit = units[before]
                if unit.has(.other) || unit.has(.place) || unit.has(.like) { return unit }
                if unit.isModifier || unit.color != nil || unit.shape != nil || unit.pattern != nil || unit.has(.skip) && unit.words != "with" && unit.words != "of" || unit.has(.uncertain) || unit.lifeStage { before -= 1; continue }
                return unit
            }
            return nil
        }
        let hasAnimalNoun = units.contains { $0.has(.animalNoun) }, anemone = Self.anemone(units)
        for index in units.indices {
            guard let id = units[index].group, !units[index].isUnobserved else { continue }
            let unit = units[index], before = previous(index)
            let next = index + 1 < units.count ? units[index + 1] : nil
            if id == "sea anemone", index == anemone { subjects.append((index, id)); units[index].isUsed = true; continue }
            // "An anemone with a clownfish in it": the fish is part of what the anemone looked like.
            if anemone != nil, id != "sea anemone" { continue }
            if Self.sceneGroups.contains(id) {
                let isOther = before.map { $0.has(.other) || $0.has(.place) || $0.has(.like) || $0.words == "with" } ?? false || next?.group != nil || next?.has(.animalNoun) == true || next?.has(.shaped) == true || next?.region != nil || next?.has(.like) == true
                if isOther || hasAnimalNoun || units.contains(where: { $0.group.map { !Self.sceneGroups.contains($0) } ?? false }) || !unit.isPresent { continue }
                subjects.append((index, id)); units[index].isUsed = true
                continue
            }
            if let before {
                if before.has(.like) {
                    // "Looked like a shark": a doubtful name.
                    if MarineGroups.byID[id]?.isBroad == false { result.observations.append(DiverObservation(kind: .group(id), isPresent: unit.isPresent, certainty: 0.5, phrase: unit.words)) }
                    continue
                }
                if before.has(.other) || before.has(.place) || before.words == "with" {
                    // Another animal in the scene: "stuck to a turtle", "near a shark".
                    if !(before.has(.place) && subjects.isEmpty && ["up", "down", "in", "on"].contains(before.words) && index < 3) { continue }
                }
            }
            if unit.behavior == "cleaning", next?.region != nil { continue }
            subjects.append((index, id))
            units[index].isUsed = true
        }
        let specific = subjects.filter { MarineGroups.byID[$0.id]?.isBroad == false }
        // "Half shark, half ray" and "a ray that looked like half a shark" are neither for certain.
        func isHalf(_ index: Int) -> Bool {
            var before = index - 1
            while before > 0, ["a", "an"].contains(units[before].words) { before -= 1 }
            return before >= 0 && units[before].has(.half)
        }
        let areHalves = specific.count > 1 && specific.contains { isHalf($0.index) }
        for subject in specific.isEmpty ? subjects : specific {
            let unit = units[subject.index], isHalf = areHalves || isHalf(subject.index)
            result.observations.append(DiverObservation(kind: .group(subject.id), isPresent: unit.isPresent, certainty: isHalf ? 0.5 : unit.certainty, phrase: unit.words))
            if unit.isPresent { result.subjectGroups.append(subject.id) }
        }
    }

    // MARK: Everything that stands on its own

    private func readRemaining(_ units: inout [Unit], _ result: inout ParsedDescription) {
        let nearby: Set<String> = ["near", "by", "beside", "next to", "close to", "around", "hanging around"]
        for index in units.indices {
            let unit = units[index]
            guard unit.separator == nil, !unit.isUnobserved else { continue }
            func observe(_ kind: DiverObservation.Kind, certainty: Double = 1) {
                result.observations.append(DiverObservation(kind: kind, isPresent: unit.isPresent, certainty: unit.certainty * certainty, phrase: unit.words))
            }
            for concept in unit.concepts { if case .lifeStage(let stage) = concept, unit.isPresent { result.lifeStages.insert(stage) } }
            // "See-through fins" are not a see-through animal.
            let isOfPart = unit.feature == .transparent && index + 1 < units.count && units[index + 1].separator == nil && units[index + 1].region != nil && units[index + 1].region != .body
            if let feature = unit.feature, !unit.isUsed, !isOfPart { observe(.feature(feature)) }
            var before = index - 1
            while before >= 0, units[before].separator == nil, units[before].has(.skip) || units[before].isModifier || units[before].color != nil { before -= 1 }
            let place = before >= 0 && units[before].separator == nil && (units[before].has(.place) || units[before].has(.other)) ? units[before].words : nil
            if let shape = unit.shape, !unit.isUsed, unit.group == nil {
                let next = index + 1 < units.count ? units[index + 1] : nil
                // "On a leaf", "round hole": the scene; "oval head": a part.
                let describesPart = next?.separator == nil && (next?.region != nil && next?.region != .body || next?.has(.scenery) == true || next?.isHidingPlace == true)
                if place == nil && !describesPart { observe(.shape(shape)) }
            }
            if let habitat = unit.habitat, !(unit.group != nil && unit.isUsed) { observe(.habitat(habitat), certainty: place.map(nearby.contains) == true ? 0.6 : 1) }
            if let behavior = unit.behavior { observe(.behavior(behavior)) }
        }
        if !result.lifeStages.isEmpty, result.lifeStages.contains(.male) { result.lifeStages.formUnion([.terminalPhase]) }
        if result.lifeStages.contains(.female) { result.lifeStages.insert(.initialPhase) }
        if result.lifeStages.contains(.terminalPhase) { result.lifeStages.insert(.male) }
        if result.lifeStages.contains(.initialPhase) { result.lifeStages.insert(.female) }
        // "Adult" allows any grown form.
        if result.lifeStages == [.adult] { result.lifeStages.formUnion([.male, .female, .initialPhase, .terminalPhase]) }
    }

    // MARK: Lengths and depths

    private typealias Words = [(token: DescriptionNormalizer.Token, position: Int)]
    private static let units: [String: Double] = ["mm": 0.1, "millimeter": 0.1, "cm": 1, "centimeter": 1, "centimeters": 1, "m": 100, "meter": 100, "in": 2.54, "inch": 2.54, "inche": 2.54, "ft": 30.48, "feet": 30.48, "foot": 30.48]
    private static let numberWords: [String: Double] = ["a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "fifteen": 15, "twenty": 20, "twentyfive": 25, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90, "hundred": 100, "half": 0.5, "couple": 2, "few": 3]
    /// Everyday things people measure by, in centimetres.
    private static let comparisons: [(words: [String], centimeters: Double)] = [
        (["thumbnail"], 1.5), (["fingernail"], 1.2), (["thumb"], 6), (["little", "finger"], 6), (["finger"], 8), (["pinky"], 6), (["fist"], 10), (["palm"], 10), (["hand"], 18), (["foot"], 28), (["forearm"], 40), (["arm"], 65),
        (["tennis", "ball"], 7), (["golf", "ball"], 4), (["football"], 25), (["basketball"], 25), (["dinner", "plate"], 28), (["plate"], 25), (["coin"], 2.5), (["pencil"], 18), (["pen"], 15), (["ruler"], 30),
        (["surfboard"], 220), (["car"], 420), (["bus"], 1100), (["boat"], 700), (["person"], 170), (["me"], 170), (["dog"], 90), (["cat"], 45), (["door"], 200), (["dinner", "table"], 160), (["rice", "grain"], 0.7),
    ]

    private func readMeasurements(_ words: Words, _ consumed: inout Set<Int>, _ result: inout ParsedDescription) {
        func word(_ index: Int) -> String? { index >= 0 && index < words.count && words[index].token.isWord ? words[index].token.word : nil }
        func number(_ index: Int) -> Double? { word(index).flatMap { Double($0) ?? Self.numberWords[$0] } }
        var sizes: [(DiverObservation, Int)] = [], depths: [DiverObservation] = []
        var index = 0
        while index < words.count {
            guard let unit = word(index), let scale = Self.units[unit], unit != "in" || (word(index - 1).flatMap(Double.init) != nil && word(index + 1).map { !["the", "a", "my", "its"].contains($0) } ?? true) else { index += 1; continue }
            // Read the value backwards: "10 to 20", "one and a half", "half a", "two", "1.5".
            var start = index - 1, low: Double? = nil, high: Double? = nil
            if word(start) == "half", word(start - 1) == "a", word(start - 2) == "and", let whole = number(start - 3) { low = whole + 0.5; start -= 4 }  // "one and a half metres"
            else if ["a", "an"].contains(word(start)), word(start - 1) == "half" { low = 0.5; start -= 2 }
            else if ["a", "an"].contains(word(start)), word(start - 1) == "than" { low = 1; start -= 1 }
            else if let tens = number(start), let hundreds = number(start - 1), tens < 10, hundreds >= 20, hundreds < 100, Double(word(start) ?? "") == nil { low = hundreds + tens; start -= 2 }
            else if let value = number(start) { low = value; start -= 1 }
            guard var value = low, value > 0 else { index += 1; continue }
            if ["and", "to", "or"].contains(word(start)), let first = number(start - 1), first < value || word(start) == "or" {
                high = max(value, first); value = min(value, first); start -= 2
                if word(start) == "between" { start -= 1 }
            }
            var end = index + 1
            let afterHalf = word(end) == "and" && word(end + 1) == "a" && word(end + 2) == "half"  // "a metre and a half"
            if afterHalf { value += 0.5; end += 3 }
            let approximations: Set<String> = ["about", "around", "roughly", "approximately", "maybe", "nearly", "almost", "over", "under", "at", "probably", "easily", "of", "depth", "only", "just", "in", "least", "long", "than", "less", "more", "size", "was", "perhaps", "length", "like"]
            var leading: [String] = [], cursor = start
            while let previous = word(cursor), approximations.contains(previous), leading.count < 4 { leading.append(previous); cursor -= 1 }
            let following = [word(end), word(end + 1), word(end + 2)].compactMap { $0 }
            let saysDepth = following.first == "deep" || following.first == "depth" || leading.contains("depth") || following.first == "underwater" || following.prefix(2) == ["below", "the"]
                || following.prefix(2) == ["of", "water"] || following.first == "down"
            let saysSize = ["long", "length", "across", "wide", "tall", "big", "high"].contains(following.first ?? "") || following.prefix(2) == ["in", "length"] || leading.contains("length") || leading.contains("than") && !saysDepth
            let isDistance = ["away", "from", "off", "apart", "above"].contains(following.first ?? "")
            let couldBeDepth = scale >= 30 && (leading.contains("at") || value * scale >= 700 && !saysSize)
            var lower = value * scale, upper = (high ?? value) * scale
            if leading.contains("over") || leading.contains("more") { upper *= 1.4 }
            if leading.contains("less") || leading.contains("nearly") || leading.contains("almost") || leading.contains("under") { lower *= 0.8 }
            let phrase = ((cursor + 1)..<min(end + (saysSize || saysDepth ? 1 : 0), words.count)).compactMap(word).joined(separator: " ")
            if saysDepth || couldBeDepth && !saysSize {
                if scale >= 30 { depths.append(DiverObservation(kind: .depth(MeasuredRange(lower: lower / 100, upper: upper / 100, basis: .measured)), certainty: 1, phrase: phrase)) }
            } else if !isDistance, following.first != "minute" {
                sizes.append((DiverObservation(kind: .size(MeasuredRange(lower: lower, upper: upper, basis: .measured)), certainty: 1, phrase: phrase), saysSize ? 1 : 0))
            }
            let used = (cursor + 1)..<min(end + (saysSize || saysDepth ? 1 : 0), words.count)
            for position in used where word(position) != nil && word(position) != "maybe" && word(position) != "was" { consumed.insert(position) }
            index = end
        }
        // "The size of my hand", "smaller than my finger", "as long as my arm", "hand sized".
        for position in words.indices {
            for item in Self.comparisons where position + item.words.count <= words.count && item.words.indices.allSatisfy({ word(position + $0) == item.words[$0] && !consumed.contains(position + $0) }) {
                let end = position + item.words.count
                var start = position - 1
                while ["my", "a", "the", "your", "human"].contains(word(start)) { start -= 1 }
                var range: ClosedRange<Double>? = nil, first = start
                if ["sized", "size", "length", "long"].contains(word(end)) { range = 0.7...1.4; first = position; consumed.insert(end) }
                else if word(start) == "of", word(start - 1) == "size" || word(start - 1) == "length" { range = 0.7...1.4; first = start - 1 }
                else if word(start) == "than", let compared = word(start - 1) {
                    if ["smaller", "shorter", "thinner", "less"].contains(compared) { range = 0.3...0.95 } else if ["bigger", "larger", "longer"].contains(compared) { range = 1.05...2 }
                    first = start - 1
                } else if word(start) == "as", ["big", "long", "large", "small", "tall"].contains(word(start - 1)) { range = 0.7...1.4; first = start - 1; if word(first - 1) == "as" { first -= 1 } }
                else if word(start) == "like", word(position) == "me" { range = nil }
                guard let range else { continue }
                sizes.append((DiverObservation(kind: .size(MeasuredRange(lower: item.centimeters * range.lowerBound, upper: item.centimeters * range.upperBound, basis: .comparison)), certainty: 0.8,
                                               phrase: (first..<end).compactMap(word).joined(separator: " ")), 1))
                for used in max(0, first)..<end { consumed.insert(used) }
            }
        }
        // One length: the one said to be a length first.
        if let size = sizes.enumerated().max(by: { ($0.element.1, -$0.offset) < ($1.element.1, -$1.offset) }) { result.observations.append(size.element.0) }
        if let depth = depths.first { result.observations.append(depth) }
    }

    // MARK: Places on the map

    /// Dive destinations the location list doesn't have, as the ranges records use.
    private static let destinations: [(words: [String], regions: Set<String>)] = [
        (["red", "sea"], ["Western Indian Ocean"]), (["egypt"], ["Western Indian Ocean"]), (["maldive"], ["Eastern Indian Ocean", "Western Indian Ocean"]), (["mozambique"], ["Western Indian Ocean"]), (["kenya"], ["Western Indian Ocean"]), (["zanzibar"], ["Western Indian Ocean"]), (["seychelle"], ["Western Indian Ocean"]),
        (["thailand"], ["Eastern Indian Ocean", "Western Central Pacific"]), (["bali"], ["Western Central Pacific", "Eastern Indian Ocean"]), (["komodo"], ["Western Central Pacific"]), (["raja", "ampat"], ["Western Central Pacific"]), (["lembeh"], ["Western Central Pacific"]), (["malaysia"], ["Western Central Pacific"]), (["sipadan"], ["Western Central Pacific"]), (["palau"], ["Western Central Pacific"]), (["papua", "new", "guinea"], ["Western Central Pacific"]), (["vietnam"], ["Western Central Pacific"]),
        (["great", "barrier", "reef"], ["Western Central Pacific", "Southwest Pacific", "Eastern Indian Ocean"]), (["japan"], ["Northwest Pacific"]), (["okinawa"], ["Northwest Pacific"]), (["new", "zealand"], ["Southwest Pacific"]), (["galapagos"], ["Eastern Central Pacific", "Southeast Pacific"]), (["california"], ["Eastern Central Pacific", "Northeast Pacific"]), (["baja"], ["Eastern Central Pacific"]), (["costa", "rica"], ["Eastern Central Pacific", "Western Central Atlantic"]),
        (["mexico"], ["Western Central Atlantic", "Eastern Central Pacific"]), (["cancun"], ["Western Central Atlantic"]), (["honduras"], ["Western Central Atlantic"]), (["roatan"], ["Western Central Atlantic"]), (["barbado"], ["Western Central Atlantic"]), (["cuba"], ["Western Central Atlantic"]), (["key", "largo"], ["Western Central Atlantic"]), (["st", "lucia"], ["Western Central Atlantic"]), (["grenada"], ["Western Central Atlantic"]),
        (["mediterranean"], ["Mediterranean and Black Sea"]), (["malta"], ["Mediterranean and Black Sea"]), (["cypru"], ["Mediterranean and Black Sea"]), (["greece"], ["Mediterranean and Black Sea"]), (["croatia"], ["Mediterranean and Black Sea"]), (["canary", "island"], ["Eastern Central Atlantic"]),
        // Not places a dive description means by these words, but never colours either.
        (["black", "sea"], ["Mediterranean and Black Sea"]), (["red", "sand"], []),
    ]

    private static let destinationsByWord = Dictionary(grouping: destinations) { $0.words[0] }

    private func readLocations(_ words: Words, _ consumed: inout Set<Int>, _ result: inout ParsedDescription, isRecord: Bool) {
        func match(_ phrase: [String], at start: Int) -> Bool {
            start + phrase.count <= words.count && phrase.indices.allSatisfy { words[start + $0].token.word == phrase[$0] && !consumed.contains(start + $0) }
        }
        var places = Set<String>()
        var spans: [Range<Int>] = []
        for start in words.indices {
            for place in Self.destinationsByWord[words[start].token.word] ?? [] where match(place.words, at: start) {
                places.formUnion(place.regions.map { "@" + $0 }); spans.append(start..<start + place.words.count)
            }
        }
        if !isRecord {
            let named = RegionCompatibilityResolver.locations(in: result.original)
            places.formUnion(named)
            for name in named {
                let phrase = DescriptionNormalizer.tokens(name).map(\.word)
                for start in words.indices where match(phrase, at: start) { spans.append(start..<start + phrase.count) }
            }
        }
        for span in spans { for position in span { consumed.insert(position) } }
        if !isRecord, !places.isEmpty { result.observations.append(DiverObservation(kind: .location(places), phrase: places.sorted().map { $0.replacingOccurrences(of: "@", with: "") }.joined(separator: ", "))) }
    }
}

extension ColorDescription {
    init(words: String, weightsOf other: ColorDescription) {
        self.init(words: words, Dictionary(uniqueKeysWithValues: MarineColor.allCases.map { ($0, other.weights[$0.rawValue]) }))
    }
}
