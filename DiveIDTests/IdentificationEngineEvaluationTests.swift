import Foundation
import XCTest
@testable import DiveID

/// Compares description-search engines on the development cases and on the synthetic diver
/// descriptions, all against the Global pack. Opt-in: set DIVEID_ENGINE_EVAL_REPORT to the
/// report path. DIVEID_ENGINE_EVAL_ENGINES (comma-separated) picks engines.
///
/// The benchmark's nominal holdout rows are dropped as soon as the file is decoded, and the
/// diver fixture's `check` split is reported as totals only, unless
/// DIVEID_ENGINE_EVAL_SHOW_CHECK is set.
final class IdentificationEngineEvaluationTests: XCTestCase {
    struct Acceptable: Decodable {
        var scientificNames: [String]? = nil, genera: [String]? = nil, families: [String]? = nil, categories: [String]? = nil
        func ids(in pack: OfflineIdentificationPack) -> Set<UUID> {
            let names = Set(scientificNames ?? []), genera = Set(genera ?? []), families = Set(families ?? []), categories = Set(categories ?? [])
            return Set(pack.profiles.filter { profile in
                names.contains(profile.scientificName) || genera.contains(String(profile.scientificName.prefix { $0 != " " }))
                    || profile.taxonomy?.family.map(families.contains) == true || !categories.isDisjoint(with: profile.categories)
            }.map(\.id))
        }
    }
    struct DiverCase: Decodable { let id, kind, split, description: String; let tags: [String]; let acceptable: Acceptable }
    struct DiverFixture: Decodable { let suiteID: String; let cases: [DiverCase] }
    private struct V05: Decodable {
        struct Case: Decodable { let id, description, kind: String; let expectedSpeciesIDs, acceptableSpeciesIDs: [UUID]; let maximumConfidence: Double }
        let cases: [Case]
    }
    private struct Item { let id, suite, kind, description: String; let accepted: Set<UUID>; let maximumConfidence: Double; let detailed: Bool }

    /// A result shown this confidently is a "Good match" or better.
    static let highConfidence = 0.65

    static func engine(named name: String) -> (any DescriptionSearching)? {
        switch name {
        case "previous": HybridDescriptionSearchEngine()
        case "previous-pool-100": HybridDescriptionSearchEngine(candidateLimit: 100)
        case "previous-pool-200": HybridDescriptionSearchEngine(candidateLimit: 200)
        case "previous-pool-500": HybridDescriptionSearchEngine(candidateLimit: 500)
        case "previous-all-species": StructuredDescriptionSearchEngine()
        case "evidence": EvidenceIdentificationEngine()
        case "evidence-text-50": EvidenceIdentificationEngine(policy: .textMatches(limit: 50))
        case "evidence-text-200": EvidenceIdentificationEngine(policy: .textMatches(limit: 200))
        case "evidence-text-traits-200": EvidenceIdentificationEngine(policy: .textAndTraits(limit: 200))
        // The enrichment, without the rule that a known body colour counts for more.
        case "evidence-listed-colours":
            { var weights = EvidenceWeights.standard; weights.usesBodyColors = false; return EvidenceIdentificationEngine(ranker: SpeciesEvidenceRanker(weights: weights)) }()
        // The same engine on the species records alone, as before CC-006.
        case "evidence-records-only": RecordsOnlyEngine()
        // "evidence-wording-1.5": the same engine with another weight on the record's wording.
        case let name where name.hasPrefix("evidence-wording-"):
            Double(name.dropFirst("evidence-wording-".count)).map { value in
                var weights = EvidenceWeights.standard; weights.wording = value
                return EvidenceIdentificationEngine(ranker: SpeciesEvidenceRanker(weights: weights))
            }
        default: nil
        }
    }

    /// Leaves the enrichment out. The stripped pack is kept, so its preparation is timed once.
    private actor RecordsOnlyEngine: DescriptionSearching {
        private var stripped: OfflineIdentificationPack?
        func search(description: String, pack: OfflineIdentificationPack) async throws -> DescriptionSearchResult {
            let own = stripped ?? OfflineIdentificationPack(metadata: pack.metadata, profiles: pack.profiles, persistentContentKey: pack.persistentContentKey)
            stripped = own
            return try await EvidenceIdentificationEngine().search(description: description, pack: own)
        }
    }

    /// Explains searches: DIVEID_EXPLAIN is a file with one description per line.
    /// Docs/IDENTIFICATION_ENGINE.md#explain-a-search.
    func testExplainDescriptions() async throws {
        guard let path = ProcessInfo.processInfo.environment["DIVEID_EXPLAIN"] else { throw XCTSkip("Set DIVEID_EXPLAIN to a file of descriptions to explain.") }
        // Another pack than Global: DIVEID_EXPLAIN_PACK=tropical-pacific.
        let packID = ProcessInfo.processInfo.environment["DIVEID_EXPLAIN_PACK"].flatMap(OfflineIdentificationPackID.init(rawValue:)) ?? .global
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: packID)
        for line in try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n") {
            print(try await IdentificationDiagnostics.explain(String(line), pack: pack) + "\n")
        }
    }

    /// Where the time goes, stage by stage, over the same descriptions.
    private func stageTimings(_ descriptions: [String], _ pack: OfflineIdentificationPack) async throws -> [String: Any] {
        func timed<T>(_ work: () async throws -> T) async rethrows -> (T, Double) {
            let start = ContinuousClock.now, value = try await work()
            return (value, Self.milliseconds(start.duration(to: .now)))
        }
        let (index, profiles) = await timed { SpeciesProfileIndex(pack: pack) }
        let (documents, text) = try await timed { try await SearchIndexStore(directory: nil).index(pack: pack, builder: SpeciesSearchDocumentBuilder()) }
        let parser = MarineObservationParser(index: index), ranker = SpeciesEvidenceRanker(), retriever = BM25SpeciesCandidateRetriever()
        var stages: [String: [Double]] = [:]
        for description in descriptions {
            let (parsed, reading) = await timed { parser.parse(description) }
            let (_, retrieval) = try await timed { try await retriever.retrieve(query: parsed.normalized, index: documents, limit: 50) }
            let (_, ranking) = try await timed { try ranker.rank(parsed, index: index) }
            stages["read", default: []].append(reading); stages["textMatch", default: []].append(retrieval); stages["rankEverySpecies", default: []].append(ranking)
        }
        return stages.mapValues { values in let sorted = values.sorted(); return ["medianMs": Self.round2(sorted[sorted.count / 2]), "p95Ms": Self.round2(sorted[sorted.count * 95 / 100])] as [String: Double] }
            .merging(["profileIndexBuildMs": profiles.rounded(), "textIndexBuildMs": text.rounded()]) { $1 }
    }

    func testCompareEnginesOnDevelopmentDescriptions() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["DIVEID_ENGINE_EVAL_REPORT"] else { throw XCTSkip("Set DIVEID_ENGINE_EVAL_REPORT to compare the engines.") }
        let showCheck = environment["DIVEID_ENGINE_EVAL_SHOW_CHECK"] != nil
        let names = (environment["DIVEID_ENGINE_EVAL_ENGINES"] ?? "previous,evidence").split(separator: ",").map(String.init)
        let repository = TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment)
        let loadStart = ContinuousClock.now
        let pack = try await repository.loadPack(id: .global)
        let loadMilliseconds = Self.milliseconds(loadStart.duration(to: .now))
        let v05 = try JSONDecoder().decode(V05.self, from: Data(contentsOf: TestResources.fixture(named: "V05Development.v2")))
        let benchmark = try JSONDecoder().decode([IdentificationBenchmarkCase].self,
            from: Data(contentsOf: TestResources.fixture(named: "CaribbeanIdentificationBenchmark"))).filter { $0.split == "development" }
        let diver = try JSONDecoder().decode(DiverFixture.self, from: Data(contentsOf: TestResources.fixture(named: "DiverDescriptions.v1")))
        let items = v05.cases.map { Item(id: $0.id, suite: "development", kind: $0.kind, description: $0.description, accepted: Set($0.expectedSpeciesIDs), maximumConfidence: $0.maximumConfidence, detailed: true) }
            + benchmark.map { Item(id: $0.id, suite: "development", kind: $0.expectedNoUsefulMatch ? "noMatch" : "identification", description: $0.description,
                                   accepted: Set($0.expectedSpeciesIDs), maximumConfidence: $0.informationLevel == .limited ? 0.64 : 1, detailed: true) }
            + diver.cases.map { Item(id: $0.id, suite: "diver-" + $0.split, kind: $0.kind, description: $0.description, accepted: $0.acceptable.ids(in: pack),
                                     maximumConfidence: 1, detailed: $0.split == "tuning" || showCheck) }
        var engines: [[String: Any]] = []
        for name in names {
            let engine = try XCTUnwrap(Self.engine(named: name), "unknown engine \(name)")
            let before = Self.residentMegabytes()
            let coldStart = ContinuousClock.now
            _ = try await engine.search(description: "brown fish with a long tail", pack: pack)
            let cold = Self.milliseconds(coldStart.duration(to: .now))
            var tallies: [String: Tally] = [:], rows: [[String: Any]] = [], timings: [Double] = []
            for item in items {
                let start = ContinuousClock.now
                let result = try await engine.search(description: item.description, pack: pack)
                timings.append(Self.milliseconds(start.duration(to: .now)))
                let rank = result.candidates.firstIndex { item.accepted.contains($0.profile.id) }.map { $0 + 1 }
                let poolRank = result.retrievedSpeciesIDs.firstIndex { item.accepted.contains($0) }.map { $0 + 1 }
                let top = result.candidates.first
                tallies[item.suite, default: Tally()].add(kind: item.kind, rank: rank, poolRank: poolRank, topConfidence: top?.score,
                    topAccepted: rank == 1, compliant: result.candidates.allSatisfy { $0.score.isFinite && $0.score >= 0 && $0.score <= item.maximumConfidence
                        && ($0.informationLevel != .limited || $0.score <= LocalRankingWeights.limitedConfidenceCap) })
                if item.detailed {
                    rows.append(["id": item.id, "suite": item.suite, "kind": item.kind, "description": item.description,
                                 "rank": rank.map { $0 as Any } ?? NSNull(), "poolRank": poolRank.map { $0 as Any } ?? NSNull(),
                                 "top3": result.candidates.prefix(3).map { "\($0.profile.commonName) (\($0.profile.scientificName))" },
                                 "topConfidence": top.map { ($0.score * 1000).rounded() / 1000 as Any } ?? NSNull(),
                                 "topEvidence": top?.matchedEvidence ?? [], "topConflicts": top?.conflictingEvidence ?? []])
                }
            }
            timings.sort()
            let performance: [String: Any] = ["firstQueryIncludingIndexMs": cold.rounded(), "medianMs": Self.round2(timings[timings.count / 2]),
                "p95Ms": Self.round2(timings[timings.count * 95 / 100]), "maximumMs": Self.round2(timings.last ?? 0),
                "residentGrowthMB": (Self.residentMegabytes() - before).rounded()]
            engines.append(["engine": name, "totals": tallies.mapValues(\.json), "performance": performance, "rows": rows])
            for suite in tallies.keys.sorted() { print("ENGINE-EVAL \(name) \(suite) \(tallies[suite]!.line)") }
            print("ENGINE-EVAL \(name) performance \(performance)")
        }
        let stages = environment["DIVEID_ENGINE_EVAL_STAGES"] == nil ? [:] : try await stageTimings(items.map(\.description), pack)
        if !stages.isEmpty { print("ENGINE-EVAL stages \(stages)") }
        let report: [String: Any] = ["schemaVersion": 1, "evidenceEngineStages": stages, "pack": "\(pack.metadata.id.rawValue):\(pack.metadata.packVersion)", "speciesCount": pack.profiles.count,
            "catalogueLoadMs": loadMilliseconds.rounded(), "environment": Self.environmentDescription, "engines": engines,
            "note": "Development and synthetic descriptions only. The benchmark holdout was not run. The diver check split is reported as totals."]
        try (JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) + Data([10])).write(to: URL(fileURLWithPath: path))
    }

    private struct Tally {
        var positive = 0, top1 = 0, top3 = 0, top5 = 0, top10 = 0, recall50 = 0, recallAny = 0, reciprocal = 0.0, positiveAbstained = 0
        var negative = 0, negativeEmpty = 0, uncertain = 0, uncertainQuiet = 0, falseHigh = 0, compliant = 0, cases = 0, high = 0
        mutating func add(kind: String, rank: Int?, poolRank: Int?, topConfidence: Double?, topAccepted: Bool, compliant ok: Bool) {
            cases += 1; if ok { compliant += 1 }
            let isHigh = (topConfidence ?? 0) >= highConfidence
            if isHigh { high += 1 }
            switch kind {
            case "identification", "species", "broadGroup":
                positive += 1
                if let rank { reciprocal += 1 / Double(rank); if rank <= 1 { top1 += 1 }; if rank <= 3 { top3 += 1 }; if rank <= 5 { top5 += 1 }; if rank <= 10 { top10 += 1 } }
                if let poolRank { recallAny += 1; if poolRank <= 50 { recall50 += 1 } }
                if topConfidence == nil { positiveAbstained += 1 }
                if isHigh && !topAccepted { falseHigh += 1 }
            case "noMatch", "abstain":
                negative += 1; if topConfidence == nil { negativeEmpty += 1 }; if isHigh { falseHigh += 1 }
            case "outsideCatalogue", "notInCatalogue":
                uncertain += 1; if !isHigh { uncertainQuiet += 1 } else { falseHigh += 1 }
            default: break
            }
        }
        var json: [String: Any] {
            ["cases": cases, "positive": positive, "top1": top1, "top3": top3, "top5": top5, "top10": top10, "recallAt50": recall50, "recall": recallAny,
             "meanReciprocalRank": round2(positive == 0 ? 0 : reciprocal / Double(positive) * 100) / 100, "positiveAbstained": positiveAbstained,
             "mustAbstain": negative, "abstained": negativeEmpty, "notCovered": uncertain, "notCoveredWithoutHighConfidence": uncertainQuiet,
             "highConfidence": high, "falseHighConfidence": falseHigh, "confidenceCompliant": compliant]
        }
        var line: String { "n=\(positive) top1=\(top1) top3=\(top3) top5=\(top5) top10=\(top10) r50=\(recall50) r=\(recallAny) mrr=\(round2(positive == 0 ? 0 : reciprocal / Double(positive) * 100) / 100) abst=\(negativeEmpty)/\(negative) posAbst=\(positiveAbstained) notCovered=\(uncertainQuiet)/\(uncertain) high=\(high) falseHigh=\(falseHigh) conf=\(compliant)/\(cases)" }
    }

    static func round2(_ value: Double) -> Double { (value * 100).rounded() / 100 }
    static func milliseconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) * 1000 + Double(parts.attoseconds) / 1e15
    }
    /// Resident memory from /proc (Linux); 0 elsewhere.
    static func residentMegabytes() -> Double {
        guard let text = try? String(contentsOfFile: "/proc/self/statm", encoding: .utf8) else { return 0 }
        let fields = text.split(separator: " ")
        return fields.count > 1 ? (Double(fields[1]) ?? 0) * 4096 / 1_048_576 : 0
    }
    static var environmentDescription: String {
#if DEBUG
        let configuration = "Debug"
#else
        let configuration = "Release"
#endif
        return "\(configuration), \(ProcessInfo.processInfo.operatingSystemVersionString), \(ProcessInfo.processInfo.activeProcessorCount) cores; not an iPhone"
    }
}
