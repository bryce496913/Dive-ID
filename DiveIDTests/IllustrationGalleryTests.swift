import Foundation
import XCTest
@testable import DiveID

#if DEBUG
/// The CX-008 candidates in the app, and the gallery the owner reviews them in.
final class IllustrationGalleryTests: XCTestCase {
    private static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Data/SpeciesIllustrations/Integration/PilotIllustrations", isDirectory: true)
    private static let pilots = IllustrationPack(directory: folder, cataloguePackVersion: 26, eligibility: .pilot)
    private static let candidates = IllustrationPack(directory: folder.appendingPathComponent("Candidates", isDirectory: true), cataloguePackVersion: 26, eligibility: .pilot)
    private let lionfish = UUID(uuidString: "00000000-0000-0000-0000-000000000006")!
    /// Cheilodipterus zonatus, batch 003, and a tang nobody has drawn in an authorised batch.
    private let cardinalfish = UUID(uuidString: "10121d30-981b-5060-b3f1-1d7d1c451251")!, tang = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!

    private func store(_ packs: [IllustrationPack] = [pilots, candidates], decoder: CountingDecoder = CountingDecoder()) -> SpeciesIllustrationStore {
        SpeciesIllustrationStore(packs: { packs }, decoder: decoder, log: { _ in })
    }

    private func gallery() async throws -> IllustrationGallery {
        let pack = try await TestResources.catalogRepository(access: .publication).loadPack(id: .global)
        return IllustrationGallery(illustrations: await store().pilots(), species: pack.profiles.map(\.species))
    }

    // MARK: In the app

    func testEveryAuthorisedCandidateIsThereOnceForItsOwnSpecies() async throws {
        let store = store(), all = await store.pilots(), primaries = await store.primaries()
        XCTAssertEqual(all.count, 478)
        XCTAssertEqual(Set(all.map(\.speciesID)), Set(primaries.keys))
        XCTAssertEqual(all.prefix(20).map(\.pilot!.number), (1...20).map { String(format: "%02d", $0) }, "the pilots first, as before")
        let new = all.dropFirst(20)
        XCTAssertEqual(Set(new.compactMap(\.pilot!.batch)), Set((3...73).map { String(format: "%03d", $0) }))
        XCTAssertEqual(new.map(\.pilot!.number), new.map(\.pilot!.number).sorted())
        XCTAssertTrue(all.allSatisfy { !$0.productionEligible && $0.pilot!.technicalQA != "PASS" && !$0.pilot!.technicalIssues.isEmpty }, "the holds stay")
        // By ID, and the name in the manifest is that ID's name.
        let names = Dictionary(uniqueKeysWithValues: try await TestResources.catalogRepository(access: .publication).loadPack(id: .global).profiles.map { ($0.id, $0.commonName) })
        for asset in all { XCTAssertTrue(asset.alternativeText.contains(try XCTUnwrap(names[asset.speciesID])), asset.assetID) }
        await store.checkSpecies(against: Set(names.keys))
        let reported = await store.diagnostics
        XCTAssertEqual(reported, [])
    }

    /// One in twelve, read and checksummed at both sizes. The Python check reads every one.
    func testCandidatesLoadFromTheirOwnFiles() async throws {
        let store = store()
        for (index, asset) in await store.pilots().enumerated() where index % 12 == 0 {
            for (rendition, file) in [(IllustrationRendition.thumbnail, asset.thumbnail), (.full, asset.display)] {
                let state = await store.load(.init(speciesID: asset.speciesID, rendition: rendition)), loaded = try XCTUnwrap(state.image, asset.assetID)
                XCTAssertEqual(loaded.asset, asset)
                XCTAssertEqual(loaded.load.file, file, "thumbnails for lists, the display file for pages")
            }
        }
        let reported = await store.diagnostics
        XCTAssertEqual(reported, [])
    }

    func testTheOwnersPilotIsNeverDisplacedByACandidate() async throws {
        // The lionfish again at a higher revision, in the candidates' pack.
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: copy) }
        try FileManager.default.createDirectory(at: copy, withIntermediateDirectories: true)
        let text = try String(contentsOf: Self.folder.appendingPathComponent("IllustrationManifest.json"), encoding: .utf8)
        try Data(text.replacingOccurrences(of: "adult-lateral-r3", with: "adult-lateral-r4").replacingOccurrences(of: "\"revision\": 3", with: "\"revision\": 4").utf8)
            .write(to: copy.appendingPathComponent("IllustrationManifest.json"))
        let store = store([Self.pilots, IllustrationPack(directory: copy, cataloguePackVersion: 26, eligibility: .pilot)])
        let shown = await store.load(.init(speciesID: lionfish)), listed = await store.pilots()
        XCTAssertEqual(shown.image?.asset.revision, 3)
        XCTAssertEqual(listed.count, 20)
        XCTAssertEqual(listed.first { $0.speciesID == lionfish }?.revision, 3)
    }

    func testWithoutTheCandidatesThePilotsStillWorkAndTheRestFallBack() async throws {
        let store = store([Self.pilots, IllustrationPack(directory: Self.folder.appendingPathComponent("nowhere"), cataloguePackVersion: 26, eligibility: .pilot)])
        let pilot = await store.load(.init(speciesID: lionfish)), candidate = await store.load(.init(speciesID: cardinalfish)), undrawn = await store.load(.init(speciesID: tang))
        XCTAssertNotNil(pilot.image)
        XCTAssertEqual([candidate, undrawn], [.unassigned, .unassigned])
        let reported = await store.diagnostics
        XCTAssertEqual(reported.map(\.code), [.pilotMissing])
    }

    /// A sighting saved before its animal was drawn shows the picture as soon as a build has one.
    /// The record isn't read for it, rewritten or migrated: only its species ID is used.
    func testAnOldSightingFindsAPictureThatCameLater() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let pack = try await TestResources.catalogRepository(access: .publication).loadPack(id: .global)
        let species = try XCTUnwrap(pack.profiles.first { $0.id == cardinalfish }).species
        let match = IdentificationMatch(id: species.id, species: species, score: 1, scoreKind: .relativeMatch, strength: .good, explanation: "", distinguishingFeatures: [], cautions: [], taxonomicResolution: .species)
        _ = try await JSONSavedIdentificationRepository(fileURL: file).save(SavedIdentification(match: match))
        let before = try Data(contentsOf: file)

        let reopened = try await JSONSavedIdentificationRepository(fileURL: file).fetchAll(), saved = try XCTUnwrap(reopened.first)
        let then = await store([Self.pilots]).load(.init(speciesID: saved.species.id)), now = await store().load(.init(speciesID: saved.species.id))
        XCTAssertEqual(then, .unassigned)
        XCTAssertEqual(now.image?.asset.speciesID, cardinalfish)
        XCTAssertEqual(try Data(contentsOf: file), before)
        XCTAssertNil(saved.species.bundledImage)
    }

    // MARK: Memory and scale

    func testScrollingEveryPictureStaysWithinTheCacheAndReadsEachFileOnce() async throws {
        let decoder = CountingDecoder(), store = store(decoder: decoder), all = await store.pilots()
        for asset in all.prefix(120) { _ = await store.load(.init(speciesID: asset.speciesID)) }
        let once = decoder.sources.count
        XCTAssertEqual(once, 120)
        for asset in all.prefix(120).reversed() {
            let state = await store.load(.init(speciesID: asset.speciesID))
            XCTAssertEqual(state.image?.asset, asset)
            XCTAssertEqual(state.image?.load.fromMemory, true)
        }
        XCTAssertEqual(decoder.sources.count, once, "scrolling back decodes nothing")
        for asset in all.prefix(60) { _ = await store.load(.init(speciesID: asset.speciesID, rendition: .medium)) }
        var bytes = await store.cachedByteCount
        XCTAssertLessThanOrEqual(bytes, SpeciesIllustrationStore.cacheByteLimit)
        await store.releaseMemory()
        bytes = await store.cachedByteCount
        XCTAssertEqual(bytes, 0)
        let again = await store.load(.init(speciesID: all[0].speciesID))
        XCTAssertEqual(again.image?.asset, all[0], "and everything still loads after a memory warning")
    }

    /// Ten times today's candidates: every species in the catalogue. The time is a computer's,
    /// printed for the performance report, with a limit only a mistake would pass.
    func testAManifestForTheWholeCatalogueOpens() throws {
        let lines = try String(contentsOf: Self.folder.appendingPathComponent("Candidates/IllustrationManifest.json"), encoding: .utf8).split(separator: "\n")
        let entries = lines.dropFirst().dropLast(), clock = ContinuousClock()
        var all = entries.map { $0.hasSuffix(",") ? String($0.dropLast()) : String($0) }
        let today = Data(lines.joined(separator: "\n").utf8)
        while all.count < 4_798 {
            let line = all[all.count % entries.count], id = UUID().uuidString.lowercased(), old = line.split(separator: ":")[2]
            all.append(line.replacingOccurrences(of: String(old), with: id))
        }
        let full = Data((lines[0] + "\n" + all.joined(separator: ",\n") + "\n]}").utf8)
        for (name, data, count) in [("today", today, 458), ("whole catalogue", full, 4_798)] {
            var library = SpeciesIllustrationLibrary.empty
            let time = clock.measure { library = SpeciesIllustrationLibrary(manifest: data, cataloguePackVersion: 26, eligibility: .pilot) }
            print("MANIFEST \(name): \(count) entries, \(data.count) bytes, \(time.milliseconds) ms")
            XCTAssertEqual(library.illustratedSpeciesIDs.count, count)
            XCTAssertEqual(library.diagnostics, [])
            XCTAssertLessThan(time, .seconds(20))
        }
    }

    // MARK: The gallery

    func testTheGalleryFiltersByBatchGroupNameAndNumber() async throws {
        let gallery = try await gallery()
        func shown(_ change: (inout GalleryFilter) -> Void) -> [SpeciesIllustration] {
            var filter = GalleryFilter()
            change(&filter)
            return gallery.illustrations(filter, notes: [])
        }
        XCTAssertEqual(shown { _ in }.count, 478)
        XCTAssertEqual(shown { $0.scope = .new }.count, 458)
        XCTAssertEqual(shown { $0.scope = .pilots }.count, 20)
        XCTAssertEqual(gallery.batches.count, 71)
        XCTAssertEqual(gallery.batches.map { batch in shown { $0.batch = batch }.count }.reduce(0, +), 458, "every candidate is in one batch")
        XCTAssertEqual(gallery.groups.map { group in shown { $0.group = group }.count }.reduce(0, +), 478, "and every picture in one group")
        XCTAssertEqual(shown { $0.batch = "003" }.count, 12)
        XCTAssertEqual(shown { $0.text = "yellowbelly CARDINAL" }.map(\.speciesID), [cardinalfish])
        XCTAssertEqual(shown { $0.text = "cheilodipterus zonatus" }.map(\.speciesID), [cardinalfish])
        XCTAssertEqual(shown { $0.text = cardinalfish.uuidString }.map(\.speciesID), [cardinalfish])
        XCTAssertEqual(Set(shown { $0.text = "003-" }.map(\.pilot!.batch)), ["003"])
        XCTAssertEqual(shown { $0.text = "003"; $0.group = "moray" }, [])
        XCTAssertEqual(shown { $0.scope = .withoutIllustration }, [])
    }

    func testTheGalleryCountsAndListsTheSpeciesWithoutAPicture() async throws {
        let gallery = try await gallery(), overview = gallery.overview(diagnostics: [.init(code: .manifestMissing), .init(code: .checksumMismatch, assetID: "x")])
        XCTAssertEqual([overview.catalogueSpecies, overview.illustrated, overview.new, overview.pilots, overview.without, overview.failures], [4_798, 478, 458, 20, 4_320, 1])
        XCTAssertEqual(overview.coverage, 0.0996, accuracy: 0.0001)
        XCTAssertEqual(overview.bytes, 63_206_000, accuracy: 500_000)
        var filter = GalleryFilter(scope: .withoutIllustration)
        let without = gallery.speciesWithoutIllustration(filter)
        XCTAssertEqual(without.count, 4_320)
        XCTAssertTrue(without.contains { $0.id == tang })
        XCTAssertFalse(without.contains { $0.id == cardinalfish })
        filter.text = "whale shark"
        XCTAssertTrue(gallery.speciesWithoutIllustration(filter).allSatisfy { $0.commonName.lowercased().contains("whale") })
    }

    func testNotesSortReviewedFromFlaggedByExactPicture() async throws {
        let gallery = try await gallery(), good = gallery.illustrations[30], bad = gallery.illustrations[31]
        func note(_ asset: SpeciesIllustration, _ observation: PilotObservation) throws -> PilotReviewNote {
            PilotReviewNote(id: UUID(), subject: try XCTUnwrap(PilotSubject(asset)), observations: [observation], note: "", presentation: .init(), device: .current, createdAt: .now)
        }
        let notes = [try note(good, .looksCorrect), try note(bad, .incorrectMarkings)]
        XCTAssertEqual(gallery.illustrations(.init(scope: .flagged), notes: notes), [bad])
        XCTAssertEqual(gallery.illustrations(.init(scope: .notReviewed), notes: notes).count, 476)
        // Approval isn't something a note can give: the pictures are as they were.
        XCTAssertFalse(gallery.illustrations.contains(where: \.productionEligible))
    }

    func testOldObservationsStillOpenButOnlyTheNewOnesAreOffered() throws {
        XCTAssertEqual(PilotObservation.offered.map(\.title), ["Looks correct", "Incorrect species", "Incorrect anatomy", "Incorrect colours", "Incorrect markings",
                                                               "Cropping or positioning problem", "Background problem", "Image quality problem", "Needs further review"])
        XCTAssertEqual(try JSONDecoder().decode([PilotObservation].self, from: Data(#"["tooSmall","poorContrast","needsScientificReview"]"#.utf8)), [.tooSmall, .poorContrast, .needsScientificReview])
    }

    func testTheSpreadsheetNamesTheExactPicture() async throws {
        let all = await store().pilots(), asset = try XCTUnwrap(all.first { $0.speciesID == cardinalfish }), subject = try XCTUnwrap(PilotSubject(asset))
        let note = PilotReviewNote(id: UUID(), subject: subject, observations: [.incorrectMarkings, .needsFurtherReview], note: "Stripe, \"broken\"", presentation: .init(), device: .current,
                                   createdAt: Date(timeIntervalSince1970: 1_800_000_000))
        let export = PilotReviewExport(illustrations: [asset], names: [cardinalfish: ("Yellowbelly cardinalfish", "Cheilodipterus zonatus")], notes: [note], presentation: .init(), measurements: [],
                                       cachedBytes: 0, diagnostics: [], app: .init(version: "", build: "", configuration: ""))
        XCTAssertEqual(export.spreadsheet.components(separatedBy: "\r\n")[1],
                       "\(cardinalfish.uuidString.lowercased()),Yellowbelly cardinalfish,Cheilodipterus zonatus,003,\(subject.pilotID),1,\(subject.displaySHA256),\(subject.thumbnailSHA256),"
                       + "Incorrect markings; Needs further review,\"Stripe, \"\"broken\"\"\",2027-01-15T08:00:00Z,yes")
    }
}
#endif
