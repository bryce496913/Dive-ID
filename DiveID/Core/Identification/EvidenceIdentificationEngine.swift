import Foundation

/// The profile index of each catalogue content: built once, off the main thread, shared by
/// every search, and rebuilt when the content changes. It is derived from the pack in
/// memory and never written to disk, so there is no stored copy to go stale or be damaged.
actor SpeciesProfileIndexStore {
    static let shared = SpeciesProfileIndexStore()
    private let capacity: Int
    private var tasks: [String: Task<SpeciesProfileIndex, Never>] = [:]
    private var order: [String] = []
    private(set) var builds = 0

    init(capacity: Int = 3) { self.capacity = capacity }

    nonisolated static func key(_ pack: OfflineIdentificationPack) -> String {
        "\(pack.metadata.id.rawValue):\(pack.metadata.packVersion):\(pack.profiles.count):\(pack.contentFingerprint):\(SpeciesIdentificationProfile.version)"
    }

    /// Starts building in the background; the first search then finds it ready or joins it.
    @discardableResult
    func prepare(_ pack: OfflineIdentificationPack, priority: TaskPriority = .utility) -> Task<SpeciesProfileIndex, Never> {
        let key = Self.key(pack)
        order.removeAll { $0 == key }; order.append(key)
        while order.count > capacity { tasks.removeValue(forKey: order.removeFirst()) }
        if let existing = tasks[key] { return existing }
        builds += 1
        let task = Task.detached(priority: priority) { SpeciesProfileIndex(pack: pack) }
        tasks[key] = task
        return task
    }

    func index(for pack: OfflineIdentificationPack) async throws -> SpeciesProfileIndex {
        try await SearchIndexStore.value(of: prepare(pack, priority: Task.currentPriority))
    }
}

/// Which species are scored in full.
enum CandidatePolicy: Sendable, Equatable {
    /// Every species. With profiles prepared this costs tens of milliseconds, and no species
    /// can be lost before ranking.
    case allSpecies
    /// Only the best text matches; kept to measure what a text stage loses.
    case textMatches(limit: Int)
    /// Text matches, and the species that share the described group, shape or features.
    case textAndTraits(limit: Int)
}

/// Identifies species from a description: read it into observations, compare those with every
/// species' recorded traits, then decide how much the evidence supports. Offline and
/// deterministic. Docs/IDENTIFICATION_ENGINE.md describes each stage.
struct EvidenceIdentificationEngine: DescriptionSearching {
    var policy = CandidatePolicy.allSpecies
    var ranker = SpeciesEvidenceRanker()
    var store = SpeciesProfileIndexStore.shared
    /// How questions are chosen and answers weighed.
    var refining = IdentificationRefinementService()
    /// What a good or strong match may rest on.
    var confidence = ConfidenceRules.standard
    /// The best text matches that count. The next one counts for nothing, though the last of these
    /// often has more than half of what the best has.
    static let wordingLimit = 50
    static let resultLimit = 10

    func search(description: String, pack: OfflineIdentificationPack) async throws -> DescriptionSearchResult {
        try await trace(description: description, pack: pack).result
    }

    /// A search with the diver's later answers, and what is worth asking next. Without answers
    /// the results are exactly those of the description alone.
    func search(description: String, refinement: SearchRefinement?, pack: OfflineIdentificationPack) async throws -> DescriptionSearchResult {
        let found = try await guidedTrace(description: description, refinement: refinement, pack: pack)
        var result = found.trace.result
        result.guidance = found.guidance
        return result
    }

    func guidedTrace(description: String, refinement: SearchRefinement?, pack: OfflineIdentificationPack) async throws -> (trace: Trace, guidance: RefinementGuidance) {
        let index = try await store.index(for: pack)
        try Task.checkCancellation()
        let parser = MarineObservationParser(index: index)
        let reading = RefinementReader.read(parser.parse(description), refinement, parser: parser, ignoresEmptyNo: refining.ignoresEmptyNo, visualAddsWording: refining.visualAddsWording)
        let balance = try await refining.weighing.balance(reading, ranker: ranker, index: index, catalogue: SpeciesProfileIndexStore.key(pack))
        let trace = try await trace(description: description, reading: reading.parsed, pack: pack, comparesAnyway: true, balance: balance,
                                    wordingLimit: refining.comparesAllWording && reading.hasAnswers ? .max : Self.wordingLimit)
        try Task.checkCancellation()
        var guidance = refining.guidance(for: trace, index: index, settled: reading.settled, setAside: reading.setAside,
                                         unsure: Set((refinement?.guided ?? []).filter { $0.response == .notSure }.compactMap { RefinementTopic(rawValue: $0.topic) }))
        guidance.described = reading.described
        return (trace, guidance)
    }

    /// A search with everything it worked from, for tests and developer diagnostics.
    struct Trace: Sendable {
        let result: DescriptionSearchResult
        let parsed: ParsedDescription
        let information: Double
        let ranked: [SpeciesEvidence]
        let candidateCount: Int
        /// Every species in order of evidence, for choosing questions: also when too little was
        /// described to show any of them. Empty when no species was compared.
        var compared: [SpeciesEvidence] = []
        /// The description names one species.
        var isNamed = false
        /// What the leader's lead rests on.
        var standing: LeaderStanding? = nil
    }

    /// `reading` replaces what is read from the description, when later answers add to it.
    /// `comparesAnyway` ranks the species for a follow-up question even when none can be shown.
    func trace(description: String, reading: ParsedDescription? = nil, pack: OfflineIdentificationPack, comparesAnyway: Bool = false, balance: [Double] = [], wordingLimit: Int = Self.wordingLimit) async throws -> Trace {
        try Task.checkCancellation()
        // The first search needs both indexes; building them side by side takes as long as the slower one.
        if ranker.weights.wording > 0 { await SearchIndexStore.shared.prepare(pack: pack, builder: SpeciesSearchDocumentBuilder()) }
        let index = try await store.index(for: pack)
        try Task.checkCancellation()
        let parsed = reading ?? MarineObservationParser(index: index).parse(description)
        let regions = RegionCompatibilityResolver.locations(in: description)
        let analysis = DescriptionQueryAnalysis(observedRegions: regions, packRegionCompatibility: RegionCompatibilityResolver().compatibility(
            observedRegions: regions, supportedRegions: Set(pack.metadata.regionAliases)))
        let information = IdentificationConfidenceEvaluator.information(parsed)

        func answer(_ level: IdentificationOutcomeLevel, _ candidates: [DescriptionSearchCandidate] = [], _ compared: [UUID] = [], group: String? = nil) -> DescriptionSearchResult {
            let understood = parsed.observations.filter { !$0.phrase.isEmpty }.map { ($0.isPresent ? "" : "not ") + $0.phrase }
            var seen = Set<String>()
            return DescriptionSearchResult(candidates: candidates, queryAnalysis: analysis, retrievedSpeciesIDs: compared, retrievalLimit: pack.profiles.count,
                assessment: IdentificationAssessment(level: level, understood: understood.filter { seen.insert($0).inserted }, notSeen: parsed.unobserved, group: group, parsed: parsed))
        }

        let names = ranker.nameMatches(parsed, index: index)
        let decisive = names.values.filter(\.isDecisive).count
        // A nudibranch or a dolphin: the animal is clear, and the catalogue has none.
        let named = parsed.observations.filter { if case .group(let id) = $0.kind { return $0.isPresent && $0.certainty >= 0.8 && MarineGroups.byID[id]?.isBroad == false }; return false }
        let isOutside = !named.isEmpty && named.allSatisfy { if case .group(let id) = $0.kind { return index.groupSizes[id] == nil }; return false }
        if isOutside, decisive == 0 { return Trace(result: answer(.noSupportedMatch), parsed: parsed, information: information, ranked: [], candidateCount: 0) }
        let level = IdentificationConfidenceEvaluator.informationLevel(parsed, namesSpecies: decisive > 0)
        guard level != .insufficient || !names.isEmpty else {
            return Trace(result: answer(.insufficientInformation), parsed: parsed, information: information, ranked: [], candidateCount: 0,
                         compared: comparesAnyway ? try ranker.rank(parsed, index: index, balance: balance) : [])
        }

        let wording = ranker.weights.wording > 0 ? try await self.wording(parsed.wordingQuery, index, pack, limit: wordingLimit) : [:]
        let candidates = try await self.candidates(description, parsed, index, pack)
        let ranked = try ranker.rank(parsed, index: index, among: candidates, wording: wording, balance: balance)
        try Task.checkCancellation()
        // Evidence, not familiarity, admits a result.
        // A species' name and nothing else is a lookup: its relatives aren't possible matches.
        let isLookup = decisive > 0 && parsed.observations.allSatisfy { if case .group = $0.kind { return true }; return false }
        let supported = ranked.filter { $0.namesSpecies || !isLookup && $0.evidence >= 0.75 }
        guard let first = supported.first else {
            return Trace(result: answer(.noSupportedMatch, [], ranked.map { index.profiles[$0.index].id }), parsed: parsed, information: information, ranked: ranked, candidateCount: ranked.count, compared: ranked, isNamed: decisive == 1)
        }
        let shown = Array(supported.prefix(Self.resultLimit))
        let isDisputed = parsed.conflicts.contains { !$0.isSettled }
        var previous = 1.0
        let totals = shown.map(\.total), group = Self.sharedGroup(shown, index)
        let standing = first.namesSpecies && decisive == 1 ? nil : confidence.standing(first, among: Array(supported.prefix(confidence.rivals + 1)), parsed, ranker, index)
        let results = shown.enumerated().map { position, item -> DescriptionSearchCandidate in
            let record = pack.profiles[item.index]
            let own = IdentificationConfidenceEvaluator.confidence(item, best: first.total, runnerUp: shown.count > 1 ? shown[1].total : nil, level: level, decisiveNames: decisive, isDisputed: isDisputed,
                                                                   rules: confidence, standing: position == 0 ? standing : nil, isFromThinGroup: confidence.isThin(index.profiles[item.index], index))
            // Never more confident than the result above it.
            previous = min(previous, own)
            var evidence = IdentificationExplanationBuilder.evidence(item)
            if !item.namesSpecies {
                evidence.uncertainty = IdentificationExplanationBuilder.uncertainty(position: position, totals: totals, group: group?.plural,
                    isVariantUnknown: parsed.lifeStages.contains(.juvenile) && index.profiles[item.index].appearances[item.appearance].lifeStage != .juvenile)
            }
            return DescriptionSearchCandidate(profile: record, rawScore: item.evidence, retrievalRelevance: nil, orderingScore: item.total, score: previous,
                matchedEvidence: evidence.matched, conflictingEvidence: evidence.conflicts, informationLevel: item.namesSpecies ? .sufficient : level,
                matchedAppearanceVariant: index.profiles[item.index].appearances[item.appearance].variant, evidence: evidence)
        }
        let outcome = Self.outcome(results, shown, group)
        return Trace(result: answer(outcome, results, ranked.map { index.profiles[$0.index].id }, group: group?.plural), parsed: parsed, information: information, ranked: ranked, candidateCount: ranked.count, compared: ranked, isNamed: decisive == 1, standing: standing)
    }

    /// The narrowest group the leading results share.
    private static func sharedGroup(_ shown: [SpeciesEvidence], _ index: SpeciesProfileIndex) -> MarineGroup? {
        let leading = shown.prefix(5).map { index.profiles[$0.index].groups }
        let shared = leading.dropFirst().reduce(leading.first ?? []) { $0.intersection($1) }
        return shared.compactMap { MarineGroups.byID[$0] }.filter { !$0.isBroad }.min { (index.groupSizes[$0.id] ?? 0, $0.id) < (index.groupSizes[$1.id] ?? 0, $1.id) }
    }

    private static func outcome(_ results: [DescriptionSearchCandidate], _ shown: [SpeciesEvidence], _ group: MarineGroup?) -> IdentificationOutcomeLevel {
        let top = results[0].score
        if top >= 0.85 { return .strongCandidate }
        if top >= 0.65 { return .likelyCandidate }
        if group != nil, shown.count > 3, shown[0].total - shown[min(4, shown.count - 1)].total < 1.2 { return .broadGroupOnly }
        return shown.count == 1 ? .likelyCandidate : .severalPlausible
    }

    /// The text index's best matches, 0...1 of the best. The structured traits say what fits; this
    /// uses what only the record's prose has. Without the index the search still works.
    private func wording(_ description: String, _ index: SpeciesProfileIndex, _ pack: OfflineIdentificationPack, limit: Int) async throws -> [Int: Double] {
        let found: [RetrievedSpeciesCandidate]
        do {
            let documents = try await SearchIndexStore.shared.index(pack: pack, builder: SpeciesSearchDocumentBuilder())
            found = try await BM25SpeciesCandidateRetriever().retrieve(query: description, index: documents, limit: limit)
        } catch is CancellationError { throw CancellationError() } catch { return [:] }
        let best = found.map(\.retrievalScore).max() ?? 0
        guard best > 0 else { return [:] }
        return found.reduce(into: [:]) { result, item in if let position = index.positions[item.speciesID] { result[position] = item.retrievalScore / best } }
    }

    private func candidates(_ description: String, _ parsed: ParsedDescription, _ index: SpeciesProfileIndex, _ pack: OfflineIdentificationPack) async throws -> [Int]? {
        let limit: Int, addsTraits: Bool
        switch policy {
        case .allSpecies: return nil
        case .textMatches(let value): (limit, addsTraits) = (value, false)
        case .textAndTraits(let value): (limit, addsTraits) = (value, true)
        }
        let documents = try await SearchIndexStore.shared.index(pack: pack, builder: SpeciesSearchDocumentBuilder())
        let found = Set(try await BM25SpeciesCandidateRetriever().retrieve(query: description, index: documents, limit: limit).map(\.speciesID))
        var groups = Set<String>(), shapes = Set<ShapeClass>(), features = FeatureSet()
        if addsTraits {
            for item in parsed.observations where item.isPresent {
                switch item.kind { case .group(let id) where MarineGroups.byID[id]?.isBroad == false: groups.insert(id); case .shape(let shape): shapes.insert(shape); case .feature(let feature): features.insert(FeatureSet(feature)); default: break }
            }
        }
        return index.profiles.indices.filter { position in
            let profile = index.profiles[position]
            return found.contains(profile.id) || !groups.isDisjoint(with: profile.groups) || !shapes.isDisjoint(with: profile.shapes.union(profile.groupShapes))
                || !features.isDisjoint(with: profile.features.union(profile.nameFeatures).union(profile.groupFeatures))
        }
    }
}

extension MarineObservationParser {
    init(index: SpeciesProfileIndex) { self.init(knownWords: index.knownWords, nameWords: index.nameWords) }
}
