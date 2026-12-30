import Foundation

/// Where a trait came from, and so how far it is trusted. Unknown is not a source: a trait
/// no source gives is simply absent, and an absent trait is never read as "it lacks this".
enum TraitSource: String, Codable, Sendable, Comparable {
    /// A structured field of the species record.
    case recordField
    /// A phrase of the record ("Yellow tail."), read by the observation parser.
    case recordText
    /// A located statement of a source, added beside the record (`SpeciesEnrichment`).
    case supplement
    /// The same, where nobody could compare the statement with the page it was found on
    /// (`Data/Identification/Verification`). It helps to rank and never makes a match look sure.
    case unconfirmed
    /// A colour or marking in the species' own name ("Yellowtail …").
    case nameDerived
    /// General knowledge of the family or genus (`MarineGroups`), not reviewed per species.
    case groupKnowledge

    var trust: Double {
        switch self { case .recordField, .recordText: 1; case .supplement, .unconfirmed: 0.95; case .nameDerived: 0.9; case .groupKnowledge: 0.6 }
    }
    static func < (a: TraitSource, b: TraitSource) -> Bool { a.trust < b.trust }
}

/// One species as the search compares it: derived from its record, never edited by hand, and
/// rebuilt whenever the catalogue's content changes. `version` changes when the derivation does.
struct SpeciesIdentificationProfile: Sendable {
    static let version = 7

    struct RegionalColor: Hashable, Sendable { let region: BodyRegion; let colors: ColorSet; let isEdge: Bool; let source: TraitSource }
    struct Pattern: Hashable, Sendable {
        let kind: PatternKind
        var colors: ColorSet = []
        var region: BodyRegion? = nil
        var orientation: PatternOrientation? = nil
        var count: ClosedRange<Int>? = nil
        let source: TraitSource
    }

    /// How one form of the species looks. Juveniles, males and females are kept apart, so a
    /// description is compared with one real form and never with a mixture of several.
    struct Appearance: Sendable {
        var lifeStage: SpeciesLifeStage? = nil
        var variant: SpeciesAppearanceVariant? = nil
        /// Colours the record lists for the whole animal; empty is unknown.
        var colors: ColorSet = []
        /// Whole-animal colours only its name gives.
        var nameColors: ColorSet = []
        /// The colours of the body itself, where a source tells them from those of the parts and
        /// markings; empty is unknown. The rest of `colors` is then somewhere else on the animal.
        var bodyColors: ColorSet = []
        /// Colours of the whole animal that rest only on statements nobody could check.
        var unconfirmedColors: ColorSet = []
        var regional: [RegionalColor] = []
        var patterns: [Pattern] = []
        var hasColors: Bool { !colors.isEmpty }
    }

    let id: UUID
    let genus: String
    let family: String?
    let groups: Set<String>
    /// The first is the main form; the rest are the record's variants.
    var appearances: [Appearance] = []
    var shapes: Set<ShapeClass> = []
    var groupShapes: Set<ShapeClass> = []
    var features = FeatureSet()
    var nameFeatures = FeatureSet()
    /// The ones in `features` that rest only on statements nobody could check.
    var unconfirmedFeatures = FeatureSet()
    var groupFeatures = FeatureSet()
    /// Group features every member has.
    var definingFeatures = FeatureSet()
    /// The record gives a tail shape, so another shape is a real difference.
    var knowsTailShape = false
    /// The record says "truncate" and nothing confirms it, so its tail counts as unknown: it is
    /// not in `features`. Where a text also gives a shape it disagrees about half the time (D-CC-46).
    /// Any other source for the tail, for that shape or another, clears this and is used instead.
    var tailIsSetAside = false
    var habitats: Set<String> = []
    var groupHabitats: Set<String> = []
    var behaviors: Set<String> = []
    var groupBehaviors: Set<String> = []
    var maximumSize: Double? = nil
    var sizeIsWidth = false
    /// The recorded length is of a part, so the whole animal is longer: an octopus's mantle, a lobster's carapace.
    var sizeIsPart = false
    var depth: ClosedRange<Double>? = nil
    var regions: Set<String> = []
    var subregions: Set<String> = []
    /// How likely a diver is to meet it, before any clue: small, and never shown as evidence.
    var familiarity = 0.0
    /// The record's own word for how often it is met; very few records have one.
    var occurrence = 0.0
    /// 0...1 by how many Wikipedias describe it; nil when that isn't known for the catalogue.
    var renown: Double? = nil
}

/// Every profile of one catalogue, with how common each trait is among the species that have
/// it recorded. A trait few species share says more than one that most share.
struct SpeciesProfileIndex: Sendable {
    let profiles: [SpeciesIdentificationProfile]
    let positions: [UUID: Int]
    /// Normalized names, with compounds split, to the species they name.
    let names: [String: [Int]]
    /// Species by the first half of their scientific names, in small letters.
    let genera: [String: [Int]]
    /// Lesser names that only say a colour and a kind of animal ("Grey shark" for the spot-tail shark),
    /// with the species they were given to. Whoever writes one is describing, so it doesn't name.
    let describingNames: [String: Set<Int>]
    /// Main names that only say one colour or marking and a kind of animal, where at least
    /// `sharedDescription` others of that kind could be described the same way: "Brown ray". Someone who
    /// writes that and nothing else may mean the name or any of them.
    let plainNames: [String: Set<Int>]
    /// Common words of names, by first letter, for spelling correction.
    let nameWords: [Character: [[UInt8]]]
    let nameWordOwners: [String: [Int]]
    let knownWords: Set<String>
    let groupSizes: [String: Int]

    // Shares of the species with the dimension recorded.
    let colorShare: [Double]
    let patternShare: [PatternKind: Double]
    let shapeShare: [ShapeClass: Double]
    let featureShare: [Double]
    let habitatShare: [String: Double]
    let behaviorShare: [String: Double]
    /// Natural logarithms of the recorded maximum sizes.
    let logSizes: [Double]

    static let sharedDescription = 3
    private static let markingWords: [String: PatternKind] = ["spotted": .spots, "striped": .stripes, "banded": .stripes]

    /// One everyday word for a colour or marking and a kind of animal. "Copper shark" and "blue-spotted
    /// stingray" say more than a passing description would.
    private static func isPlain(_ words: [Substring]) -> Bool {
        // "Black sea urchin", not "Red Sea parrotfish".
        let isSeaAnimal = words.dropLast().last == "sea" && MarineGroups.all.contains { $0.words.contains("sea \(words.last ?? "")") }
        let said = words.dropLast(isSeaAnimal ? 2 : 1)
        return said.count == 1 && (markingWords[String(said[0])] != nil || said[0] == "dark" || MarineColor.allCases.contains { $0.name == said[0] })
    }

    /// How many others of the kind a name ends with have its colours or markings, or no colour on record.
    private static func alsoDescribed(by words: [Substring], except owner: Int, _ profiles: [SpeciesIdentificationProfile]) -> Int {
        let kinds = Set((MarineVocabulary.lexicon[String(words.last ?? "")] ?? []).compactMap { if case .group(let id) = $0 { id } else { nil } })
        // The "Blue goby" that is a dartfish: its name doesn't describe it, so it can only be meant as a name.
        guard kinds.isEmpty || !kinds.isDisjoint(with: profiles[owner].groups) else { return 0 }
        let colors = words.dropLast().compactMap { word in (MarineVocabulary.lexicon[String(word)] ?? []).lazy.compactMap { if case .color(let color) = $0 { color } else { nil } }.first }
        let markings = words.dropLast().compactMap { markingWords[String($0)] }
        return profiles.indices.filter { index in
            let profile = profiles[index]
            guard index != owner, kinds.isEmpty || !kinds.isDisjoint(with: profile.groups) else { return false }
            let isUnknown = markings.isEmpty && profile.appearances.allSatisfy { !$0.hasColors && $0.regional.isEmpty }
            return isUnknown || profile.appearances.contains { look in
                colors.allSatisfy { color in color.fit(look.colors) >= 0.8 } && markings.allSatisfy { kind in look.patterns.contains { $0.kind == kind } }
            }
        }.count
    }

    /// "Chocolate chip star", "… sea star" and "… starfish" are one name to a diver. "Blue starfish" describes, so it isn't made from "Blue star".
    private static func starNames(_ name: String) -> [String] {
        let endings = [" sea star", " starfish", " star"]
        guard let ending = endings.first(where: name.hasSuffix) else { return [] }
        // "Purple starfish" makes no "purple star": any purple one may be called that.
        if onlyDescribes((name.dropLast(ending.count) + " starfish").split(separator: " ")) { return [] }
        return endings.map { name.dropLast(ending.count) + $0 }.filter { $0 != name && !onlyDescribes($0.split(separator: " ")) }
    }

    private static let kindsOfTwoWords = Set(MarineGroups.all.flatMap(\.words).map { DescriptionNormalizer.tokens($0).filter(\.isWord).map(\.word) }.filter { $0.count == 2 }.map { $0.joined(separator: " ") })
    private static func onlyDescribes(_ words: [Substring]) -> Bool {
        guard words.count > 1 else { return false }
        // "Striped mantis shrimp" and "brown moray eel": the last two words are the kind of animal.
        if words.count > 2, kindsOfTwoWords.contains(words.suffix(2).joined(separator: " ")) { return onlyDescribes(words.dropLast(2) + words.suffix(1)) }
        return words.enumerated().allSatisfy { offset, word in
            if offset < words.count - 1, markingWords[String(word)] != nil || word == "sea" && offset == words.count - 2 { return true }
            return (MarineVocabulary.lexicon[String(word)] ?? []).contains { concept in
                switch concept {
                case .color: offset < words.count - 1
                case .group, .animalNoun: offset == words.count - 1
                default: false
                }
            }
        }
    }

    init(pack: OfflineIdentificationPack) {
        let families = SpeciesProfileBuilder.families(of: pack.profiles)
        // Each part reads its own phrases: a phrase read twice costs less than waiting for one table.
        let built = pack.profiles.concurrentChunks { part in
            let builder = SpeciesProfileBuilder(familyOfGenus: families, enrichment: pack.enrichment)
            return part.map { builder.profile($0) }
        }
        profiles = built
        positions = Dictionary(built.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })

        var names: [String: [Int]] = [:], owners: [String: [Int]] = [:], known = Set<String>(), describing: [String: Set<Int>] = [:], plain: [String: Set<Int>] = [:], genera: [String: [Int]] = [:]
        for (index, record) in pack.profiles.enumerated() {
            let isGroupName = { (name: String) in pack.groupNames.contains(LocalObservationParser.normalize(name)) }
            var own = Set<String>(), words = Set<String>()
            if let genus = DescriptionNormalizer.tokens(SpeciesProfileBuilder.genus(record)).first(where: \.isWord)?.word { genera[genus, default: []].append(index) }
            // "Round stingray (Urobatis halleri)" is a round stingray too, as the other species of that name is.
            let shared = record.commonName.hasSuffix(" (\(record.scientificName))") ? [String(record.commonName.dropLast(record.scientificName.count + 3))] : []
            for name in [record.scientificName, record.commonName] + shared + record.aliases {
                let tokens = DescriptionNormalizer.tokens(name).filter(\.isWord).map(\.word), split = tokens.flatMap { MarineObservationParser.compound($0) ?? [$0] }
                let key = split.joined(separator: " ")
                known.formUnion(tokens); words.formUnion(split)
                let isScientific = name == record.scientificName
                guard isScientific || !(isGroupName(name) && (name != record.commonName || !key.contains(" "))) else { continue }
                let parts = key.split(separator: " ")
                // One trait and "fish" ("Blue-fish") describes; it doesn't name.
                if parts.count == 2, parts[1] == "fish", MarineVocabulary.lexicon[String(parts[0])] != nil { continue }
                if parts.count == 1, MarineVocabulary.lexicon[key] != nil { continue }
                own.insert(key)
                if name != record.commonName, Self.onlyDescribes(parts) { describing[key, default: []].insert(index) }
            }
            if built[index].groups.contains("starfish") { own.formUnion(own.flatMap(Self.starNames)) }
            // Also listed as an alias, in other letters: it is still the name.
            describing[LocalObservationParser.normalize(record.commonName)]?.remove(index)
            let main = DescriptionNormalizer.tokens(record.commonName).filter(\.isWord).flatMap { MarineObservationParser.compound($0.word) ?? [$0.word] }.map { Substring($0) }
            if Self.isPlain(main), Self.onlyDescribes(main), Self.alsoDescribed(by: main, except: index, built) >= Self.sharedDescription { plain[main.joined(separator: " "), default: []].insert(index) }
            for key in own { names[key, default: []].append(index) }
            for word in words where word.count > 2 { owners[word, default: []].append(index) }
        }
        self.names = names; self.genera = genera; describingNames = describing; plainNames = plain; nameWordOwners = owners; knownWords = known
        nameWords = Dictionary(grouping: known.filter { $0.count >= 6 && $0.allSatisfy(\.isLetter) }.sorted()) { $0.first! }.mapValues { $0.map { Array($0.utf8) } }

        let count = Double(max(built.count, 1))
        groupSizes = built.reduce(into: [:]) { sizes, profile in for group in profile.groups { sizes[group, default: 0] += 1 } }
        let colored = built.filter { $0.appearances[0].hasColors }
        colorShare = MarineColor.allCases.map { color in Self.share(colored.lazy.filter { $0.appearances[0].colors.contains(ColorSet(color)) }.count, colored.count) }
        let patterned = built.filter { $0.appearances[0].hasColors || !$0.appearances[0].patterns.isEmpty }
        patternShare = Dictionary(uniqueKeysWithValues: PatternKind.allCases.map { kind in
            (kind, Self.share(patterned.lazy.filter { profile in profile.appearances[0].patterns.contains { kind.fit($0.kind) >= 0.7 } }.count, patterned.count))
        })
        let shaped = built.filter { !$0.shapes.isEmpty }
        shapeShare = Dictionary(uniqueKeysWithValues: ShapeClass.allCases.map { shape in
            (shape, Self.share(shaped.lazy.filter { $0.shapes.union($0.groupShapes).contains { shape.fit($0) >= 0.7 } }.count, shaped.count))
        })
        featureShare = AnatomyFeature.allCases.map { feature in
            Self.share(built.lazy.filter { $0.features.union($0.nameFeatures).union($0.groupFeatures).contains(FeatureSet(feature)) }.count, Int(count))
        }
        var habitats: [String: Int] = [:], behaviors: [String: Int] = [:]
        for profile in built {
            for value in profile.habitats.union(profile.groupHabitats) { habitats[value, default: 0] += 1 }
            for value in profile.behaviors.union(profile.groupBehaviors) { behaviors[value, default: 0] += 1 }
        }
        habitatShare = habitats.mapValues { Self.share($0, Int(count)) }
        behaviorShare = behaviors.mapValues { Self.share($0, Int(count)) }
        logSizes = built.compactMap { $0.maximumSize.map { log($0) } }
    }

    /// Smoothed, so a trait of one species in a small pack isn't treated as a certainty.
    static func share(_ hits: Int, _ total: Int) -> Double { (Double(hits) + 2) / (Double(total) + 20) }
}

/// Derives profiles from records. Phrases repeat across thousands of records, so each is read once.
/// A class, so the phrase table is updated in place.
final class SpeciesProfileBuilder {
    private let parser = MarineObservationParser()
    private var phrases: [String: [DiverObservation]] = [:]
    /// Families of genera that some records leave out, from the records that give them.
    private let familyOfGenus: [String: String]

    private let enrichment: SpeciesEnrichment

    init(familyOfGenus: [String: String], enrichment: SpeciesEnrichment = .none) {
        self.enrichment = enrichment
        self.familyOfGenus = familyOfGenus
    }

    convenience init(records: [LocalSpeciesProfile], enrichment: SpeciesEnrichment = .none) {
        self.init(familyOfGenus: Self.families(of: records), enrichment: enrichment)
    }

    static func families(of records: [LocalSpeciesProfile]) -> [String: String] {
        records.reduce(into: [:]) { families, record in
            if let family = record.taxonomy?.family { families[genus(record)] = family }
        }
    }

    static func genus(_ record: LocalSpeciesProfile) -> String { String(record.scientificName.prefix { $0 != " " }) }

    private func read(_ phrase: String) -> [DiverObservation] {
        if let known = phrases[phrase] { return known }
        let observations = parser.parseRecordPhrase(phrase)
        phrases[phrase] = observations
        return observations
    }

    private static let shapeOfTerm: [String: ShapeClass] = ["serpentine": .serpentine, "elongated": .elongated, "torpedo": .torpedo, "compressed": .compressed, "oval": .compressed, "round": .round, "disk": .round, "robust": .round, "flat": .flat, "leaflike": .leaflike]
    private static let tails: [String: [AnatomyFeature]] = ["forked": [.forkedTail], "lunate": [.crescentTail, .forkedTail], "emarginate": [.crescentTail], "rounded": [.roundedTail], "pointed": [.pointedTail], "heterocercal": []]
    private static let tailShapes: Set<AnatomyFeature> = [.forkedTail, .crescentTail, .roundedTail, .pointedTail, .squareTail]
    /// Templated phrases that repeat a structured field, or that no diver sees.
    private static let fieldPrefixes = ["colours:", "markings:", "body shape:", "tail:", "mouth:", "family:", "dorsal fin:", "anal fin:"]

    func profile(_ record: LocalSpeciesProfile) -> SpeciesIdentificationProfile {
        let genus = Self.genus(record), family = record.taxonomy?.family ?? familyOfGenus[genus]
        // Some catalogues give no family; then a name that ends in the group's ("… triggerfish") tells.
        // "Sand diver" is a fish: groups of nothing in a catalogue ("diver", "dog") are never read from a name.
        let names = family == nil ? ([record.commonName] + record.aliases).map { " " + DescriptionNormalizer.key($0) } : []
        let groups = MarineGroups.all.filter { group in
            group.contains(genus: genus, family: family, order: record.taxonomy?.order, categories: Set(record.categories))
                || !(group.families.isEmpty && group.genera.isEmpty && group.categories.isEmpty) && group.id != "land animal" && names.contains { name in group.words.contains { name.hasSuffix(" " + $0) } }
        }
        var result = SpeciesIdentificationProfile(id: record.id, genus: genus, family: family, groups: Set(groups.map(\.id)))

        var main = SpeciesIdentificationProfile.Appearance()
        fill(&main, colors: record.colors, markings: record.markings)
        for marking in record.markings { if let feature = Self.featureOfMarking[marking] { result.features.insert(FeatureSet(feature)) } }
        // FishBase gives an outline and a cross-section, and the records keep both in one list.
        // Beside an outline, "oval" and "round" are the cross-section: a round eel isn't a ball.
        let outlines: Set<String> = ["torpedo", "elongated", "serpentine", "compressed", "flat"]
        let hasOutline = !outlines.isDisjoint(with: record.bodyShapes)
        result.shapes = Set(record.bodyShapes.filter { !hasOutline || !["oval", "round"].contains($0) }.compactMap { Self.shapeOfTerm[$0] })
        if let tail = record.tailShape, tail != "truncate", let found = Self.tails[tail] { result.features.insert(FeatureSet(found)); result.knowsTailShape = !found.isEmpty }
        for mouth in record.mouthAndHeadShape {
            switch mouth {
            case "tube-like mouth": result.features.insert(FeatureSet(.tubeMouth))
            case "superior mouth", "Upturned mouth": result.features.insert(FeatureSet(.upturnedMouth))
            case "terminal mouth", "inferior mouth", "protrusible mouth": break
            default: add(read(mouth), to: &main, &result, source: .recordText)
            }
        }
        let texts = (record.distinguishingFeatures + record.finAndSpineClues).filter { text in
            let lower = text.lowercased()
            return !Self.fieldPrefixes.contains { lower.hasPrefix($0) }
        }
        for text in texts { add(read(text), to: &main, &result, source: .recordText) }
        for name in [record.commonName] + record.aliases { add(read(name), to: &main, &result, source: .nameDerived) }
        result.appearances = [main]
        for variant in record.appearanceVariants {
            var appearance = SpeciesIdentificationProfile.Appearance(lifeStage: variant.lifeStage, variant: variant)
            fill(&appearance, colors: variant.colors, markings: variant.markings)
            var ignored = result
            for text in variant.distinguishingFeatures { add(read(text), to: &appearance, &ignored, source: .recordText) }
            // Where a stage lives is where the species can be met.
            result.habitats.formUnion(ignored.habitats); result.behaviors.formUnion(ignored.behaviors)
            // A variant that only records where it lives has no look to compare.
            if appearance.hasColors || !appearance.regional.isEmpty || !appearance.patterns.isEmpty { result.appearances.append(appearance) }
        }
        for form in enrichment.forms[record.id] ?? [] { add(form, to: &result) }
        if record.tailShape == "truncate" {
            // The record's own sentences are another source than its tail field.
            if !result.features.isDisjoint(with: FeatureSet(Array(Self.tailShapes))) { result.knowsTailShape = true }
            result.tailIsSetAside = !result.knowsTailShape
        }

        for group in groups {
            result.groupShapes.formUnion(group.shapes); result.groupFeatures.formUnion(FeatureSet(group.features + group.defining)); result.definingFeatures.formUnion(FeatureSet(group.defining))
            result.groupHabitats.formUnion(group.habitats); result.groupBehaviors.formUnion(group.behaviors)
        }
        result.habitats.formUnion(record.habitats)
        for behavior in record.behaviors {
            switch behavior {
            case "anemone association": result.habitats.insert("anemone")
            case "bottom-swimming": result.behaviors.insert("resting")
            case "open-water cruising": result.habitats.insert("open water")
            default: result.behaviors.insert(behavior)
            }
        }
        result.groupBehaviors.subtract(result.behaviors)
        let measured = record.measurements
        result.maximumSize = [measured?.maximumRecordedCentimeters, measured?.typicalObservedMaximumCentimeters, record.maximumSizeCentimeters].compactMap { $0 }.first { $0 > 0 }
        result.sizeIsWidth = measured?.type.isWidth ?? false
        result.sizeIsPart = measured?.type == .mantleLength || measured?.type == .carapaceLength && !result.groups.contains("turtle")
        if let low = record.minimumDepthMeters, let high = record.maximumDepthMeters, low <= high { result.depth = low...high }
        else if let high = record.maximumDepthMeters { result.depth = 0...max(0, high) }
        result.regions = Set(record.regions); result.subregions = Set(record.subregions)
        result.familiarity = Self.familiarity(record); result.occurrence = Self.occurrence(record)
        if !enrichment.languages.isEmpty { result.renown = Double(enrichment.languages[record.id] ?? 0) / Double(SpeciesEnrichment.mostLanguages) }
        return result
    }

    /// Adds what a source says beside the record. The search takes the best of the statements
    /// about a trait, never their sum, so a trait in both the record and here counts once.
    private func add(_ form: SpeciesEnrichment.Form, to profile: inout SpeciesIdentificationProfile) {
        // Where any form lives, and how, is where the species can be met.
        profile.habitats.formUnion(form.habitats); profile.behaviors.formUnion(form.behaviors)
        let stage: SpeciesLifeStage?
        if form.form == "main" { stage = nil } else if let known = SpeciesLifeStage(rawValue: form.form) { stage = known } else { return }
        let colors = form.colors.compactMap { text -> SpeciesEnrichment.ColorFact? in
            var fact = SpeciesEnrichment.color(text)
            fact?.isUnconfirmed = form.unconfirmed.contains(text)
            return fact
        }
        let patterns = form.patterns.compactMap { SpeciesEnrichment.pattern($0, source: form.unconfirmed.contains($0) ? .unconfirmed : .supplement) }
        if stage == nil {
            for feature in form.features {
                guard let known = SpeciesEnrichment.features[feature] else { continue }
                if form.unconfirmed.contains(feature), !profile.features.contains(FeatureSet(known)) { profile.unconfirmedFeatures.insert(FeatureSet(known)) }
                profile.features.insert(FeatureSet(known))
                if Self.tailShapes.contains(known) { profile.knowsTailShape = true }
            }
            profile.shapes.formUnion(form.shapes.compactMap { SpeciesEnrichment.shapes[$0] })
        }
        guard !(colors.isEmpty && patterns.isEmpty) else { return }
        let index: Int
        if let known = profile.appearances.firstIndex(where: { $0.lifeStage == stage }) { index = known } else {
            index = profile.appearances.count
            profile.appearances.append(.init(lifeStage: stage))
        }
        profile.appearances[index].add(colors: colors, patterns: patterns, superseded: form.superseded.compactMap(SpeciesEnrichment.color))
        if let stage, profile.appearances[index].variant == nil {
            let look = profile.appearances[index]
            profile.appearances[index].variant = SpeciesAppearanceVariant(id: form.form, lifeStage: stage, colors: look.colors.colors.map(\.name), markings: [], bodyShapes: [],
                minimumSizeCentimeters: nil, maximumSizeCentimeters: nil, description: "", distinguishingFeatures: [])
        }
    }

    private static let featureOfMarking: [String: AnatomyFeature] = ["spines": .longSpines, "barbels": .barbels, "teeth": .bigTeeth, "beak": .beak, "shell": .shell]

    private func fill(_ appearance: inout SpeciesIdentificationProfile.Appearance, colors: [String], markings: [String]) {
        appearance.colors = ColorSet(names: colors)
        for marking in markings {
            switch marking {
            case "spots": appearance.patterns.append(.init(kind: .spots, source: .recordField))
            case "stripes": appearance.patterns.append(.init(kind: .stripes, source: .recordField))
            case "patches": appearance.patterns.append(.init(kind: .patches, source: .recordField))
            case "saddles": appearance.patterns.append(.init(kind: .saddles, source: .recordField))
            case "eye stripe": appearance.patterns.append(.init(kind: .stripes, region: .eye, source: .recordField))
            default: break
            }
        }
    }

    private func add(_ observations: [DiverObservation], to appearance: inout SpeciesIdentificationProfile.Appearance, _ profile: inout SpeciesIdentificationProfile, source: TraitSource) {
        for item in observations where item.isPresent {
            switch item.kind {
            case .color(let color, let region, let isEdge):
                // A name says "red" loosely; only the colour it names counts.
                if region == .body, !isEdge {
                    if source == .nameDerived { appearance.nameColors.formUnion(color.main) } else { appearance.colors.formUnion(color.main) }
                } else { appearance.regional.append(.init(region: region, colors: color.main, isEdge: isEdge, source: source)) }
            case .pattern(let kind, let colors, let region, let orientation, let count):
                appearance.patterns.append(.init(kind: kind, colors: colors.reduce(into: ColorSet()) { $0.formUnion($1.main) }, region: region, orientation: orientation, count: count, source: source))
            case .feature(let feature):
                if source == .nameDerived { profile.nameFeatures.insert(FeatureSet(feature)) } else { profile.features.insert(FeatureSet(feature)) }
            case .shape(let shape) where source == .recordText && item.phrase.contains("body"): profile.shapes.insert(shape)
            case .behavior(let behavior) where source == .recordText: profile.behaviors.insert(behavior)
            case .habitat(let habitat) where source == .recordText: profile.habitats.insert(habitat)
            default: break
            }
        }
    }

    /// Species recorded from many countries, with several common names and within diving depth
    /// are met more often. Worth less than any single clue.
    private static func familiarity(_ record: LocalSpeciesProfile) -> Double {
        var value = 0.0
        if let range = record.geographicRange.range(of: "Recorded from "), let countries = Double(record.geographicRange[range.upperBound...].prefix { $0.isNumber }) {
            value += min(0.4, log(1 + countries) * 0.09)
        }
        value += min(0.3, Double(Set(record.aliases).count) * 0.05)
        if let shallowest = record.minimumDepthMeters, shallowest > 60 { value -= 0.8 }
        if record.regionalOccurrence == .rare { value -= 0.5 }
        return value
    }

    /// How often it is met, where a record says so; most records don't.
    private static func occurrence(_ record: LocalSpeciesProfile) -> Double {
        switch record.regionalOccurrence { case .common: 1.2; case .regular: 1; case .introduced: 0.8; case .unknown, .occasional, .seasonal, .rare: 0 }
    }
}

private extension SpeciesIdentificationProfile.Appearance {
    mutating func add(colors facts: [SpeciesEnrichment.ColorFact], patterns added: [SpeciesIdentificationProfile.Pattern], superseded: [SpeciesEnrichment.ColorFact]) {
        regional.removeAll { fact in fact.source == .recordText && !fact.isEdge && superseded.contains { $0.region == fact.region && $0.colors == fact.colors } }
        let isUnknown = !hasColors
        var checked = colors
        var body = ColorSet(), upper = ColorSet(), all = ColorSet()
        for fact in facts {
            if !fact.isUnconfirmed { checked.formUnion(fact.colors) }
            switch fact.region {
            case nil: all.formUnion(fact.colors)
            case .body? where !fact.isEdge: body.formUnion(fact.colors)
            case let region?:
                regional.append(.init(region: region, colors: fact.colors, isEdge: fact.isEdge, source: fact.isUnconfirmed ? .unconfirmed : .supplement))
                if [.back, .side].contains(region) { upper.formUnion(fact.colors) }
                if isUnknown, ![.eye, .mouth].contains(region) { all.formUnion(fact.colors) }
            }
        }
        patterns += added
        for pattern in added where pattern.source != .unconfirmed { checked.formUnion(pattern.colors) }
        if isUnknown { all.formUnion(added.reduce(into: ColorSet()) { $0.formUnion($1.colors) }) }
        bodyColors = body.isEmpty ? upper : body
        colors.formUnion(all.union(bodyColors))
        unconfirmedColors = colors.subtracting(checked)
    }
}
