import Foundation

/// How far a description got, for the whole search.
enum IdentificationOutcomeLevel: String, Codable, Sendable {
    /// Several independent clues, one of them distinctive, and clearly ahead of the rest.
    case strongCandidate
    case likelyCandidate
    /// More than one species fits about equally well.
    case severalPlausible
    /// The kind of animal is clear and the species isn't.
    case broadGroupOnly
    /// Too little was described to compare.
    case insufficientInformation
    /// The description is of something the catalogue doesn't have, or nothing fits it.
    case noSupportedMatch
}

/// The result's own account of itself: what was read, how sure it is and what would help.
struct IdentificationAssessment: Sendable {
    let level: IdentificationOutcomeLevel
    /// Observations the search used, in the diver's words.
    let understood: [String]
    /// What the diver said they didn't see.
    let notSeen: [String]
    /// The group most of the leading results share, when that is all that is clear.
    let group: String?
    let parsed: ParsedDescription

    /// Where an answer differs from the description, and which was used.
    var conflicts: [ObservationConflict] { parsed.conflicts }

    /// One line above the results, when they are less than a clear answer.
    var summary: String? {
        switch level {
        case .broadGroupOnly: group.map(AppCopy.groupOnlySummary)
        case .severalPlausible: AppCopy.severalPlausibleSummary
        default: nil
        }
    }
}

/// Why a species is in the results, from the evidence that ranked it.
struct MatchEvidence: Hashable, Codable, Sendable {
    /// Described traits the record supports, strongest first.
    var matched: [String] = []
    /// Described traits the record disagrees with.
    var conflicts: [String] = []
    /// Described traits the record says nothing about.
    var unrecorded: [String] = []
    /// Why this may still be wrong: how close other species are.
    var uncertainty: String? = nil
}

/// Turns evidence into a confidence, and decides when to answer at all. Confidence is a
/// relative scale for the app's match strengths; it is not a probability.
struct IdentificationConfidenceEvaluator: Sendable {
    /// Below this much description, no species is suggested.
    static let minimumInformation = 1.95

    private static let telling: Set<AnatomyFeature> = [.saw, .hammerHead, .horns, .shell, .flippers, .claws, .arms, .wings, .inflates, .eyesOneSide, .stinger, .tubeMouth, .sucker,
                                                      .carpet, .bubbleTips, .borrowedShell, .manyArms,
                                                      .gillPlume, .cerata, .clubs, .spears]

    /// How much a description says, whatever it matches: colour, size and "fish" say little.
    static func information(_ parsed: ParsedDescription) -> Double {
        var total = 0.0, colors = 0, seen = Set<String>()
        for item in parsed.observations {
            let certainty = item.certainty
            guard item.isPresent else { total += 0.15 * certainty; continue }
            switch item.kind {
            case .group(let id): total += (MarineGroups.byID[id]?.isBroad ?? true ? 0.15 : 3) * max(certainty, 0.6)
            case .color(_, let region, let isEdge):
                if region == .body && !isEdge { colors += 1; total += (colors == 1 ? 0.8 : colors <= 3 ? 0.4 : 0) * certainty } else { total += 1.3 * certainty }
            case .pattern(_, let shades, let region, let orientation, let count):
                total += (1.2 + (shades.isEmpty ? 0 : 0.5) + (region == nil ? 0 : 0.6) + (orientation == nil ? 0 : 0.2) + (count == nil ? 0 : 0.3)) * certainty
            case .shape(let shape): total += ([.boxy, .leaflike, .lumpy, .serpentine].contains(shape) ? 1.6 : 1.2) * certainty
            // Few animals have one of these, so it is a start on its own.
            case .feature(let feature) where telling.contains(feature): total += 2 * certainty
            case .feature: total += 1.4 * certainty
            case .habitat(let habitat): total += (seen.insert("habitat").inserted ? (habitat == "anemone" ? 2 : 0.5) : 0.1) * certainty
            case .behavior(let behavior) where behavior == "swaying" || behavior == "mouthbrooding" || behavior == "mound": total += 1 * certainty
            case .behavior: total += (seen.insert("behavior").inserted ? 0.6 : 0.2) * certainty
            case .size(let range): total += range.basis == .word ? 0.4 : 0.6
            case .depth: total += 0.3
            case .location: total += 0.5
            }
        }
        if !parsed.lifeStages.isEmpty { total += 0.4 }
        return total
    }

    /// Independent kinds of evidence, for the information level existing screens show.
    static func dimensions(_ parsed: ParsedDescription) -> Int {
        var kinds = Set<String>()
        for item in parsed.observations where item.isPresent && item.certainty >= 0.5 {
            switch item.kind {
            case .group: kinds.insert("group")
            case .color(_, let region, let edge): kinds.insert(region == .body && !edge ? "color" : "regional color")
            case .pattern(_, let colors, let region, _, _): kinds.insert("pattern"); if !colors.isEmpty && region != nil { kinds.insert("regional color") }
            case .shape: kinds.insert("shape")
            case .feature: kinds.insert("feature")
            case .habitat: kinds.insert("habitat")
            case .behavior: kinds.insert("behavior")
            case .size: kinds.insert("size")
            case .depth: kinds.insert("depth")
            case .location: kinds.insert("location")
            }
        }
        return kinds.count
    }

    static func informationLevel(_ parsed: ParsedDescription, namesSpecies: Bool) -> ObservationInformationLevel {
        if namesSpecies { return .sufficient }
        guard information(parsed) >= minimumInformation else { return .insufficient }
        return dimensions(parsed) >= 3 ? .sufficient : .limited
    }

    /// Contributions that separate species rather than describe the scene.
    private static let distinctive: Set<EvidenceContribution.Kind> = [.regionalColor, .pattern, .feature, .group, .shape, .color]

    /// 0...1 for one candidate, against the totals of the others. `standing` is what the leader's lead
    /// over them rests on; nil for the others, which never stand above the leader.
    static func confidence(_ item: SpeciesEvidence, best: Double, runnerUp: Double?, level: ObservationInformationLevel, decisiveNames: Int, isDisputed: Bool = false,
                           rules: ConfidenceRules = .standard, standing: LeaderStanding? = nil, isFromThinGroup: Bool = false) -> Double {
        if item.namesSpecies {
            if decisiveNames == 1 { return 0.95 }
            // Two species share the name, so the name alone can't say which: the rest of the description has to.
            return item.total >= best && (standing?.lead ?? 0) >= rules.lead ? 0.7 : 0.6
        }
        let support = item.contributions.filter { $0.value > 0.15 && rules.isDecisive($0) }, against = -item.contributions.filter { $0.value < -0.15 }.reduce(0) { $0 + $1.value }
        let evidence = max(0, item.evidence - item.contributions.filter { !rules.isDecisive($0) }.reduce(0) { $0 + max(0, $1.value) })
        var value = 1 - exp(-evidence / 6.5)
        value *= exp(-against / 5)
        let isBest = item.total >= best
        let margin = isBest ? item.total - (runnerUp ?? item.total - 3) : item.total - best
        let kinds = Set(support.map(\.kind)), telling = support.filter { distinctive.contains($0.kind) && $0.value >= 0.9 && !SpeciesEvidenceRanker.outlines.contains($0.summary) }.count
        // A close second means the description fits more than one species.
        if margin < 0.35 { value = min(value, 0.58) } else if margin < 0.9 { value = min(value, 0.64) } else if margin < 1.8 { value = min(value, 0.8) }
        if kinds.count < 3 || telling < 2 { value = min(value, 0.64) }
        if kinds.count < 4 || telling < 3 || against > 1.2 { value = min(value, 0.84) }
        // Of a group the catalogue holds little of, the animal is more likely one it lacks: being of that group is then no clue to the species.
        if isFromThinGroup, support.filter({ distinctive.contains($0.kind) && $0.kind != .group && $0.value >= 0.9 && !SpeciesEvidenceRanker.outlines.contains($0.summary) }).count < rules.thinGroupClues { value = min(value, 0.64) }
        // Family knowledge alone can't single out a species.
        let own = support.filter { $0.source != .groupKnowledge && $0.kind != .group && !SpeciesEvidenceRanker.outlines.contains($0.summary) }.reduce(0) { $0 + $1.value }
        if own < 2 { value = min(value, 0.6) }
        // The description and a later answer disagree: one of them is wrong, so nothing is sure.
        if isDisputed { value = min(value, 0.6) }
        if level == .limited { value = min(value, LocalRankingWeights.limitedConfidenceCap) }
        if isBest, let standing, standing.lead < rules.lead { value = min(value, 0.62) }
        return max(0.05, value)
    }
}

/// What a match strength may rest on. Ranking is untouched: these rules only decide how sure the
/// app sounds, and none of them names a group or a species. `Reports/Identification/CC-007F.md` has
/// what each was measured to do, and the ones that were tried and dropped.
struct ConfidenceRules: Sendable, Equatable {
    /// How far ahead a good match must be in what was described. How widely a species is known, and
    /// how its record is worded, put likely species first; they are no sign that this is the one.
    var lead = 0.3
    /// How many of the closest species it is compared with.
    var rivals = 12
    /// In that lead, a name that isn't clearly meant as one ("a black sea urchin") doesn't count: its words
    /// were already compared as traits. Nor does a trait only its name gives ("pointed-nose stingray"),
    /// against a species whose record is silent on it: that one may have it as well.
    var ignoresNames = true
    /// Statements nobody could check with their source help to rank, and never make a match look sure.
    var ignoresUnconfirmed = true

    /// Where a catalogue has less than this share of a group's species, a good match needs this many telling clues of its own.
    var thinGroupShare = 0.1, thinGroupClues = 2

    static let standard = ConfidenceRules()
    /// As it was before CC-007F, for comparison.
    static let cc007E = ConfidenceRules(lead: -.infinity, ignoresNames: false, ignoresUnconfirmed: false)

    func isThin(_ profile: SpeciesIdentificationProfile, _ index: SpeciesProfileIndex) -> Bool {
        profile.groups.contains { id in MarineGroups.byID[id]?.knownSpecies.map { Double(index.groupSizes[id] ?? 0) < Double($0) * thinGroupShare } ?? false }
    }

    func isDecisive(_ item: EvidenceContribution) -> Bool { !(ignoresUnconfirmed && item.source == .unconfirmed) }

    /// How far the leader is ahead of the closest others.
    func standing(_ leader: SpeciesEvidence, among shown: [SpeciesEvidence], _ query: ParsedDescription, _ ranker: SpeciesEvidenceRanker, _ index: SpeciesProfileIndex) -> LeaderStanding? {
        let others = shown.filter { $0.index != leader.index }.prefix(rivals)
        guard !others.isEmpty, lead > -.infinity else { return nil }
        func names(_ item: SpeciesEvidence) -> Double { ignoresNames ? item.contributions.filter { $0.kind == .name }.reduce(0) { $0 + max(0, $1.value) } : 0 }
        func unconfirmed(_ item: SpeciesEvidence, _ part: (Double) -> Double) -> Double { item.contributions.filter { !isDecisive($0) }.reduce(0) { $0 + part($1.value) } }
        let own = leader.evidence - names(leader) - unconfirmed(leader) { max(0, $0) }
        let named = ignoresNames && leader.contributions.contains { $0.source == .nameDerived && $0.value > 0 } ? ranker.clues(query, leader, index).map { $0?.isFromName == true ? max(0, $0!.value) : 0 } : []
        return others.map { other in
            // A rival keeps what nobody checked and isn't held to it: doubt never helps the leader.
            var theirs = other.evidence - names(other) - unconfirmed(other) { min(0, $0) }
            if !named.isEmpty { theirs += zip(named, ranker.clues(query, other, index)).reduce(0) { $1.1 == nil ? $0 + $1.0 : $0 } }
            return LeaderStanding(lead: own - theirs, rival: other.index)
        }.min { $0.lead < $1.lead }
    }
}

/// How far the first species is ahead of the one that comes closest, in what was described.
struct LeaderStanding: Sendable, Equatable {
    var lead: Double
    var rival: Int
}

/// Plain sentences from the evidence that ranked a species, and nothing else.
enum IdentificationExplanationBuilder {
    static func evidence(_ item: SpeciesEvidence) -> MatchEvidence {
        func unique(_ values: [String]) -> [String] { var seen = Set<String>(); return values.filter { seen.insert($0).inserted } }
        let matched = item.contributions.filter { $0.value > 0.12 }.sorted { $0.value > $1.value }.map(\.summary)
        let conflicts = item.contributions.filter { $0.value < -0.2 }.sorted { $0.value < $1.value }.map(\.summary)
        return MatchEvidence(matched: unique(matched), conflicts: unique(conflicts), unrecorded: unique(item.unrecorded))
    }

    /// What keeps a leading result from being certain. Nil when it is well ahead.
    static func uncertainty(position: Int, totals: [Double], group: String?, isVariantUnknown: Bool) -> String? {
        guard position < totals.count else { return nil }
        let own = totals[position], rivals = totals.enumerated().filter { $0.offset != position && $0.element >= own - 0.9 }.count
        if isVariantUnknown { return "Juveniles can look different, and this record describes the adult." }
        guard rivals > 0 else { return nil }
        if let group { return "Other \(group) share these features." }
        return rivals == 1 ? "Another species here fits about as well." : "Other species here fit about as well."
    }

    static func sentence(_ evidence: MatchEvidence, variant: SpeciesAppearanceVariant?) -> String {
        var text = "Fits " + list(Array(evidence.matched.prefix(5)))
        if evidence.matched.isEmpty { text = "The closest of the species compared" }
        if let variant { text += ", as the \(stageName(variant.lifeStage))" }
        if let conflict = evidence.conflicts.first { text += ". Doesn’t fit: \(conflict)" }
        return text + "."
    }

    static func stageName(_ stage: SpeciesLifeStage) -> String {
        switch stage { case .initialPhase: "initial phase"; case .terminalPhase: "terminal phase"; default: stage.rawValue }
    }

    static func list(_ values: [String]) -> String {
        guard let last = values.last else { return "" }
        return values.count == 1 ? last : values.dropLast().joined(separator: ", ") + " and " + last
    }
}

extension String {
    /// The first letter in capitals: "yellow tail" → "Yellow tail".
    var sentenceCased: String { prefix(1).uppercased() + dropFirst() }
}
