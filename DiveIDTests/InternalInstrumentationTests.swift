import Foundation
import XCTest
@testable import DiveID

/// What the search screens time, and the actions that delete or damage the stored index. The
/// timing is in every build, because the health report shows it. The actions aren't in Release:
/// they don't compile there, and Tools/CI/check_internal_instrumentation.py checks the built app.
@MainActor
final class InternalInstrumentationTests: XCTestCase {
#if DEBUG || DIVEID_INTERNAL
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("InternalInstrumentationTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private struct OnePackCatalog: MarineSpeciesCatalogRepository {
        let pack: OfflineIdentificationPack
        func availablePacks() async throws -> [OfflineIdentificationPackMetadata] { [pack.metadata] }
        func loadPack(id: OfflineIdentificationPackID) async throws -> OfflineIdentificationPack { pack }
    }

    private func pack() async throws -> OfflineIdentificationPack {
        let repository = TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment)
        let full = try await repository.loadPack(id: .tropicalPacific)
        var metadata = full.metadata
        let profiles = Array(full.profiles.prefix(40))
        metadata.speciesCount = profiles.count
        return OfflineIdentificationPack(metadata: metadata, profiles: profiles, persistentContentKey: "instrumentation-test")
    }

    private let builder = SpeciesSearchDocumentBuilder()

    /// Each launch is a new store on the same Caches directory, prepared the way the
    /// search screen prepares it; returns what the diagnostics row would show.
    private func launch(_ pack: OfflineIdentificationPack) async throws -> (InternalSearchDiagnostics.Readiness, SearchIndexStore) {
        let store = SearchIndexStore(directory: directory)
        let diagnostics = InternalSearchDiagnostics()
        await SearchIndexPreparation.start(packID: pack.metadata.id, catalog: OnePackCatalog(pack: pack), store: store,
                                           builder: builder, diagnostics: diagnostics).value
        await store.waitForPendingWrites()
        return (try XCTUnwrap(diagnostics.readiness[pack.metadata.id]), store)
    }

    func testTheRowReportsEachIndexSourceAndTheActionsDriveRecovery() async throws {
        let pack = try await pack()
        let (fresh, firstStore) = try await launch(pack)
        XCTAssertEqual(fresh.source, .built)
        XCTAssertGreaterThanOrEqual(fresh.timeToReady, fresh.index)
        XCTAssertGreaterThanOrEqual(fresh.timeToReady, fresh.catalogueLoad)
        let files = await firstStore.storedIndexURLs(for: pack.metadata.id)
        XCTAssertEqual(files.count, 1)

        let (later, laterStore) = try await launch(pack)
        XCTAssertEqual(later.source, .loadedFromStore)

        // Corrupt: same length and header, garbage in the middle; the next launch rebuilds.
        let url = try XCTUnwrap(files.first)
        let good = try Data(contentsOf: url)
        let corrupted = await laterStore.corruptStoredIndex(for: pack.metadata.id)
        XCTAssertEqual(corrupted, 1)
        let damaged = try Data(contentsOf: url)
        XCTAssertEqual(damaged.count, good.count)
        XCTAssertNotEqual(damaged, good)
        XCTAssertEqual(SearchIndexArchive.header(of: damaged), SearchIndexArchive.header(of: good))
        let (afterCorruption, recoveredStore) = try await launch(pack)
        XCTAssertEqual(afterCorruption.source, .rebuiltAfterInvalidStore)
        let recovered = try await recoveredStore.index(pack: pack, builder: builder)
        XCTAssertEqual(recovered, BM25Index(documents: pack.profiles.map { builder.document(from: $0, pack: pack.metadata) }))
        XCTAssertEqual(try Data(contentsOf: url), good)

        // Delete: the next launch builds from scratch.
        let deleted = await recoveredStore.deleteStoredIndex(for: pack.metadata.id)
        XCTAssertEqual(deleted, 1)
        let remaining = await recoveredStore.storedIndexURLs(for: pack.metadata.id)
        XCTAssertTrue(remaining.isEmpty)
        let (afterDeletion, _) = try await launch(pack)
        XCTAssertEqual(afterDeletion.source, .built)
    }

    func testTheActionsAreSafeWithoutAStoredIndex() async throws {
        let memoryOnly = SearchIndexStore(directory: nil)
        let deleted = await memoryOnly.deleteStoredIndex(for: .global)
        let corrupted = await memoryOnly.corruptStoredIndex(for: .global)
        XCTAssertEqual(deleted, 0)
        XCTAssertEqual(corrupted, 0)
    }

    func testReadinessKeepsTheFirstPreparationOfALaunch() {
        let diagnostics = InternalSearchDiagnostics()
        XCTAssertEqual(diagnostics.summary(for: .global), "Index: preparing… · Last query: none")
        diagnostics.recordReadiness(.init(source: .built, timeToReady: .milliseconds(4_930), catalogueLoad: .milliseconds(1_300), index: .milliseconds(3_630)), for: .global)
        diagnostics.recordReadiness(.init(source: .loadedFromStore, timeToReady: .milliseconds(2), catalogueLoad: .zero, index: .zero), for: .global)
        XCTAssertEqual(diagnostics.readiness[.global]?.source, .built)
        XCTAssertEqual(diagnostics.summary(for: .global), "Index: built · Ready: 4.93 s · Last query: none")
        XCTAssertEqual(diagnostics.breakdown(for: .global), "Catalogue 1.30 s + index 3.63 s")
        XCTAssertNil(diagnostics.readiness[.caribbean])
    }

    func testQueryTimingCoversSubmissionToFirstShownState() {
        let diagnostics = InternalSearchDiagnostics()
        diagnostics.queryFinished(.results)
        XCTAssertNil(diagnostics.lastQuery, "nothing pending: returning to shown results is not a query")
        diagnostics.querySubmitted(packID: .global)
        XCTAssertTrue(diagnostics.hasPendingQuery)
        diagnostics.queryFinished(.results)
        XCTAssertFalse(diagnostics.hasPendingQuery)
        XCTAssertEqual(diagnostics.lastQuery?.outcome, .results)
        let first = diagnostics.lastQuery
        diagnostics.queryFinished(.noResults)
        XCTAssertEqual(diagnostics.lastQuery, first, "only the first shown state ends a query")

        diagnostics.querySubmitted(packID: .global)
        diagnostics.querySubmitted(packID: .global)
        XCTAssertEqual(diagnostics.lastQuery?.outcome, .cancelled, "a new submission ends the pending one")
        diagnostics.queryFinished(.noResults)
        XCTAssertEqual(diagnostics.lastQuery?.outcome, .noResults)
        XCTAssertTrue(diagnostics.summary(for: .global).hasSuffix("(no results)"))
    }

    func testDurationsAreShownInMillisecondsOrSeconds() {
        XCTAssertEqual(InternalSearchDiagnostics.format(.milliseconds(54)), "54 ms")
        XCTAssertEqual(InternalSearchDiagnostics.format(.microseconds(999_400)), "999 ms")
        XCTAssertEqual(InternalSearchDiagnostics.format(.milliseconds(4_926)), "4.93 s")
    }

    func testEverySignpostIntervalCanBeginAndEnd() {
        for interval in SearchSignposts.Interval.allCases {
            SearchSignposts.end(SearchSignposts.begin(interval, "test"), "done")
        }
    }
#endif
}
