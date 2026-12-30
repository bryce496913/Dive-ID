import XCTest
@testable import DiveID

/// Species whose records were corrected are still found (`CorrectedRecords.v1`).
///
/// DIVEID_EARLIER_CREATURES names an older `Creatures.json`: the same engine then also runs on the
/// records as they were, which shows what the corrections alone changed.
final class CorrectedRecordsTests: XCTestCase {
    private struct Fixture: Decodable { struct Case: Decodable { let id: String, description: String, expected: String }; let cases: [Case] }

    func testCorrectedSpeciesAreStillFound() async throws {
        let cases = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: TestResources.fixture(named: "CorrectedRecords.v1"))).cases
        let pack = try await TestResources.catalogRepository().loadPack(id: .global), now = try await ranks(cases, pack)
        report("now", now)
        XCTAssertGreaterThanOrEqual(now.filter { (1...10).contains($0) }.count, 28)
        guard let path = ProcessInfo.processInfo.environment["DIVEID_EARLIER_CREATURES"] else { return }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let earlier = Dictionary(uniqueKeysWithValues: try decoder.decode([LocalSpeciesProfile].self, from: Data(contentsOf: URL(fileURLWithPath: path))).map { ($0.id, $0) })
        let old = OfflineIdentificationPack(metadata: pack.metadata, profiles: pack.profiles.map { earlier[$0.id] ?? $0 }, enrichment: pack.enrichment)
        let before = try await ranks(cases, old)
        report("before the corrections", before)
        for (item, pair) in zip(cases, zip(before, now)) where pair.0 != pair.1 { print("CORRECTED \(item.id) \(item.expected): \(pair.0) → \(pair.1)") }
    }

    private func report(_ name: String, _ ranks: [Int]) { print("CORRECTED \(name): \([1, 3, 10].map { n in ranks.filter { (1...n).contains($0) }.count }) of \(ranks.count)") }
    private func ranks(_ cases: [Fixture.Case], _ pack: OfflineIdentificationPack) async throws -> [Int] {
        var found: [Int] = []
        for item in cases {
            let trace = try await EvidenceIdentificationEngine().guidedTrace(description: item.description, refinement: nil, pack: pack).trace
            found.append((trace.compared.firstIndex { pack.profiles[$0.index].scientificName == item.expected } ?? -1) + 1)
        }
        return found
    }
}
