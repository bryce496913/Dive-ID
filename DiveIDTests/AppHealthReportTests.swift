#if DEBUG
import Foundation
import XCTest
@testable import DiveID

/// The Debug health report: what it counts, and that nothing a diver wrote can get into it.
@MainActor
final class AppHealthReportTests: XCTestCase {
    private static let art = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Data/SpeciesIllustrations/Integration/PilotIllustrations", isDirectory: true)
    private let app = AppInfo(version: "0.5", build: "3", channel: "debug")

    private func store(_ folder: URL = art) -> SpeciesIllustrationStore {
        SpeciesIllustrationStore(packs: { [IllustrationPack(directory: folder, cataloguePackVersion: 29, eligibility: .pilot)] }, decoder: CountingDecoder(), log: { _ in })
    }

    func testItDescribesTheAppAndPassesItsChecks() async throws {
        let store = store(), searches = InternalSearchDiagnostics(), events = AppHealthEvents()
        searches.recordReadiness(.init(source: .built, timeToReady: .milliseconds(1_500), catalogueLoad: .milliseconds(900), index: .milliseconds(300)), for: .global)
        for outcome in [InternalSearchDiagnostics.QueryOutcome.results, .results, .noResults, .failed] {
            searches.querySubmitted(packID: .global); searches.queryFinished(outcome)
        }
        events.check = await IllustrationCheck.run(store)
        let report = await AppHealthReport.collect(catalog: TestResources.catalogRepository(access: .publication), illustrations: store, saved: InMemorySavedIdentificationRepository(),
                                                   searches: searches, events: events, app: app)
        XCTAssertEqual(report.checks.filter { !$0.passed }.map(\.name), [])
        XCTAssertEqual([report.catalogue.packVersion, report.catalogue.species, report.catalogue.unconfirmedStatements], [29, 4_798, 0])
        XCTAssertGreaterThan(report.catalogue.evidenceStatements, 10_000)
        XCTAssertEqual([report.search.searches, report.search.noResults, report.search.failed], [4, 1, 1])
        XCTAssertEqual(report.search.readyMilliseconds, 1_500); XCTAssertNotNil(report.search.firstMilliseconds)
        XCTAssertEqual([report.illustrations.shown, report.illustrations.approved, report.illustrations.unapproved, report.illustrations.speciesWithout], [20, 0, 20, 4_778])
        XCTAssertEqual(report.illustrations.manifests, ["pilot ready"])
        XCTAssertEqual(report.illustrations.check?.passed, 40)
        XCTAssertEqual(report.illustrations.filesRead, 40)
        XCTAssertEqual(try AppHealthReport.decoded(report.json()).search, report.search)
        XCTAssertFalse(report.text.contains("FAIL "), report.text)
        // Two files to share, and the last report's aren't left lying about.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        _ = try report.write(to: folder)
        XCTAssertEqual(try report.write(to: folder).map(\.pathExtension), ["txt", "json"])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 2)
    }

    func testNothingADiverWroteReachesIt() async throws {
        let secret = "ZEBRAFISHSECRET", events = AppHealthEvents(), saved = InMemorySavedIdentificationRepository()
        let dive = try await saved.createDive(Dive(date: try XCTUnwrap(LocalDate("2026-01-02")), siteName: secret, notes: secret))
        let species = Species(id: UUID(), commonName: secret, scientificName: secret, summary: "", visualCharacteristics: [], habitat: "", geographicRange: "", imageAssetName: nil)
        let match = IdentificationMatch(id: species.id, species: species, score: 0.8, scoreKind: .relativeMatch)
        let kept = try await saved.save(SavedIdentification(match: match, notes: secret))
        try await saved.assign(sightingIDs: [kept.id], toDive: dive.id)
        // Errors that carry the diver's own words or a file's place are kept as codes.
        events.record(LocalIdentificationError.regionMismatch(selected: .global, mentionedRegion: secret).healthCode)
        events.record(LocalIdentificationError.photoMatchingUnavailable(secret).healthCode)
        let report = await AppHealthReport.collect(catalog: TestResources.catalogRepository(access: .publication), illustrations: store(), saved: saved,
                                                   searches: InternalSearchDiagnostics(), events: events, app: app)
        let all = report.text + String(decoding: try report.json(), as: UTF8.self)
        XCTAssertFalse(all.contains(secret)); XCTAssertFalse(all.contains(NSHomeDirectory())); XCTAssertFalse(all.contains("2026-01-02"))
        XCTAssertEqual(report.errors, ["searchRegionMismatch": 1, "photoMatchingUnavailable": 1])
    }

    func testABrokenLogAndABrokenPictureAreReportedAndStopNothing() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        try copyPilots(from: Self.art, to: folder)
        let display = folder.appendingPathComponent("display"), name = try XCTUnwrap(FileManager.default.contentsOfDirectory(atPath: display.path).sorted().first)
        try Data("not a picture".utf8).write(to: display.appendingPathComponent(name))
        try "{".write(to: folder.appendingPathComponent("saved.json"), atomically: true, encoding: .utf8)
        let store = store(folder), events = AppHealthEvents()
        events.check = await IllustrationCheck.run(store)
        XCTAssertEqual(events.check?.passed, 39); XCTAssertEqual(events.check?.faults.count, 1); XCTAssertEqual(events.check?.isFinished, true)
        let report = await AppHealthReport.collect(catalog: TestResources.catalogRepository(access: .publication), illustrations: store,
                                                   saved: try JSONSavedIdentificationRepository(fileURL: folder.appendingPathComponent("saved.json")),
                                                   searches: InternalSearchDiagnostics(), events: events, app: app)
        XCTAssertEqual(report.checks.filter { !$0.passed }.map(\.name), ["Illustrations", "Every picture", "Dive log"])
        XCTAssertEqual(report.checks.last?.detail, "savedLogDamaged")
        XCTAssertEqual(report.catalogue.species, 4_798)
    }

    func testCheckingStopsWhenThePageIsLeft() async {
        let store = store()
        let task = Task { await IllustrationCheck.run(store) }
        task.cancel()
        let check = await task.value
        XCTAssertFalse(check.isFinished); XCTAssertLessThan(check.passed, check.files)
    }
}

private extension AppHealthReport {
    static func decoded(_ data: Data) throws -> AppHealthReport {
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(AppHealthReport.self, from: data)
    }
}
#endif
