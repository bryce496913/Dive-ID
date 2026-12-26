import Foundation
import XCTest
@testable import DiveID
#if canImport(ImageIO)
import CoreGraphics
#endif

/// Species illustrations: which one is chosen, how it loads and is kept, and that a broken
/// or absent set never touches the catalogue. The pictures are test shapes from
/// Tools/AssetContract/make_loader_fixtures.py; none is artwork or claims an approval.
final class SpeciesIllustrationTests: XCTestCase {
    private let tang = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!       // landscape, revision 2
    private let seahorse = UUID(uuidString: "b21f6b66-e27f-53f5-a189-2b64882a888f")!   // portrait
    private let angelfish = UUID(uuidString: "5cc1021f-8f93-5324-91d2-97e94ced46ae")!  // adult and juvenile
    private let parrotfish = UUID(uuidString: "00000000-0000-0000-0000-000000000005")! // initial and terminal phase
    private let undrawn = UUID(uuidString: "00000000-0000-0000-0000-000000000006")!

    private typealias JSON = [String: Any]

    // MARK: Choosing

    func testTheFixturesAreReadWithoutAProblem() throws {
        let library = try library()
        XCTAssertEqual(library.status, .ready)
        XCTAssertEqual(library.diagnostics, [])
        XCTAssertEqual(library.illustratedSpeciesIDs.count, 6)
    }

    func testAPlainRequestGetsThePrimaryAndOnlyItsOwnSpecies() throws {
        let library = try library()
        for species in library.illustratedSpeciesIDs {
            guard case .asset(let asset, nil) = library.resolve(.init(speciesID: species)) else { return XCTFail("\(species)") }
            XCTAssertTrue(asset.primary)
            XCTAssertEqual(asset.speciesID, species)
        }
        XCTAssertEqual(library.resolve(.init(speciesID: undrawn)), .unassigned)
    }

    func testAVariantIsFoundByKeyAndByTheRecordsVariant() throws {
        let library = try library()
        for variant in [SpeciesIllustrationRequest.Variant.key("juvenile"), .catalogueVariant("juvenile")] {
            guard case .asset(let asset, nil) = library.resolve(.init(speciesID: angelfish, variant: variant)) else { return XCTFail("\(variant)") }
            XCTAssertEqual(asset.variant.lifeStage, .juvenile)
        }
        guard case .asset(let terminal, nil) = library.resolve(.init(speciesID: parrotfish, variant: .key("adult_male_terminal"))) else { return XCTFail() }
        XCTAssertEqual(terminal.variant.label, "Adult male, terminal phase")
    }

    func testAMissingVariantIsNeverPassedOffAsAnother() throws {
        let library = try library()
        XCTAssertEqual(library.resolve(.init(speciesID: tang, variant: .key("juvenile"))), .variantUnavailable)
        guard case .asset(let asset, let label) = library.resolve(.init(speciesID: tang, variant: .key("juvenile"), allowsLabelledPrimary: true)) else { return XCTFail() }
        XCTAssertEqual(asset.variant.key, "adult")
        XCTAssertEqual(label, "Adult", "the stand-in says what it is")
        XCTAssertEqual(library.resolve(.init(speciesID: undrawn, variant: .key("juvenile"), allowsLabelledPrimary: true)), .variantUnavailable)
    }

    func testASpeciesDrawnOnlyAsAJuvenileHasNoPrimary() throws {
        let library = try library { manifest in
            self.edit(&manifest) { $0.removeAll { $0["assetID"] as? String == "illus:\(self.angelfish.uuidString.lowercased()):adult:lateral" } }
        }
        XCTAssertFalse(library.illustratedSpeciesIDs.contains(angelfish))
        XCTAssertEqual(library.resolve(.init(speciesID: angelfish)), .unassigned)
        guard case .asset = library.resolve(.init(speciesID: angelfish, variant: .key("juvenile"))) else { return XCTFail("still there when asked for") }
    }

    func testAnUnapprovedEntryIsNeverShown() throws {
        let id = "illus:\(tang.uuidString.lowercased()):adult:lateral"
        let library = try library(eligibility: .testFixtures(withheld: [id]))
        XCTAssertEqual(library.resolve(.init(speciesID: tang)), .unassigned)
        XCTAssertEqual(library.diagnostics.map(\.code), [.entryNotEligible])

        // The app's own rule, on a production manifest whose entries have no approval.
        let shipped = try self.library(eligibility: .production) { $0["purpose"] = "production" }
        XCTAssertEqual(shipped.status, .ready)
        XCTAssertTrue(shipped.illustratedSpeciesIDs.isEmpty)
        XCTAssertEqual(Set(shipped.diagnostics.map(\.code)), [.entryNotEligible])
    }

    func testTheAppRejectsATestManifestOutright() throws {
        let library = try library(eligibility: .production)
        XCTAssertEqual(library.status, .invalid)
        XCTAssertTrue(library.assets.isEmpty)
    }

    func testAnEntryNamingAnotherSpeciesFileIsRejected() throws {
        let library = try library { manifest in
            self.edit(&manifest) { assets in
                let other = assets.first { $0["speciesID"] as? String == self.seahorse.uuidString.lowercased() }!["display"]
                let index = assets.firstIndex { $0["speciesID"] as? String == self.tang.uuidString.lowercased() }!
                assets[index]["display"] = other
            }
        }
        XCTAssertEqual(library.resolve(.init(speciesID: tang)), .unassigned)
        XCTAssertEqual(library.diagnostics, [.init(code: .invalidMapping, assetID: "illus:\(tang.uuidString.lowercased()):adult:lateral", speciesID: tang)])
    }

    func testTheNewestRevisionWinsIfTwoAreListed() throws {
        for reversed in [false, true] {
            let library = try library { manifest in
                self.edit(&manifest) { assets in
                    let index = assets.firstIndex { $0["speciesID"] as? String == self.tang.uuidString.lowercased() }!
                    assets.append(self.revision(3, of: assets[index]))
                    if reversed { assets.reverse() }
                }
            }
            guard case .asset(let asset, _) = library.resolve(.init(speciesID: tang)) else { return XCTFail() }
            XCTAssertEqual(asset.revision, 3)
            XCTAssertEqual(library.diagnostics.map(\.code), [.invalidMapping])
        }
    }

    func testTwoPrimariesAreNotGuessedBetween() throws {
        let library = try library { manifest in self.edit(&manifest) { for i in $0.indices { $0[i]["primary"] = true } } }
        XCTAssertEqual(library.resolve(.init(speciesID: angelfish)), .unassigned)
        XCTAssertEqual(library.illustratedSpeciesIDs.count, 4, "species with one illustration are unaffected")
    }

    // MARK: Manifests

    func testNoManifestAndAnEmptyOneBothMeanNoIllustrations() throws {
        let none = SpeciesIllustrationLibrary(manifest: nil, cataloguePackVersion: 26)
        XCTAssertEqual(none.status, .missing)
        XCTAssertEqual(none.resolve(.init(speciesID: tang)), .unassigned)
        let empty = try library { $0["assets"] = [JSON]() }
        XCTAssertEqual(empty.status, .ready)
        XCTAssertEqual(empty.diagnostics, [])
        XCTAssertEqual(empty.resolve(.init(speciesID: tang)), .unassigned)
    }

    func testABrokenManifestIsReportedOnceAndGivesNothing() throws {
        for text in ["", "{", "[]", #"{"schemaVersion": 1}"#, #"{"schemaVersion": 1, "purpose": "example", "catalogue": {}, "assets": 3}"#] {
            let library = SpeciesIllustrationLibrary(manifest: Data(text.utf8), cataloguePackVersion: 26, eligibility: .testFixtures())
            XCTAssertEqual(library.status, .invalid, text)
            XCTAssertEqual(library.diagnostics.map(\.code), [.manifestInvalid], text)
        }
        XCTAssertEqual(try library { $0["schemaVersion"] = 2 }.status, .unsupportedVersion)
    }

    func testAManifestForAnotherCatalogueVersionIsIgnored() throws {
        XCTAssertEqual(try library(packVersion: nil).status, .incompatible)
        for range in [["minimumPackVersion": 27, "maximumPackVersion": NSNull()], ["minimumPackVersion": 1, "maximumPackVersion": 25]] as [JSON] {
            let library = try library { $0["catalogue"] = range.merging(["packID": "global"]) { a, _ in a } }
            XCTAssertEqual(library.status, .incompatible)
            XCTAssertEqual(library.diagnostics.map(\.code), [.packIncompatible])
        }
    }

    func testOneBadEntryLosesOnlyItself() throws {
        let breaks: [(IllustrationDiagnostic.Code, (inout JSON) -> Void)] = [
            (.entryMalformed, { $0["revision"] = "two" }),
            (.entryMalformed, { $0["variant"] = NSNull() }),
            (.unsupportedFormat, { var file = $0["display"] as! JSON; file["format"] = "heic"; $0["display"] = file }),
            (.invalidVariant, { var variant = $0["variant"] as! JSON; variant["morph"] = "golden"; $0["variant"] = variant }),
            (.invalidMapping, { var file = $0["display"] as! JSON; file["path"] = "../../secret.webp"; $0["display"] = file }),
            (.invalidMapping, { var file = $0["thumbnail"] as! JSON; file["width"] = 9_999; $0["thumbnail"] = file }),
        ]
        for (code, change) in breaks {
            let library = try library { manifest in
                self.edit(&manifest) { assets in change(&assets[assets.firstIndex { $0["speciesID"] as? String == self.tang.uuidString.lowercased() }!]) }
            }
            XCTAssertEqual(library.diagnostics.map(\.code), [code])
            XCTAssertEqual(library.diagnostics.first?.assetID, "illus:\(tang.uuidString.lowercased()):adult:lateral", "says which one")
            XCTAssertEqual(library.illustratedSpeciesIDs.count, 5, "\(code): the rest still work")
        }
    }

    // MARK: Loading

    func testEachSizeComesFromTheRightFile() async throws {
        let decoder = CountingDecoder()
        let store = try store(decoder: decoder)
        for (rendition, edge) in [(IllustrationRendition.thumbnail, 256), (.medium, 512), (.full, 1_024)] {
            let image = try await loaded(store, .init(speciesID: seahorse, rendition: rendition))
            XCTAssertEqual(max(image.width, image.height), edge)
            XCTAssertLessThan(image.width, image.height, "a tall animal stays tall")
        }
        XCTAssertEqual(decoder.sources.map { max($0.width, $0.height) }, [256, 1_024, 1_024])
        XCTAssertEqual(IllustrationRendition.fitting(pixels: 64 * 3), .thumbnail)
        XCTAssertEqual(IllustrationRendition.fitting(pixels: 96 * 3), .medium)
        XCTAssertEqual(IllustrationRendition.fitting(pixels: 361 * 3), .full)
    }

    func testAMissingOrDamagedThumbnailUsesTheDisplayImageScaledDown() async throws {
        for damage in Damage.allCases {
            let decoder = CountingDecoder()
            let folder = try folder()
            try apply(damage, to: folder, "thumbnails", tang)
            let store = store(in: folder, decoder: decoder)
            let image = try await loaded(store, .init(speciesID: tang))
            XCTAssertEqual(image.width, 256, "not kept at full size")
            let reported = await store.diagnostics
            XCTAssertEqual(reported.map(\.code), [.thumbnailUnavailable], "\(damage)")
        }
    }

    func testAMissingOrDamagedDisplayImageGivesAFinalAnswer() async throws {
        let expected: [Damage: (SpeciesIllustrationState, IllustrationDiagnostic.Code)] = [
            .missing: (.resourceUnavailable, .resourceMissing), .cutShort: (.invalidAsset, .resourceCorrupt),
            .notAPicture: (.invalidAsset, .unsupportedFormat), .wrongSize: (.invalidAsset, .resourceCorrupt)]
        for damage in Damage.allCases {
            let decoder = CountingDecoder()
            let folder = try folder()
            try apply(damage, to: folder, "display", tang)
            let store = store(in: folder, decoder: decoder)
            for _ in 0..<3 {
                let state = await store.load(.init(speciesID: tang, rendition: .full))
                XCTAssertEqual(state, expected[damage]!.0, "\(damage)")
            }
            XCTAssertEqual(decoder.sources.count, 0, "never enlarges the thumbnail to fill a page")
            let reported = await store.diagnostics
            XCTAssertEqual(reported.map(\.code), [expected[damage]!.1])
            let thumbnail = await store.load(.init(speciesID: tang))
            XCTAssertNotNil(thumbnail.image, "the thumbnail is still good")
            let other = await store.load(.init(speciesID: seahorse, rendition: .full))
            XCTAssertNotNil(other.image, "so are other species")
        }
    }

    func testAPictureThatWontDecodeIsTriedOnce() async throws {
        let decoder = CountingDecoder(fails: true)
        let store = try store(decoder: decoder)
        for _ in 0..<5 {
            let state = await store.load(.init(speciesID: tang, rendition: .full))
            XCTAssertEqual(state, .invalidAsset)
        }
        XCTAssertEqual(decoder.sources.count, 1)
    }

    func testTheReasonForNoPictureIsDistinct() async throws {
        let store = try store()
        let none = await store.load(.init(speciesID: undrawn))
        XCTAssertEqual(none, .unassigned)
        let variant = await store.load(.init(speciesID: tang, variant: .key("juvenile")))
        XCTAssertEqual(variant, .variantUnavailable)
        let quiet = await store.diagnostics
        XCTAssertEqual(quiet, [], "both are normal, so neither is reported")
        let newer = self.store(in: try folder { $0["schemaVersion"] = 2 })
        let unsupported = await newer.load(.init(speciesID: tang))
        XCTAssertEqual(unsupported, .unsupportedVersion)
    }

    func testAnUnassignedCatalogueCostsNoReportsAndNoReads() async throws {
        let decoder = CountingDecoder(), logged = Log()
        let store = SpeciesIllustrationStore(pack: { IllustrationPack(directory: nil, cataloguePackVersion: 26) }, decoder: decoder, log: { logged.add($0) })
        for _ in 0..<5_000 {
            let state = await store.load(.init(speciesID: UUID()))
            XCTAssertEqual(state, .unassigned)
        }
        XCTAssertEqual(logged.codes, [.manifestMissing])
        XCTAssertEqual(decoder.sources.count, 0)
    }

    func testAnIllustrationOfAnUnknownSpeciesIsReported() async throws {
        let store = try store()
        await store.checkSpecies(against: [tang, seahorse, angelfish, parrotfish])
        await store.checkSpecies(against: [tang, seahorse, angelfish, parrotfish])
        let reported = await store.diagnostics
        XCTAssertEqual(reported.map(\.code), [.unknownSpecies, .unknownSpecies], "the ray and the eel, once each")
    }

    // MARK: Keeping

    func testAPictureIsDecodedOncePerSize() async throws {
        let decoder = CountingDecoder(delay: 0.05)
        let store = try store(decoder: decoder)
        let tang = tang
        await withTaskGroup(of: Bool.self) { group in
            for _ in 0..<20 { group.addTask { await store.load(.init(speciesID: tang)).image != nil } }
            for await shown in group { XCTAssertTrue(shown) }
        }
        XCTAssertEqual(decoder.sources.count, 1, "twenty rows at once share one load")
        _ = try await loaded(store, .init(speciesID: tang))
        XCTAssertEqual(decoder.sources.count, 1)
        _ = try await loaded(store, .init(speciesID: tang, rendition: .full))
        XCTAssertEqual(decoder.sources.count, 2, "another size is another picture")
        await store.releaseMemory()
        let bytes = await store.cachedByteCount
        XCTAssertEqual(bytes, 0)
        _ = try await loaded(store, .init(speciesID: tang))
        XCTAssertEqual(decoder.sources.count, 3)
    }

    func testTheCacheStaysWithinItsLimitAndDropsTheOldest() async throws {
        let store = try store(cacheByteLimit: 400_000)
        let ids = await store.illustratedSpeciesIDs()
        for species in ids {
            _ = try await loaded(store, .init(speciesID: species))
            let bytes = await store.cachedByteCount
            XCTAssertLessThanOrEqual(bytes, 400_000)
        }
        var cache = ByteLimitedCache<String, Int>(limit: 10)
        cache.insert(1, for: "a", bytes: 4)
        cache.insert(2, for: "b", bytes: 4)
        XCTAssertEqual(cache["a"], 1)
        cache.insert(3, for: "c", bytes: 4)
        XCTAssertNil(cache["b"], "used least recently")
        XCTAssertEqual(cache["a"], 1)
        cache.insert(4, for: "d", bytes: 11)
        XCTAssertNil(cache["d"], "too large to keep")
        cache.insert(5, for: "a", bytes: 2)
        XCTAssertEqual(cache.bytes, 6, "replacing an entry doesn't count it twice")
    }

    func testANewRevisionNeverShowsTheOldPicture() async throws {
        // One folder, updated between launches: the app reads the manifest once per launch,
        // and the revision is part of both the file name and the cache key.
        let folder = try folder()
        let before = await store(in: folder).load(.init(speciesID: tang))
        XCTAssertEqual(before.image?.asset.revision, 2)
        let manifest = folder.appendingPathComponent("IllustrationManifest.json")
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: manifest)) as? JSON)
        edit(&json) { assets in
            let index = assets.firstIndex { $0["speciesID"] as? String == self.tang.uuidString.lowercased() }!
            let new = self.revision(3, of: assets[index])
            for kind in ["display", "thumbnail"] {
                let old = (assets[index][kind] as! JSON)["path"] as! String, path = (new[kind] as! JSON)["path"] as! String
                try? FileManager.default.copyItem(at: folder.appendingPathComponent(old), to: folder.appendingPathComponent(path))
            }
            assets[index] = new
        }
        try JSONSerialization.data(withJSONObject: json).write(to: manifest)
        let after = await store(in: folder).load(.init(speciesID: tang))
        XCTAssertEqual(after.image?.asset.revision, 3)
        XCTAssertTrue(after.image?.asset.thumbnail.path.contains("-r3-") == true)
    }

    // MARK: Stale and abandoned loads

    func testAnAbandonedLoadStopsAndCanBeAskedForAgain() async throws {
        let decoder = CountingDecoder(delay: 0.1)
        let store = try store(decoder: decoder)
        let request = SpeciesIllustrationRequest(speciesID: tang, rendition: .full)
        let row = Task { await store.load(request) }
        while await store.runningLoads == 0 { await Task.yield() }
        row.cancel()
        _ = await row.value
        for _ in 0..<1_000 { if await store.runningLoads == 0 { break }; await Task.yield() }
        let running = await store.runningLoads
        XCTAssertEqual(running, 0)
        let again = await store.load(request)
        XCTAssertNotNil(again.image, "giving up isn't remembered as a failure")
        let reported = await store.diagnostics
        XCTAssertEqual(reported, [])
    }

    func testOneRowLeavingDoesntCancelAnother() async throws {
        let decoder = CountingDecoder(delay: 0.1)
        let store = try store(decoder: decoder)
        let request = SpeciesIllustrationRequest(speciesID: tang)
        let leaving = Task { await store.load(request) }, staying = Task { await store.load(request) }
        while decoder.sources.isEmpty { await Task.yield() }
        leaving.cancel()
        let state = await staying.value
        XCTAssertNotNil(state.image)
    }

    func testAReusedRowNeverShowsThePreviousSpecies() async throws {
        let store = try store()
        let first = SpeciesIllustrationRequest(speciesID: tang), second = SpeciesIllustrationRequest(speciesID: seahorse)
        var slot = IllustrationSlot()
        slot.begin(first)
        XCTAssertEqual(slot.state(for: first), .loading)
        let firstState = await store.load(first), secondState = await store.load(second)
        slot.finish(first, firstState)
        XCTAssertNotNil(slot.state(for: first).image)
        XCTAssertEqual(slot.state(for: second), .notRequested, "before the new load even starts")
        slot.begin(second)
        slot.finish(first, firstState)
        XCTAssertEqual(slot.state(for: second), .loading, "a late answer to the old request is dropped")
        slot.finish(second, secondState)
        XCTAssertEqual(slot.state(for: second).image?.asset.speciesID, seahorse)
    }

    // MARK: The rest of the app doesn't depend on illustrations

    func testTheAppShipsNoIllustrationsYetAndNoTestOnes() async throws {
        let pack = IllustrationPack.bundled(in: TestResources.productionBundle)
        XCTAssertEqual(pack.eligibility, .production)
        XCTAssertNotNil(pack.cataloguePackVersion)
        let store = SpeciesIllustrationStore(pack: { pack }, decoder: CountingDecoder(), log: { _ in })
        let ids = await store.illustratedSpeciesIDs()
        XCTAssertEqual(ids, [], "update this when the first approved set is integrated (CC-004)")
        if let manifest = try? Data(contentsOf: XCTUnwrap(pack.directory).appendingPathComponent("IllustrationManifest.json")) {
            XCTAssertFalse(String(decoding: manifest, as: UTF8.self).contains(#""example""#), "a test manifest must never ship")
        }
    }

    @MainActor
    func testCatalogueSearchAndFieldGuideWorkWithNoIllustrationsAndWithABrokenManifest() async throws {
        let broken = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: broken, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: broken) }
        try Data("{ not json".utf8).write(to: broken.appendingPathComponent("IllustrationManifest.json"))
        let illustrated = await store(in: broken).illustratedSpeciesIDs()
        XCTAssertEqual(illustrated, [])

        let catalog = TestResources.catalogRepository(access: .publication)
        let pack = try await catalog.loadPack(id: .global)
        XCTAssertEqual(pack.profiles.count, 4_798)
        XCTAssertTrue(pack.profiles.allSatisfy { $0.bundledImage == nil && !$0.summary.isEmpty })
        let service = LocalMarineLifeIdentificationService(catalogRepository: catalog, searchEngine: ConfiguredDescriptionSearchEngine(selection: .productionDefault))
        let matches = try await service.identify(request: .init(source: .description("orange fish with three white bars living in an anemone"), context: .init(region: .global)), processedPhoto: nil)
        XCTAssertFalse(matches.isEmpty)
        let guide = FieldGuideViewModel(catalog: catalog, regionStore: NoRegionStore())
        await guide.load()
        XCTAssertEqual(guide.regionCount, 4_798)
        XCTAssertTrue(guide.groups(illustrated: illustrated).allSatisfy { $0.representative == nil })
    }

    @MainActor
    func testAFieldGuideGroupIsRepresentedByAnIllustratedMember() async throws {
        let guide = FieldGuideViewModel(catalog: TestResources.catalogRepository(access: .publication), regionStore: NoRegionStore())
        await guide.load()
        let groups = guide.groups(illustrated: [seahorse])
        XCTAssertEqual(groups.compactMap(\.representative?.id), [seahorse])
        XCTAssertEqual(groups.first { $0.representative != nil }?.title, "Seahorses and pipefish")
    }

#if canImport(ImageIO)
    /// The contract's first question for CC-003: does WebP decode here with its transparency
    /// and colour? Run it on an iPhone, not only in the simulator.
    func testWebPDecodesWithTransparencyAndColour() async throws {
        let store = try store(decoder: ImageIOIllustrationDecoder())
        for rendition in [IllustrationRendition.thumbnail, .medium, .full] {
            let image = try await loaded(store, .init(speciesID: parrotfish, variant: .key("adult_male_terminal"), rendition: rendition))
            XCTAssertEqual(image.width, rendition.rawValue)
            XCTAssertEqual(image.height, rendition.rawValue / 2)
            let picture = try XCTUnwrap(image.cgImage)
            XCTAssertEqual(try pixel(picture, x: 0, y: 0)[3], 0, "the corner is clear")
            // #2FA84F, away from the revision dot.
            let body = try pixel(picture, x: picture.width / 2, y: picture.height / 2)
            for (channel, value) in zip(body, [0x2F, 0xA8, 0x4F, 0xFF]) { XCTAssertEqual(Int(channel), value, accuracy: 6) }
        }
    }

    private func pixel(_ image: CGImage, x: Int, y: Int) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 4)
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: -x, y: y - image.height + 1, width: image.width, height: image.height))
        }
        return bytes
    }
#endif

    // MARK: Fixtures

    private enum Damage: CaseIterable { case missing, cutShort, notAPicture, wrongSize }

    private func fixtureManifest() throws -> JSON {
        let url = try TestResources.fixture(named: "IllustrationManifest", subdirectory: "Illustrations")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? JSON)
    }

    private func edit(_ manifest: inout JSON, _ change: (inout [JSON]) -> Void) {
        var assets = manifest["assets"] as! [JSON]
        change(&assets)
        manifest["assets"] = assets
    }

    /// The same entry at another revision, with the file names that go with it.
    private func revision(_ number: Int, of asset: JSON) -> JSON {
        var new = asset
        let old = asset["revision"] as! Int
        new["revision"] = number
        for kind in ["display", "thumbnail"] {
            var file = asset[kind] as! JSON
            file["path"] = (file["path"] as! String).replacingOccurrences(of: "-r\(old)", with: "-r\(number)")
            new[kind] = file
        }
        return new
    }

    private func library(packVersion: Int? = 26, eligibility: IllustrationEligibility = .testFixtures(), _ change: (inout JSON) -> Void = { _ in }) throws -> SpeciesIllustrationLibrary {
        var manifest = try fixtureManifest()
        change(&manifest)
        return SpeciesIllustrationLibrary(manifest: try JSONSerialization.data(withJSONObject: manifest), cataloguePackVersion: packVersion, eligibility: eligibility)
    }

    /// A private copy of the fixtures that a test may damage. On an iPhone they come from the
    /// test bundle, which Xcode packs without folders.
    private func folder(_ change: (inout JSON) -> Void = { _ in }) throws -> URL {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        for folder in ["display", "thumbnails"] { try files.createDirectory(at: root.appendingPathComponent(folder), withIntermediateDirectories: true) }
        var manifest = try fixtureManifest()
        let source = TestResources.fixturePacksRoot.appendingPathComponent("Illustrations", isDirectory: true)
        for asset in manifest["assets"] as! [JSON] {
            for kind in ["display", "thumbnail"] {
                let path = (asset[kind] as! JSON)["path"] as! String
                let inRepository = source.appendingPathComponent(path)
                let url = files.fileExists(atPath: inRepository.path) ? inRepository
                    : try XCTUnwrap(Bundle(for: SpeciesIllustrationTests.self).url(forResource: (path as NSString).lastPathComponent, withExtension: nil))
                try files.copyItem(at: url, to: root.appendingPathComponent(path))
            }
        }
        change(&manifest)
        try JSONSerialization.data(withJSONObject: manifest).write(to: root.appendingPathComponent("IllustrationManifest.json"))
        return root
    }

    private func apply(_ damage: Damage, to folder: URL, _ kind: String, _ species: UUID) throws {
        let directory = folder.appendingPathComponent(kind)
        let url = try XCTUnwrap(FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .first { $0.lastPathComponent.hasPrefix(species.uuidString.lowercased()) })
        let data = try Data(contentsOf: url)
        switch damage {
        case .missing: try FileManager.default.removeItem(at: url)
        case .cutShort: try data.prefix(data.count / 2).write(to: url)
        case .notAPicture: try Data("GIF89a, or anything that isn't WebP".utf8).write(to: url)
        case .wrongSize:
            let other = try XCTUnwrap(FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
                .first { $0.lastPathComponent.hasPrefix(seahorse.uuidString.lowercased()) })
            try Data(contentsOf: other).write(to: url)
        }
    }

    private func store(in folder: URL, decoder: any IllustrationDecoding = CountingDecoder(), cacheByteLimit: Int = SpeciesIllustrationStore.cacheByteLimit) -> SpeciesIllustrationStore {
        SpeciesIllustrationStore(pack: { IllustrationPack(directory: folder, cataloguePackVersion: 26, eligibility: .testFixtures()) },
                                 decoder: decoder, cacheByteLimit: cacheByteLimit, log: { _ in })
    }

    private func store(decoder: any IllustrationDecoding = CountingDecoder(), cacheByteLimit: Int = SpeciesIllustrationStore.cacheByteLimit) throws -> SpeciesIllustrationStore {
        store(in: try folder(), decoder: decoder, cacheByteLimit: cacheByteLimit)
    }

    private func loaded(_ store: SpeciesIllustrationStore, _ request: SpeciesIllustrationRequest) async throws -> IllustrationImage {
        let state = await store.load(request)
        return try XCTUnwrap(state.image?.image, "\(state)")
    }
}

/// Stands in for ImageIO, which Linux doesn't have: the size from the header, no pixels.
private final class CountingDecoder: IllustrationDecoding, @unchecked Sendable {
    private let lock = NSLock()
    private var seen: [(width: Int, height: Int)] = []
    private let fails: Bool, delay: TimeInterval

    init(fails: Bool = false, delay: TimeInterval = 0) { self.fails = fails; self.delay = delay }

    var sources: [(width: Int, height: Int)] { lock.withLock { seen } }

    func decode(_ data: Data, maxPixelSize: Int) -> IllustrationImage? {
        guard case .success(let size) = WebPHeader.parse(data) else { return nil }
        lock.withLock { seen.append(size) }
        if delay > 0 { Thread.sleep(forTimeInterval: delay) }
        if fails { return nil }
        let scale = min(1, Double(maxPixelSize) / Double(max(size.width, size.height)))
        return IllustrationImage(width: Int((Double(size.width) * scale).rounded()), height: Int((Double(size.height) * scale).rounded()))
    }
}

private final class Log: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [IllustrationDiagnostic] = []
    func add(_ entry: IllustrationDiagnostic) { lock.withLock { entries.append(entry) } }
    var codes: [IllustrationDiagnostic.Code] { lock.withLock { entries.map(\.code) } }
}

private struct NoRegionStore: FieldGuideRegionStore {
    func load() -> String? { nil }
    func save(_ id: String) {}
}
