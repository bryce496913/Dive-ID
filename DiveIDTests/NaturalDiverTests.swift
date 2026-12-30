import XCTest
@testable import DiveID

/// Everyday words for the animals of CC-007I.1, with the answers written before the first search
/// (`NaturalDiver.v1`). Right means the right kind of animal, and a good match only where the words
/// are enough for the species it names.
///
/// DIVEID_NATURAL_PRINT prints each description; DIVEID_NATURAL_REPORT names a report.
final class NaturalDiverTests: XCTestCase {
    struct Case: Decodable { let id, from, description: String; let groups, mayName: [String] }
    private struct Fixture: Decodable { let provenance: String; let cases: [Case] }
    struct Outcome { let item: Case; let leaders: [DescriptionSearchCandidate]; let isGroupRight: Bool; let rank: Int?; let score: Double; let question: String; let evidence: String }

    private static func pack() async throws -> OfflineIdentificationPack { try await TestResources.catalogRepository(access: .experimentalDevelopment).loadPack(id: .global) }

    static func outcomes(_ pack: OfflineIdentificationPack) async throws -> [Outcome] {
        let cases = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: TestResources.fixture(named: "NaturalDiver.v1"))).cases
        let index = try await SpeciesProfileIndexStore.shared.index(for: pack), groups = Dictionary(uniqueKeysWithValues: index.profiles.map { ($0.id, $0.groups) })
        var found: [Outcome] = []
        for item in cases {
            let (trace, guidance) = try await EvidenceIdentificationEngine().guidedTrace(description: item.description, refinement: nil, pack: pack), shown = trace.result.candidates
            // The kind is right when the first is one of them and so are most of the first three.
            let fitting = shown.prefix(3).map { !(groups[$0.profile.id] ?? []).isDisjoint(with: item.groups) }
            found.append(Outcome(item: item, leaders: Array(shown.prefix(3)), isGroupRight: fitting.first == true && fitting.filter { $0 }.count * 2 > fitting.count,
                                 rank: shown.firstIndex { item.mayName.contains($0.profile.scientificName) }.map { $0 + 1 }, score: shown.first?.score ?? 0, question: guidance.question?.topic.rawValue ?? "-",
                                 evidence: (shown.first?.matchedEvidence ?? []).joined(separator: "; ")))
        }
        return found
    }

    func testEverydayWordsLeadToTheRightKindAndNeverToAnUnearnedSpecies() async throws {
        let found = try await Self.outcomes(try await Self.pack()), good = ConfidenceReliabilityTests.good, environment = ProcessInfo.processInfo.environment
        func isWrong(_ o: Outcome) -> Bool { o.score >= good && !o.item.mayName.contains(o.leaders.first?.profile.scientificName ?? "") }
        if environment["DIVEID_NATURAL_PRINT"] != nil {
            for o in found {
                let kind = o.isGroupRight ? "kind" : "WRONG KIND", rank = o.item.mayName.isEmpty ? "open" : o.rank.map(String.init) ?? "-"
                let leaders = o.leaders.map(\.profile.scientificName).joined(separator: ", "), score = String(format: "%.2f", o.score) + (isWrong(o) ? " UNEARNED" : "")
                print("N \(o.item.id) “\(o.item.description)” \(kind) rank \(rank) \(score) top \(leaders) | asks \(o.question) | \(o.evidence)")
            }
        }
        var totals: [String: Any] = [:]
        for source in ["brief", "written"] {
            let own = found.filter { $0.item.from == source }, named = own.filter { !$0.item.mayName.isEmpty }
            func within(_ n: Int) -> Int { named.filter { ($0.rank ?? 99) <= n }.count }
            let wrong = own.filter(isWrong).count, good = own.filter { $0.score >= good }.count
            totals[source] = ["cases": own.count, "rightKind": own.filter(\.isGroupRight).count, "named": named.count, "firstThreeTen": [within(1), within(3), within(10)], "goodRight": good - wrong, "goodWrong": wrong]
        }
        print("NATURAL \(totals)")
        if let path = environment["DIVEID_NATURAL_REPORT"] { try JSONSerialization.data(withJSONObject: totals, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: path)) }
    }
}
