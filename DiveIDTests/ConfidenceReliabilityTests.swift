import Foundation
import XCTest
@testable import DiveID

/// How far the app's match strengths can be trusted, apart from how well it ranks.
///
/// Each scenario says what a diver's guide could settle from its words: one species, a few, only
/// the kind of animal, or nothing the catalogue has. A good or strong match is then right, or claims
/// too much. The scenarios were written before any rule was changed; the check set reports totals only
/// (`Data/Evaluation/ConfidenceProtocol.v1.json`).
///
/// DIVEID_CONFIDENCE_REPORT names a report. DIVEID_CONFIDENCE_CHECK also runs the check set.
/// DIVEID_GUIDED_POLICIES picks the engines, as in `GuidedPolicyComparisonTests`.
final class ConfidenceReliabilityTests: XCTestCase {
    struct Scenario: Decodable {
        let id, kind, expects, description: String
        var species: String?, accept: [String]?, answers: [[String]]?, animal: String?
    }
    struct Fixture: Decodable { let suiteID, provenance: String; let isFrozen: Bool; let scenarios: [Scenario] }
    struct Outcome { let scenario: Scenario; let rank: Int?; let score, runnerUp: Double; let top: String; let isRight: Bool; let level: String; let trace: EvidenceIdentificationEngine.Trace }

    static let good = 0.65, strong = 0.85

    static func fixture(_ name: String) throws -> Fixture { try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: TestResources.fixture(named: name))) }

    static func refinement(_ scenario: Scenario) throws -> SearchRefinement? {
        guard let answers = scenario.answers, !answers.isEmpty else { return nil }
        return SearchRefinement(guided: try answers.map { pair in
            let topic = try XCTUnwrap(RefinementTopic(rawValue: pair[0]), "\(scenario.id): no question \(pair[0])")
            XCTAssertNotNil(topic.choice(pair[1]), "\(scenario.id): no choice \(pair[1])")
            return GuidedAnswer(topic, .option(pair[1]), offered: topic.choices.map(\.key))
        })
    }

    static func outcomes(_ fixture: Fixture, _ pack: OfflineIdentificationPack, _ engine: @escaping @Sendable () -> EvidenceIdentificationEngine) async throws -> [Outcome] {
        let names = Set(pack.profiles.map(\.scientificName))
        return try await withThrowingTaskGroup(of: Outcome.self) { group in
            var waiting = fixture.scenarios[...], found: [Outcome] = []
            func start() {
                guard let next = waiting.popFirst() else { return }
                group.addTask {
                    let accepted = Set(([next.species].compactMap { $0 }) + (next.accept ?? []))
                    XCTAssertTrue(accepted.isSubset(of: names), "\(next.id): not in the catalogue")
                    let trace = try await engine().guidedTrace(description: next.description, refinement: refinement(next), pack: pack).trace
                    let shown = trace.result.candidates
                    return Outcome(scenario: next, rank: shown.firstIndex { accepted.contains($0.profile.scientificName) }.map { $0 + 1 }, score: shown.first?.score ?? 0, runnerUp: shown.dropFirst().first?.score ?? 0,
                                   top: shown.first?.profile.scientificName ?? "none", isRight: shown.first.map { accepted.contains($0.profile.scientificName) } ?? false, level: trace.result.assessment?.level.rawValue ?? "", trace: trace)
                }
            }
            for _ in 0..<3 { start() }
            while let done = try await group.next() { found.append(done); start() }
            return found.sorted { $0.scenario.id < $1.scenario.id }
        }
    }

    /// Ranking and confidence apart. "Settled" are the scenarios whose words name one species.
    static func totals(_ outcomes: [Outcome]) -> [String: Any] {
        let named = outcomes.filter { $0.scenario.species != nil }, settled = outcomes.filter { $0.scenario.expects == "confident" }
        let open = outcomes.filter { $0.scenario.expects != "confident" }, unknown = outcomes.filter { $0.scenario.expects == "absent" }, groups = outcomes.filter { $0.scenario.expects == "group" }
        func within(_ limit: Int) -> Int { named.filter { ($0.rank ?? .max) <= limit }.count }
        func band(_ list: [Outcome], _ right: Bool) -> [String: Int] {
            let own = list.filter { $0.isRight == right }
            return ["good": own.filter { $0.score >= good && $0.score < strong }.count, "strong": own.filter { $0.score >= strong }.count]
        }
        let right = named.filter { $0.isRight && $0.score >= good }.count, wrong = outcomes.filter { !$0.isRight && $0.score >= good }.count
        return ["scenarios": outcomes.count, "withASpecies": named.count, "top1": within(1), "top3": within(3), "top10": within(10),
                "right": band(outcomes, true), "wrong": band(outcomes, false), "rightConfident": right, "wrongConfident": wrong,
                "settled": settled.count, "settledAndConfident": settled.filter { $0.isRight && $0.score >= good }.count,
                "openAndConfident": open.filter { $0.score >= good }.count, "group": groups.count, "groupAndConfident": groups.filter { $0.score >= good }.count,
                "absent": unknown.count, "absentAndConfident": unknown.filter { $0.score >= good }.count, "absentAndNothingShown": unknown.filter { $0.trace.result.candidates.isEmpty }.count,
                "nothingShown": outcomes.filter { $0.trace.result.candidates.isEmpty }.count,
                "possible": outcomes.filter { !$0.trace.result.candidates.isEmpty && $0.score < good }.count,
                "levels": Dictionary(grouping: outcomes, by: \.level).mapValues(\.count)]
    }

    static func line(_ totals: [String: Any]) -> String {
        "n\(totals["withASpecies"]!) \(totals["top1"]!)/\(totals["top3"]!)/\(totals["top10"]!) | right \(totals["right"]!) wrong \(totals["wrong"]!) | settled \(totals["settledAndConfident"]!)/\(totals["settled"]!) open \(totals["openAndConfident"]!) group \(totals["groupAndConfident"]!)/\(totals["group"]!) absent \(totals["absentAndConfident"]!)/\(totals["absent"]!)"
    }

    func testConfidenceOnTheWrittenScenarios() async throws {
        let environment = ProcessInfo.processInfo.environment, development = try Self.fixture("ConfidenceDevelopment.v1"), check = try Self.fixture("ConfidenceCheck.v1")
        XCTAssertGreaterThanOrEqual(development.scenarios.count + check.scenarios.count, 150)
        XCTAssertTrue(check.isFrozen); XCTAssertFalse(development.isFrozen)
        XCTAssertTrue(Set(development.scenarios.map(\.description)).isDisjoint(with: check.scenarios.map(\.description)))
        guard let path = environment["DIVEID_CONFIDENCE_REPORT"] else { throw XCTSkip("Set DIVEID_CONFIDENCE_REPORT to measure confidence.") }
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        var results: [[String: Any]] = []
        for policy in (environment["DIVEID_GUIDED_POLICIES"] ?? "CC-007B").split(separator: ",").map(String.init) {
            let engine = try XCTUnwrap(GuidedPolicyComparisonTests.engine(policy), "no policy \(policy)")
            for fixture in [development] + (environment["DIVEID_CONFIDENCE_CHECK"] == nil ? [] : [check]) {
                let outcomes = try await Self.outcomes(fixture, pack, engine), totals = Self.totals(outcomes)
                FileHandle.standardError.write(Data("CONFIDENCE \(fixture.suiteID) \(policy) \(Self.line(totals))\n".utf8))
                var result: [String: Any] = ["suite": fixture.suiteID, "policy": policy, "totals": totals]
                if !fixture.isFrozen {
                    result["kinds"] = Dictionary(grouping: outcomes) { $0.scenario.kind }.mapValues(Self.totals)
                    result["scenarios"] = outcomes.map { ["id": $0.scenario.id, "expects": $0.scenario.expects, "rank": $0.rank.map { $0 as Any } ?? NSNull(), "score": ($0.score * 1000).rounded() / 1000, "top": $0.top, "right": $0.isRight, "level": $0.level] as [String: Any] }
                    if environment["DIVEID_CONFIDENCE_PRINT"] != nil { for outcome in outcomes where outcome.score >= Self.good || outcome.scenario.expects == "confident" { print("\n### \(outcome.scenario.id) [\(outcome.scenario.expects)] want \(outcome.scenario.species ?? "none") rank \(outcome.rank ?? 0)\n" + IdentificationDiagnostics.report(outcome.trace, pack: pack, limit: 3)) } }
                }
                results.append(result)
            }
        }
        let report: [String: Any] = ["schemaVersion": 1, "pack": "\(pack.metadata.id.rawValue):\(pack.metadata.packVersion)", "evidence": pack.enrichment.version, "results": results,
            "note": "Synthetic scenarios written by an agent. Match strengths are a relative scale and no probability; this counts how often a good or strong match was right. No diver is measured."]
        try (JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) + Data([10])).write(to: URL(fileURLWithPath: path))
    }
}
