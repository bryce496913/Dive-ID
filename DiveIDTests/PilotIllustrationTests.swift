import Foundation
import XCTest
@testable import DiveID

/// The pilot candidates, read from the folder Xcode copies into Debug builds: every
/// one is found, loads and stays marked unapproved, and nothing else in the app changes.
final class PilotIllustrationTests: XCTestCase {
    private typealias JSON = [String: Any]
    private static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Data/SpeciesIllustrations/Integration/PilotIllustrations", isDirectory: true)
    private let lionfish = UUID(uuidString: "00000000-0000-0000-0000-000000000006")!, turtle = UUID(uuidString: "00000000-0000-0000-0000-000000000009")!
    private let tang = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!  // not a pilot
    private let mandarinfish = UUID(uuidString: "057a4730-aac2-5a14-8aac-5ac8b76e32a3")!

    /// Release and Internal have no other eligibility than this one and the test shapes'.
    func testProductionRefusesThePilotManifestEvenIfItSaysItIsApproved() throws {
        var manifest = try manifest()
        XCTAssertEqual(try library(manifest, .production).status, .invalid)
        manifest["purpose"] = "production"
        let library = try library(manifest, .production)
        XCTAssertEqual(library.illustratedSpeciesIDs, [])
        XCTAssertEqual(library.diagnostics.map(\.code), Array(repeating: .entryNotEligible, count: 20))
    }

#if DEBUG
    func testEveryPilotIsFoundInOrderForACatalogueSpecies() async throws {
        let store = SpeciesIllustrationStore(packs: { [Self.pack()] }, decoder: CountingDecoder(), log: { _ in })
        let pilots = await store.pilots()
        XCTAssertEqual(pilots.map(\.pilot!.number), (1...20).map { String(format: "%02d", $0) })
        XCTAssertEqual(Set(pilots.map(\.speciesID)).count, 20)
        XCTAssertTrue(pilots.allSatisfy { !$0.productionEligible && $0.styleVersion == "marine-naturalist-1.0" })
        XCTAssertEqual(pilots.filter { $0.revision == 2 }.map(\.pilot!.number), ["02", "07", "18"], "the corrected revisions")
        XCTAssertEqual(pilots.filter { $0.revision == 3 }.map(\.speciesID), [lionfish], "the owner's choice, D-CX-03")
        XCTAssertEqual(pilots.filter { $0.variant.key == "adult_male" }.map(\.pilot!.number), ["05", "06"])
        let catalogue = try await TestResources.catalogRepository(access: .publication).loadPack(id: .global)
        await store.checkSpecies(against: Set(catalogue.profiles.map(\.id)))
        let reported = await store.diagnostics
        XCTAssertEqual(reported, [])
    }

    /// The layout Xcode builds: the folder at the top of the app, beside IdentificationPacks.
    func testPilotsAreFoundInABuiltAppAndOnlyThere() async throws {
        let app = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).bundle", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: app) }
        let global = app.appendingPathComponent("IdentificationPacks/Global", isDirectory: true)
        try FileManager.default.createDirectory(at: global, withIntermediateDirectories: true)
        try Data(#"{"packVersion": 27}"#.utf8).write(to: global.appendingPathComponent("PackManifest.json"))
        let bundle = try XCTUnwrap(Bundle(url: app))
        let packs: @Sendable () -> [IllustrationPack] = { [.bundled(in: bundle)] + IllustrationPack.unapproved(in: bundle) }
        // As in Release and Internal: no folder, no pilots, and nothing found in the repository instead.
        let without = SpeciesIllustrationStore(packs: packs, decoder: CountingDecoder(), log: { _ in }), none = await without.pilots()
        XCTAssertEqual(none, [])
        let state = await without.load(.init(speciesID: lionfish)), reported = await without.diagnostics
        XCTAssertEqual(state, .unassigned)
        XCTAssertEqual(Set(reported.map(\.code)), [.manifestMissing, .pilotMissing])  // Both unapproved packs say the same, once.

        // A link, because the folder is large. Xcode copies it.
        try FileManager.default.createSymbolicLink(at: app.appendingPathComponent("PilotIllustrations"), withDestinationURL: Self.folder)
        let with = SpeciesIllustrationStore(packs: packs, decoder: CountingDecoder(), log: { _ in }), pilots = await with.pilots()
        XCTAssertEqual(pilots.count, 551)
        let picture = await with.load(.init(speciesID: lionfish, rendition: .full))
        XCTAssertEqual(picture.image?.asset.revision, 3)
    }

    func testEveryPictureLoadsAtBothSizesWithoutItsChecksumFailing() async throws {
        let store = SpeciesIllustrationStore(packs: { [Self.pack()] }, decoder: CountingDecoder(), log: { _ in })
        for pilot in await store.pilots() {
            for (rendition, file) in [(IllustrationRendition.thumbnail, pilot.thumbnail), (.full, pilot.display)] {
                let state = await store.load(.init(speciesID: pilot.speciesID, rendition: rendition))
                let loaded = try XCTUnwrap(state.image, "\(pilot.assetID) \(rendition)")
                XCTAssertEqual(loaded.asset, pilot)
                XCTAssertEqual([loaded.image.width, loaded.image.height], [file.width, file.height])
            }
        }
        let reported = await store.diagnostics
        XCTAssertEqual(reported, [])
    }

    func testAnApprovedIllustrationReplacesThePilotAndTheyNeverShareAPicture() async throws {
        // The same animal, variant and revision, approved: a different file under the same name.
        let approved = try pack { manifest in
            manifest["purpose"] = "production"
            self.edit(&manifest) { assets in
                assets = assets.filter { $0["speciesID"] as? String == self.lionfish.uuidString.lowercased() }
                assets[0]["productionEligible"] = true
                assets[0]["pilot"] = nil
            }
        }
        let store = SpeciesIllustrationStore(packs: { [IllustrationPack(directory: approved, cataloguePackVersion: 29), Self.pack()] }, decoder: CountingDecoder(), log: { _ in })
        let shown = await store.load(.init(speciesID: lionfish)), other = await store.load(.init(speciesID: turtle))
        XCTAssertNil(shown.image?.asset.pilot)
        XCTAssertNotNil(other.image?.asset.pilot)
        let primaries = await store.primaries(), pilots = await store.pilots()
        XCTAssertEqual(primaries.count, 20)
        XCTAssertEqual(primaries[lionfish]?.productionEligible, true)
        XCTAssertEqual(pilots.count, 20, "the gallery still lists it")
    }

    func testAnUnillustratedSpeciesOrVariantGetsNothing() async throws {
        let store = SpeciesIllustrationStore(packs: { [Self.pack()] }, decoder: CountingDecoder(), log: { _ in })
        let undrawn = await store.load(.init(speciesID: tang)), juvenile = await store.load(.init(speciesID: turtle, variant: .key("juvenile")))
        XCTAssertEqual(undrawn, .unassigned)
        XCTAssertEqual(juvenile, .variantUnavailable)
        // A male asked for as an ordinary adult is shown, and says it is a male.
        let labelled = await store.load(.init(speciesID: mandarinfish, variant: .key("adult"), allowsLabelledPrimary: true))
        XCTAssertEqual(labelled.image?.label, "Adult male")
    }

    func testEachFaultIsReportedForWhatItIsAndLosesOnlyThatPicture() async throws {
        let id = lionfish.uuidString.lowercased()
        let edits: [(IllustrationDiagnostic.Code, (inout JSON) -> Void)] = [
            (.entryNotEligible, { $0["productionEligible"] = true }),
            (.entryNotEligible, { $0["pilot"] = nil }),
            (.revisionMismatch, { $0["revision"] = 1 }),
            (.invalidMapping, { $0["speciesID"] = self.tang.uuidString.lowercased(); $0["assetID"] = "illus:\(self.tang.uuidString.lowercased()):adult:lateral" }),
            (.unsupportedFormat, { var file = $0["display"] as! JSON; file["format"] = "png"; $0["display"] = file })]
        for (code, change) in edits {
            var manifest = try manifest()
            edit(&manifest) { assets in change(&assets[assets.firstIndex { $0["speciesID"] as? String == id }!]) }
            let library = try library(manifest, .pilot)
            XCTAssertEqual(library.diagnostics.map(\.code), [code])
            XCTAssertEqual(library.illustratedSpeciesIDs.count, 19)
        }
        XCTAssertEqual(SpeciesIllustrationLibrary(manifest: nil, cataloguePackVersion: 29, eligibility: .pilot).diagnostics.map(\.code), [.pilotMissing])

        // A valid picture of another animal of the same size, and one that isn't there.
        let folder = try pack { _ in }, display = "display/\(id)-illus-adult-lateral-r3.webp"
        for (code, state) in [(IllustrationDiagnostic.Code.checksumMismatch, SpeciesIllustrationState.invalidAsset), (.resourceMissing, .resourceUnavailable)] {
            let file = folder.appendingPathComponent(display)
            if code == .resourceMissing { try FileManager.default.removeItem(at: file) } else {
                var data = try Data(contentsOf: file)
                data[data.count - 100] ^= 0xFF
                try data.write(to: file)
            }
            let store = SpeciesIllustrationStore(packs: { [IllustrationPack(directory: folder, cataloguePackVersion: 29, eligibility: .pilot)] }, decoder: CountingDecoder(), log: { _ in })
            let page = await store.load(.init(speciesID: lionfish, rendition: .full)), other = await store.load(.init(speciesID: turtle, rendition: .full))
            XCTAssertEqual(page, state)
            XCTAssertNotNil(other.image)
            let reported = await store.diagnostics
            XCTAssertEqual(reported.map(\.code), [code])
        }
    }

    /// Matches, their strength, their reasons and the guided question: the same whether or not
    /// anything is illustrated, for animals with a picture and without.
    @MainActor
    func testSearchFieldGuideAndRecordsAreTheSameWithIllustrationsAndWithout() async throws {
        let catalog = TestResources.catalogRepository(access: .publication)
        let service = LocalMarineLifeIdentificationService(catalogRepository: catalog, searchEngine: ConfiguredDescriptionSearchEngine(selection: .productionDefault))
        let descriptions = ["orange fish with three white bars living in an anemone", "red and white striped fish with long venomous spines",
                            "huge shark with white spots", "blue tang with a yellow tail", "small brown crab", "green turtle eating seagrass",
                            "yellow butterflyfish with a black band through the eye", "small goby with a shrimp in a burrow", "long moray eel with white spots",
                            "flat ray with blue spots", "black sea urchin with very long spines"]
        func results() async throws -> [[IdentificationMatch]] {
            var all: [[IdentificationMatch]] = []
            for text in descriptions { all.append(try await service.identify(request: .init(source: .description(text), context: .init(region: .global)), processedPhoto: nil)) }
            return all
        }
        let guide = FieldGuideViewModel(catalog: catalog, regionStore: NoRegionStore())
        await guide.load()
        let before = try await results()
        let store = SpeciesIllustrationStore(packs: { [Self.pack(), Self.candidates()] }, decoder: CountingDecoder(), log: { _ in })
        let illustrated = Set(await store.primaries().keys)
        XCTAssertEqual(illustrated.count, 551)
        for species in Set(before.joined().map(\.species.id)).intersection(illustrated) { _ = await store.load(.init(speciesID: species, rendition: .full)) }
        let after = try await results()
        // Each run gives its matches new IDs, so compare everything a diver sees.
        let shown = { (all: [[IdentificationMatch]]) in all.map { $0.map { "\($0.rank) \($0.species.id) \($0.matchStrength) \($0.explanation) \($0.distinguishingFeatures) \(String(describing: $0.evidence))" } } }
        XCTAssertEqual(shown(before), shown(after))
        XCTAssertTrue(before.allSatisfy { !$0.isEmpty })
        XCTAssertTrue(before.joined().contains { !illustrated.contains($0.species.id) }, "species without a picture are still suggested")

        let with = guide.groups(illustrated: illustrated), without = guide.groups(illustrated: [])
        XCTAssertEqual(with.map(\.id), without.map(\.id))
        XCTAssertEqual(with.map(\.count), without.map(\.count))
        let pack = try await catalog.loadPack(id: .global)
        for profile in pack.profiles where illustrated.contains(profile.id) {
            XCTAssertFalse(profile.summary.isEmpty, profile.commonName)
            XCTAssertNil(profile.bundledImage)
        }
    }

    /// Ranking, match strength, questions, choices and regions can't use a picture, because
    /// nothing that decides them can see one. Whoever changes that meets this test first.
    func testNothingThatIdentifiesCanSeeAnIllustration() throws {
        let core = Self.folder.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("DiveID/Core", isDirectory: true)
        var read = 0
        for folder in ["Identification", "Services"] {
            for file in try FileManager.default.contentsOfDirectory(at: core.appendingPathComponent(folder), includingPropertiesForKeys: nil)
            where file.pathExtension == "swift" && file.lastPathComponent != "SpeciesIllustrationStore.swift" {
                read += 1
                let source = try String(contentsOf: file, encoding: .utf8)
                for word in ["SpeciesIllustration", "speciesIllustrations", "IllustrationPack"] { XCTAssertFalse(source.contains(word), "\(file.lastPathComponent) mentions \(word)") }
            }
        }
        XCTAssertGreaterThan(read, 20)
    }

    func testThePagePlateFollowsTheAnimalsShape() async throws {
        let store = SpeciesIllustrationStore(packs: { [Self.pack()] }, decoder: CountingDecoder(), log: { _ in })
        for pilot in await store.pilots() {
            let height = 361 / pilot.pagePlateRatio(padding: 8)
            XCTAssertLessThanOrEqual(height, 402, "the name stays on screen")
            XCTAssertGreaterThanOrEqual(height, 145)
            if pilot.aspectRatio > 1 {
                // The picture fills the plate to its padding, so nothing is cropped or left over.
                XCTAssertEqual((361 - 16) / (height - 16), pilot.aspectRatio, accuracy: 0.01)
            }
        }
    }

    func testTheCaptionSaysThePictureIsNotApproved() {
        XCTAssertEqual(AppCopy.illustrationCaption("Adult male", pilot: "Pilot 05"), "AI-generated illustration · Adult male · Pilot 05, not approved")
        XCTAssertEqual(AppCopy.illustrationCaption(nil), "AI-generated illustration")
    }

#if canImport(ImageIO)
    /// Needs Xcode: the real decoder on every candidate, both files of each, as the health report
    /// does it on a phone. The right animal and size, not blank, see-through, and memory stays bounded.
    func testEveryIntegratedPictureDecodesOnApplePlatforms() async throws {
        let store = SpeciesIllustrationStore(packs: { [Self.pack(), Self.candidates()] }, log: { _ in })
        let check = await IllustrationCheck.run(store), cached = await store.cachedByteCount
        XCTAssertEqual(check.faults, [])
        XCTAssertEqual([check.files, check.passed, check.inspected], [1_024, 1_024, 1_024])
        XCTAssertLessThanOrEqual(cached, SpeciesIllustrationStore.cacheByteLimit)
    }

    /// Needs Xcode: the real decoder on all forty files.
    func testEveryPilotDecodesOnApplePlatforms() async throws {
        let store = SpeciesIllustrationStore(packs: { [Self.pack()] }, log: { _ in })
        for pilot in await store.pilots() {
            for rendition in [IllustrationRendition.thumbnail, .full] {
                let state = await store.load(.init(speciesID: pilot.speciesID, rendition: rendition))
                let picture = try XCTUnwrap(state.image?.image.cgImage, pilot.assetID)
                XCTAssertFalse([.none, .noneSkipLast, .noneSkipFirst].contains(picture.alphaInfo), "transparent")
            }
        }
        let reported = await store.diagnostics
        XCTAssertEqual(reported, [])
    }
#endif

    private static func pack() -> IllustrationPack { IllustrationPack(directory: folder, cataloguePackVersion: 29, eligibility: .pilot) }
    private static func candidates() -> IllustrationPack {
        IllustrationPack(directory: folder.appendingPathComponent("Candidates", isDirectory: true), cataloguePackVersion: 29, eligibility: .pilot)
    }
#endif

    // MARK: Helpers

    private func manifest() throws -> JSON {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: Self.folder.appendingPathComponent("IllustrationManifest.json"))) as? JSON)
    }

    private func library(_ manifest: JSON, _ eligibility: IllustrationEligibility) throws -> SpeciesIllustrationLibrary {
        SpeciesIllustrationLibrary(manifest: try JSONSerialization.data(withJSONObject: manifest), cataloguePackVersion: 29, eligibility: eligibility)
    }

    private func edit(_ manifest: inout JSON, _ change: (inout [JSON]) -> Void) {
        var assets = manifest["assets"] as! [JSON]
        change(&assets)
        manifest["assets"] = assets
    }

    /// A throwaway copy of the folder with a changed manifest.
    private func pack(_ change: (inout JSON) -> Void) throws -> URL {
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try copyPilots(from: Self.folder, to: copy)
        addTeardownBlock { try? FileManager.default.removeItem(at: copy) }
        var manifest = try manifest()
        change(&manifest)
        try JSONSerialization.data(withJSONObject: manifest).write(to: copy.appendingPathComponent("IllustrationManifest.json"))
        return copy
    }
}

/// The pilots' own files, without the later candidates beside them, which are sixty megabytes.
func copyPilots(from folder: URL, to copy: URL) throws {
    try FileManager.default.createDirectory(at: copy, withIntermediateDirectories: true)
    for name in ["IllustrationManifest.json", "display", "thumbnails"] {
        try FileManager.default.copyItem(at: folder.appendingPathComponent(name), to: copy.appendingPathComponent(name))
    }
}
