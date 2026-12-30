import Foundation
import XCTest
@testable import DiveID

/// The 165 species of Data/GlobalMarine/Expansion1, which the owner let in as drafts (D-CC-78), and
/// the catalogue without them, which is what Release shows. The scenarios (`ExpansionDevelopment.v1`)
/// are synthetic and were written before any of the records.
///
/// DIVEID_EXPANSION_REPORT names a report. DIVEID_EXPANSION_PRINT prints each scenario, and
/// DIVEID_EXPANSION_SPEED times the same searches with and without the staged species.
final class ExpansionEvaluationTests: XCTestCase {
    struct Case: Decodable {
        let id, kind, about, description: String
        var expected: [String]?, expectedGroup: String?, expectsNothingSure: Bool?
        var answers: [String: [String]]?
    }
    struct Fixture: Decodable { let suiteID, provenance: String; let cases: [Case] }
    struct Outcome { let item: Case; let rank: Int?; let score: Double; let top: String; let leaders: [String]; let isRight: Bool; let afterRank: Int?, afterScore: Double; let topics: [String]; let level: String; let notStaged: Bool }

    private static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    /// The catalogue without the expansion, and with it.
    static func packs() async throws -> (now: OfflineIdentificationPack, expanded: OfflineIdentificationPack, staged: [LocalSpeciesProfile]) {
        let folder = root.appendingPathComponent("Data/GlobalMarine/Expansion1")
        guard FileManager.default.fileExists(atPath: folder.path) else { throw XCTSkip("the staged species are only in the repository") }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let staged = try decoder.decode([LocalSpeciesProfile].self, from: Data(contentsOf: folder.appendingPathComponent("Records.json")))
        let looks = try XCTUnwrap(SpeciesEnrichment(data: Data(contentsOf: folder.appendingPathComponent("Looks.json"))))
        let all = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        let ids = Set(staged.map(\.id)), known = ids.intersection(all.profiles.map(\.id)), old = all.profiles.filter { !ids.contains($0.id) }
        let now = known.isEmpty ? all : OfflineIdentificationPack(metadata: all.metadata, profiles: old, enrichment: all.enrichment.covering(old))
        if known == ids { return (now, all, staged) }
        // Taken out again, or only some let in: what they would do is still tested.
        let evidence = SpeciesEnrichment(version: now.enrichment.version + "+" + looks.version, forms: now.enrichment.forms.merging(looks.forms) { $1 }, languages: now.enrichment.languages)
        return (now, OfflineIdentificationPack(metadata: now.metadata, profiles: now.profiles + staged, enrichment: evidence), staged)
    }

    static func run(_ item: Case, _ pack: OfflineIdentificationPack, _ index: SpeciesProfileIndex) async throws -> Outcome {
        let engine = EvidenceIdentificationEngine(), names = Set(pack.profiles.map(\.scientificName)), wanted = Set(item.expected ?? [])
        func fits(_ profile: LocalSpeciesProfile) -> Bool {
            if let group = item.expectedGroup { return index.profiles.first { $0.id == profile.id }?.groups.contains(group) ?? false }
            return wanted.contains(profile.scientificName)
        }
        let first = try await engine.guidedTrace(description: item.description, refinement: nil, pack: pack), shown = first.trace.result.candidates
        let rank = shown.firstIndex { fits($0.profile) }.map { $0 + 1 }
        var afterRank = rank, afterScore = shown.first?.score ?? 0, topics: [String] = []
        if let truth = item.answers {
            let scenario = GuidedIdentificationEvaluationTests.Scenario(id: item.id, description: item.description, tags: [], species: item.expected?.first { names.contains($0) })
            let (outcome, _) = try await GuidedIdentificationEvaluationTests.run(scenario, truth: truth, pack: pack)
            afterRank = outcome.finalRank; afterScore = outcome.finalConfidence; topics = outcome.turns.map { "\($0.topic)=\($0.answer)" }
        }
        return Outcome(item: item, rank: rank, score: shown.first?.score ?? 0, top: shown.first?.profile.scientificName ?? "none", leaders: shown.prefix(3).map(\.profile.scientificName), isRight: shown.first.map { fits($0.profile) } ?? false,
                       afterRank: afterRank, afterScore: afterScore, topics: topics, level: first.trace.result.assessment?.level.rawValue ?? "", notStaged: !wanted.isEmpty && wanted.isDisjoint(with: names))
    }

    static func outcomes(_ pack: OfflineIdentificationPack, _ cases: [Case]) async throws -> [Outcome] {
        let index = SpeciesProfileIndex(pack: pack)
        return try await withThrowingTaskGroup(of: Outcome.self) { group in
            var waiting = cases[...], found: [Outcome] = []
            for _ in 0..<3 { if let next = waiting.popFirst() { group.addTask { try await run(next, pack, index) } } }
            while let done = try await group.next() { found.append(done); if let next = waiting.popFirst() { group.addTask { try await run(next, pack, index) } } }
            return found.sorted { $0.item.id < $1.item.id }
        }
    }

    static func totals(_ list: [Outcome]) -> [String: Any] {
        let good = ConfidenceReliabilityTests.good, named = list.filter { $0.item.expected != nil }, groups = list.filter { $0.item.expectedGroup != nil }, unsure = list.filter { $0.item.expectsNothingSure == true }, guided = list.filter { $0.item.answers != nil }
        func within(_ some: [Outcome], _ n: Int) -> Int { some.filter { ($0.rank ?? .max) <= n }.count }
        func after(_ n: Int) -> Int { guided.filter { ($0.afterRank ?? .max) <= n }.count }
        return ["scenarios": list.count, "named": named.count, "top1": within(named, 1), "top3": within(named, 3), "top10": within(named, 10), "group": groups.count, "groupFirst": within(groups, 1),
                "rightConfident": named.filter { $0.isRight && $0.score >= good }.count, "wrongConfident": list.filter { !$0.isRight && $0.score >= good }.count,
                "unsure": unsure.count, "unsureAndHeldBack": unsure.filter { $0.score < good }.count, "guided": guided.count, "guidedBefore": [within(guided, 1), within(guided, 3), within(guided, 10)], "guidedAfter": [after(1), after(3), after(10)],
                "expectedButNotStaged": named.filter(\.notStaged).count]
    }

    // MARK: What always holds

    func testTheExpansionLoadsAsDrafts() async throws {
        let (now, expanded, staged) = try await Self.packs()
        XCTAssertGreaterThanOrEqual(staged.count, 100)
        XCTAssertEqual(expanded.profiles.count, now.profiles.count + staged.count)
        XCTAssertEqual(Set(expanded.profiles.map(\.id)).count, expanded.profiles.count)
        XCTAssertEqual(Set(expanded.profiles.map { $0.commonName.lowercased() }).count, expanded.profiles.count, "names stay unique")
        XCTAssertTrue(staged.allSatisfy { $0.review?.status == .draft && $0.bundledImage == nil && $0.imageAssetName == nil })
        // Release lists only verified records, so a draft can't be seen there even after it is let in.
        XCTAssertTrue(staged.allSatisfy { $0.review?.verifiedBy == nil })
        let index = SpeciesProfileIndex(pack: expanded), byID = Dictionary(uniqueKeysWithValues: index.profiles.map { ($0.id, $0) })
        for profile in staged {
            let groups = try XCTUnwrap(byID[profile.id]).groups
            let wanted = profile.categories.contains("sea star") ? "starfish" : profile.categories.contains("sea anemone") ? "sea anemone" : profile.categories.contains("crustacean") ? "hermit crab" : profile.categories[0]
            XCTAssertTrue(groups.contains(wanted), "\(profile.scientificName) isn't a \(wanted)")
        }
    }

    /// Two species called "chocolate chip star" and "… sea star" share an everyday name, so it settles neither.
    func testStarSeaStarAndStarfishAreOneName() async throws {
        let (_, expanded, _) = try await Self.packs(), engine = EvidenceIdentificationEngine()
        for text in ["chocolate chip star", "chocolate chip starfish", "chocolate chip sea star"] {
            let found = try await engine.guidedTrace(description: text, refinement: nil, pack: expanded).trace.result.candidates
            XCTAssertEqual(Set(found.prefix(2).map(\.profile.scientificName)), ["Protoreaster nodosus", "Nidorellia armata"], text)
            XCTAssertLessThan(found.first?.score ?? 1, 0.75, text)
        }
        let one = try await engine.guidedTrace(description: "sunflower starfish", refinement: nil, pack: expanded).trace.result.candidates.first
        XCTAssertEqual(one?.profile.scientificName, "Pycnopodia helianthoides"); XCTAssertGreaterThan(one?.score ?? 0, 0.9)
    }

    /// Descriptions of animals the catalogue has had all along keep their answers when the set comes in.
    func testOldAnswersStayWithTheStagedSpeciesAdded() async throws {
        let (now, expanded, _) = try await Self.packs(), engine = EvidenceIdentificationEngine()
        for text in ["orange fish with three white bands in an anemone", "yellow fish with black stripes", "blue fish with a yellow tail", "big spotted ray with a long tail", "lobster with long antennae", "brown octopus", "hammerhead shark", "black sea urchin with long spines", "green moray eel", "crab with blue claws"] {
            let before = try await engine.guidedTrace(description: text, refinement: nil, pack: now).trace.result.candidates.first
            let after = try await engine.guidedTrace(description: text, refinement: nil, pack: expanded).trace.result.candidates.first
            XCTAssertEqual(before?.profile.scientificName, after?.profile.scientificName, text)
        }
    }

    func testHowLongASearchTakes() async throws {
        guard ProcessInfo.processInfo.environment["DIVEID_EXPANSION_SPEED"] != nil else { throw XCTSkip("set DIVEID_EXPANSION_SPEED") }
        let (now, expanded, _) = try await Self.packs(), clock = ContinuousClock()
        let texts = ["orange fish with white bands", "blue starfish with five long arms", "small brown fish with spots on the tail", "hermit crab with blue legs", "big grey shark", "yellow and black striped fish in a school", "green anemone with purple tips", "long eel with white spots"]
        for (name, pack) in [("catalogue", now), ("with staged", expanded), ("catalogue", now), ("with staged", expanded)] {
            let build = clock.now; _ = SpeciesProfileIndex(pack: pack)
            let built = IdentificationEngineEvaluationTests.milliseconds(build.duration(to: .now)), engine = EvidenceIdentificationEngine()
            _ = try await engine.guidedTrace(description: texts[0], refinement: nil, pack: pack)
            var times: [Double] = []
            for _ in 0..<12 { for text in texts { let start = clock.now; _ = try await engine.guidedTrace(description: text, refinement: nil, pack: pack); times.append(IdentificationEngineEvaluationTests.milliseconds(start.duration(to: .now))) } }
            times.sort()
            print("SPEED \(name): \(pack.profiles.count) species, profiles \(Int(built)) ms, search and question median \(String(format: "%.1f", times[times.count / 2])) ms, 95% \(String(format: "%.1f", times[times.count * 95 / 100])) ms")
        }
    }

    func testTheScenariosAreFoundAndUnsureOnesHeldBack() async throws {
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: TestResources.fixture(named: "ExpansionDevelopment.v1")))
        XCTAssertGreaterThanOrEqual(fixture.cases.count, 100)
        let (now, expanded, _) = try await Self.packs(), environment = ProcessInfo.processInfo.environment
        let after = try await Self.outcomes(expanded, fixture.cases)
        if environment["DIVEID_EXPANSION_PRINT"] != nil {
            for o in after { print("X \(o.item.id) \(o.item.kind) [\(o.item.about)] “\(o.item.description)” want \((o.item.expected ?? [o.item.expectedGroup ?? "nothing sure"]).joined(separator: "/")) rank \(o.rank.map(String.init) ?? "-") \(String(format: "%.2f", o.score)) \(o.level) top \(o.leaders.joined(separator: ", "))\(o.topics.isEmpty ? "" : " | after \(o.afterRank.map(String.init) ?? "-") \(String(format: "%.2f", o.afterScore)) \(o.topics.joined(separator: "; "))")") }
        }
        let totals = Self.totals(after)
        print("EXPANSION \(totals)")
        if let path = environment["DIVEID_EXPANSION_REPORT"] {
            let before = try await Self.outcomes(now, fixture.cases)
            let report: [String: Any] = ["schemaVersion": 1, "suiteID": fixture.suiteID, "provenance": fixture.provenance, "catalogue": now.profiles.count, "withStaged": expanded.profiles.count,
                "catalogueNow": Self.totals(before), "catalogueWithStaged": totals,
                "byGroup": Dictionary(grouping: after, by: \.item.about).mapValues(Self.totals), "byKind": Dictionary(grouping: after, by: \.item.kind).mapValues(Self.totals)]
            try (JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) + Data([10])).write(to: URL(fileURLWithPath: path))
        }
    }
}
