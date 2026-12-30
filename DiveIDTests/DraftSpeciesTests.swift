import XCTest
@testable import DiveID

/// Draft species, the 165 of CC-007I.1: whole in Debug and Internal, and nowhere in Release.
@MainActor
final class DraftSpeciesTests: XCTestCase {
    private static let development = TestResources.catalogRepository(access: .experimentalDevelopment), release = TestResources.catalogRepository(access: .publication)
    private func pack(_ catalog: BundleMarineSpeciesCatalogRepository, _ id: OfflineIdentificationPackID = .global) async throws -> OfflineIdentificationPack { try await catalog.loadPack(id: id) }
    private func drafts() async throws -> [LocalSpeciesProfile] { try await pack(Self.development).profiles.filter { $0.review?.status == .draft } }
    private func service(_ catalog: BundleMarineSpeciesCatalogRepository) -> LocalMarineLifeIdentificationService {
        LocalMarineLifeIdentificationService(catalogRepository: catalog, searchEngine: ConfiguredDescriptionSearchEngine(selection: .productionDefault, bundle: TestResources.productionBundle))
    }

    func testEachBuildHasItsOwnCatalogue() async throws {
        XCTAssertEqual(BuildChannel.debug.catalogueAccess, .experimentalDevelopment)
        XCTAssertEqual(BuildChannel.internal.catalogueAccess, .experimentalDevelopment)
        XCTAssertEqual(BuildChannel.release.catalogueAccess, .publication)
        let all = try await pack(Self.development), approved = try await pack(Self.release), drafts = try await drafts()
        XCTAssertEqual([all.profiles.count, approved.profiles.count, drafts.count], [4_963, 4_798, 165])
        XCTAssertEqual(Set(all.profiles.map(\.id)).subtracting(approved.profiles.map(\.id)), Set(drafts.map(\.id)))
        XCTAssertEqual(approved.metadata.speciesCount, 4_798, "and the count a diver reads is the approved one")
        XCTAssertTrue(drafts.allSatisfy { $0.review?.verifiedBy == nil && $0.bundledImage == nil }, "nobody has approved them")
        XCTAssertNotEqual(SpeciesProfileIndexStore.key(all), SpeciesProfileIndexStore.key(approved), "nothing kept for one is used for the other")
    }

    func testReleaseHasNoTraceOfADraft() async throws {
        let approved = try await pack(Self.release), drafts = try await drafts(), ids = Set(drafts.map(\.id))
        XCTAssertTrue(ids.isDisjoint(with: approved.enrichment.forms.keys))
        let index = SpeciesProfileIndex(pack: approved)
        XCTAssertTrue(ids.isDisjoint(with: index.profiles.map(\.id)))
        for group in ["starfish", "sea anemone", "hermit crab"] { XCTAssertNil(index.groupSizes[group], group) }
        XCTAssertEqual(VisualTraits.absentAnimals(from: approved.profiles), VisualTraits.uncertainAnimals)
        // No approved record sends a diver to a species that isn't there.
        XCTAssertTrue(ids.isDisjoint(with: approved.profiles.flatMap { $0.similarSpecies.map(\.speciesID) }))
        let written = approved.profiles.flatMap { [$0.summary] + $0.distinguishingFeatures + $0.cautions + $0.aliases }.map { $0.split(separator: " ") }
        let pairs = Set(written.flatMap { words in zip(words, words.dropFirst()).map { "\($0) \($1)" } })
        XCTAssertEqual(drafts.map(\.scientificName).filter(pairs.contains), [], "named in an approved record")
        for region in try await Self.release.availablePacks() {
            let regional = try await pack(Self.release, region.id)
            XCTAssertTrue(ids.isDisjoint(with: regional.profiles.map(\.id)), region.id.rawValue)
            XCTAssertEqual(regional.metadata.speciesCount, regional.profiles.count, region.id.rawValue)
        }
        let guide = FieldGuideViewModel(catalog: Self.release, regionStore: NoRegionStore())
        await guide.load()
        XCTAssertEqual(guide.regionCount, 4_798)
    }

    func testReleaseNeverNamesADraftOrAsksAboutOne() async throws {
        let ids = Set(try await drafts().map(\.id)), approved = try await pack(Self.release), engine = EvidenceIdentificationEngine(), groups = Set(SpeciesProfileIndex(pack: approved).groupSizes.keys)
        for text in ["blue starfish", "sunflower star", "Acanthaster planci", "big green anemone", "carpet anemone", "hermit crab with blue legs", "crab in a shell", "wobbegong", "purple star with skinny arms"] {
            let found = try await engine.guidedTrace(description: text, refinement: nil, pack: approved)
            XCTAssertTrue(ids.isDisjoint(with: found.trace.result.candidates.map(\.profile.id)), text)
            if let about = found.guidance.question?.topic.isAbout { XCTAssertFalse(about.isDisjoint(with: groups), "\(text): asks about \(about)") }
        }
    }

    func testTheBuilderOffersWhatTheBuildHas() async throws {
        // Nudibranchs and mantis shrimps are staged (CC-007J): absent from a development build until set 2 is switched on.
        let has = SpeciesProfileIndex(pack: try await pack(Self.development)).groupSizes, staged = Set([("slug", "sea slug"), ("mantis", "mantis shrimp")].filter { has[$0.1] == nil }.map(\.0))
        for (catalog, absent) in [(Self.development, staged), (Self.release, VisualTraits.uncertainAnimals)] {
            let session = VisualIdentificationSession(sessionStore: InMemoryIdentificationSessionStore(), service: service(catalog), catalog: catalog, regionRepository: MutableSelectedDiveRegionRepository(initialRegion: .global))
            XCTAssertEqual(session.absentAnimals, VisualTraits.uncertainAnimals, "nothing is promised before the catalogue is read")
            await session.load()
            XCTAssertEqual(session.absentAnimals, absent)
            let tiles = Set(VisualTraits.offered(.animal, for: [], without: session.absentAnimals, showsAll: true).map(\.key))
            XCTAssertEqual(tiles.isSuperset(of: ["star", "anemone", "hermit"]), absent == staged); XCTAssertEqual(tiles.isDisjoint(with: absent), true)
        }
    }

    /// A sighting keeps its own copy of the species, so it outlives the draft: opened where the
    /// draft is gone, backed up, and restored.
    func testASavedDraftSurvivesTheDraftGoingAway() async throws {
        let outcome = try await service(Self.development).identifyOutcome(request: IdentificationRequest(source: .description("sunflower star with lots of arms"), context: .init(region: .global)), processedPhoto: nil)
        let match = try XCTUnwrap(outcome.matches.first)
        XCTAssertEqual(match.species.scientificName, "Pycnopodia helianthoides")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("saved.json"), saved = SavedIdentification(match: match, notes: "On a wall"), guide = SavedIdentification(fieldGuideSpecies: match.species)
        let store = try JSONSavedIdentificationRepository(fileURL: file)
        _ = try await store.save(saved); _ = try await store.save(guide)

        let approved = try await pack(Self.release)
        XCTAssertFalse(approved.profiles.contains { $0.id == match.species.id })
        let reopened = try JSONSavedIdentificationRepository(fileURL: file), kept = try await reopened.fetchAll()
        XCTAssertEqual(Set(kept.map(\.id)), [saved.id, guide.id])
        XCTAssertTrue(kept.allSatisfy { $0.species.scientificName == "Pycnopodia helianthoides" && !$0.species.commonName.isEmpty && !$0.species.summary.isEmpty })
        XCTAssertEqual(kept.first { $0.id == saved.id }?.notes, "On a wall")
        let restored = InMemorySavedIdentificationRepository()
        _ = try await restored.importBackup(try DiveLogBackup.read(try DiveLogExport.wholeLog([], unassigned: kept).json()))
        let back = await restored.fetchAll()
        XCTAssertEqual(Set(back.map(\.species.id)), [match.species.id])
    }

    /// Every ID the catalogue had before is still there, so old sightings and pictures keep their species.
    func testPhotoIndexAndPicturesKnowOnlyTheirOwnSpecies() async throws {
        let drafts = Set(try await drafts().map(\.id))
        let folder = TestResources.productionBundle.resourceURL!.appendingPathComponent("IdentificationPacks/Global")
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        for file in files where file.pathExtension == "bin" || file.lastPathComponent.contains("PhotoIndex") {
            if let index = try? PhotoReferenceIndex.decode(Data(contentsOf: file)) { XCTAssertTrue(index.coveredSpeciesIDs.isDisjoint(with: drafts), file.lastPathComponent) }
        }
    }
}
