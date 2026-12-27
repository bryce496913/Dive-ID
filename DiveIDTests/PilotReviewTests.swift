import Foundation
import XCTest
@testable import DiveID

#if DEBUG
/// The pilot gallery's trials, notes and export: what is compared is what was asked for, a
/// note never moves to another picture, and the export says only what it should.
final class PilotReviewTests: XCTestCase {
    private static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Data/SpeciesIllustrations/Integration/PilotIllustrations", isDirectory: true)
    private let lionfish = UUID(uuidString: "00000000-0000-0000-0000-000000000006")!

    // MARK: Lionfish revision 3

    func testRevision3IsShownWithItsHoldsAndNothingFromRevision2() async throws {
        let store = store(), found = await store.primaries()[lionfish], asset = try XCTUnwrap(found)
        XCTAssertEqual(asset.revision, 3)
        XCTAssertEqual(asset.display.sha256, "7ed4b061128effc8167fdc48e44930680a3add9706a3f4657ab6e5b5e0951f59")
        XCTAssertEqual(asset.thumbnail.sha256, "703c6723115c6720ccdf29722b875a2758d6771e75404dd8088f6a0b35e26398")
        XCTAssertEqual([asset.display.bytes, asset.thumbnail.bytes], [230_032, 23_276])
        XCTAssertEqual(asset.pilot?.scientificQA, "CORRECTED_PENDING_REVIEW")
        XCTAssertEqual(asset.pilot?.technicalQA, "FAIL")
        XCTAssertFalse(asset.productionEligible)
        let files = try FileManager.default.subpathsOfDirectory(atPath: Self.folder.path).filter { $0.contains("000000000006") }
        XCTAssertEqual(files.count, 2)
        XCTAssertTrue(files.allSatisfy { $0.contains("-r3") })
    }

    /// The revision is in the asset and in every file name, so an update can never show the old picture.
    func testEachRevisionReadsItsOwnFiles() async throws {
        let old = try copy { text in text.replacingOccurrences(of: "adult-lateral-r3", with: "adult-lateral-r2").replacingOccurrences(of: "\"revision\": 3", with: "\"revision\": 2") }
        for kind in ["display/", "thumbnails/"] {
            let end = kind == "display/" ? ".webp" : "-thumb.webp", stem = old.appendingPathComponent("\(kind)\(lionfish.uuidString.lowercased())-illus-adult-lateral-r").path
            try FileManager.default.moveItem(atPath: stem + "3" + end, toPath: stem + "2" + end)
        }
        let decoder = CountingDecoder()
        for (folder, revision) in [(old, 2), (Self.folder, 3)] {
            let store = SpeciesIllustrationStore(packs: { [Self.pack(folder)] }, decoder: decoder, log: { _ in })
            let shown = await store.load(.init(speciesID: lionfish))
            XCTAssertEqual(shown.image?.asset.revision, revision)
            XCTAssertTrue(try XCTUnwrap(shown.image?.load.file.path).hasSuffix("-r\(revision)-thumb.webp"))
        }
    }

    // MARK: Renditions

    func testEachRenditionComesFromItsOwnFileAndIsKeptApart() async throws {
        let decoder = CountingDecoder(), store = store(decoder)
        var seen: [IllustrationRendition: LoadedIllustration] = [:]
        // Smallest first and again: a small picture in memory must not answer for a large one.
        for round in 1...2 {
            for rendition in [IllustrationRendition.thumbnail, .medium, .full] {
                let state = await store.load(.init(speciesID: lionfish, rendition: rendition, exact: true))
                let loaded = try XCTUnwrap(state.image)
                XCTAssertEqual(max(loaded.image.width, loaded.image.height), rendition.rawValue)
                XCTAssertEqual(loaded.load.file, rendition == .thumbnail ? loaded.asset.thumbnail : loaded.asset.display)
                XCTAssertEqual(loaded.load.fromMemory, round == 2)
                seen[rendition] = loaded
            }
        }
        XCTAssertEqual(decoder.sources.map(\.width), [256, 1_024, 1_024])
        XCTAssertNotEqual(seen[.medium], seen[.full])
        let bytes = await store.cachedByteCount
        XCTAssertEqual(bytes, seen.values.reduce(0) { $0 + $1.image.byteCount })
    }

    func testAnExactRequestNeverShowsAStandIn() async throws {
        let damaged = try copy { $0 }
        try Data("damaged".utf8).write(to: damaged.appendingPathComponent("thumbnails/\(lionfish.uuidString.lowercased())-illus-adult-lateral-r3-thumb.webp"))
        let store = SpeciesIllustrationStore(packs: { [Self.pack(damaged)] }, decoder: CountingDecoder(), log: { _ in })
        let ordinary = await store.load(.init(speciesID: lionfish)), exact = await store.load(.init(speciesID: lionfish, exact: true))
        XCTAssertEqual(ordinary.image?.load.file.width, 1_024, "the app falls back")
        XCTAssertEqual(exact, .invalidAsset, "a comparison says so instead")
        let next = await store.load(.init(speciesID: lionfish, rendition: .full, exact: true))
        XCTAssertNotNil(next.image, "the rest still works")
    }

    // MARK: Presentation

    func testTheDefaultIsTheAppsOwnPresentation() {
        let presentation = PilotPresentation()
        XCTAssertNil(presentation.rowSize.points)
        XCTAssertNil(presentation.rendition.rendition)
        XCTAssertEqual(presentation.background, .plate)
        XCTAssertEqual(PilotPresentation.RowSize.allCases.compactMap(\.points), [64, 72, 96, 108], "CX-005B's sizes")
    }

    func testZoomKeepsThePointUnderTheFingersAndNeverLosesThePicture() {
        let size = CGSize(width: 400, height: 600)
        var zoom = PilotZoom()
        zoom.pan(to: CGSize(width: 50, height: 50), in: size)
        XCTAssertEqual(zoom, PilotZoom(), "nothing to pan at full size")
        zoom.zoom(to: 2, about: CGSize(width: 100, height: -50), in: size)
        XCTAssertEqual(zoom.offset, CGSize(width: -100, height: 50))
        zoom.pan(to: CGSize(width: 900, height: -900), in: size)
        XCTAssertEqual(zoom.offset, CGSize(width: 200, height: -300))
        zoom.zoom(to: 100, about: .zero, in: size)
        XCTAssertEqual(zoom.scale, 8)
        zoom.zoom(to: 0.1, about: .zero, in: size)
        XCTAssertEqual(zoom, PilotZoom())
    }

    func testObservationsThatContradictReplaceEachOther() {
        var chosen: Set<PilotObservation> = []
        chosen.toggle(.tooSmall); chosen.toggle(.poorContrast)
        XCTAssertEqual(chosen, [.tooSmall, .poorContrast])
        chosen.toggle(.tooLarge)
        XCTAssertEqual(chosen, [.tooLarge, .poorContrast])
        chosen.toggle(.looksCorrect)
        XCTAssertEqual(chosen, [.looksCorrect])
        chosen.toggle(.other)
        XCTAssertEqual(chosen, [.other])
        chosen.toggle(.other)
        XCTAssertEqual(chosen, [])
    }

    // MARK: Notes

    @MainActor
    func testNotesPersistWithTheirPictureAndSettingsAndCanBeDeleted() async throws {
        let notes = try notesFile(), pilots = await store().pilots(), asset = try XCTUnwrap(pilots.first { $0.speciesID == lionfish })
        let model = PilotReviewModel(store: notes)
        model.presentation = PilotPresentation(rowSize: .pt96, rendition: .medium, background: .white)
        XCTAssertFalse(model.add([], "  ", about: asset), "an empty note is not a note")
        XCTAssertTrue(model.add([.poorContrast, .tooSmall], " Tail fades ", about: asset, now: Date(timeIntervalSince1970: 1_800_000_000)))

        let reopened = PilotReviewModel(store: notes), note = try XCTUnwrap(reopened.notes(for: asset).first)
        XCTAssertEqual(reopened.notes, model.notes)
        XCTAssertEqual(note.observations, [.tooSmall, .poorContrast])
        XCTAssertEqual(note.note, "Tail fades")
        XCTAssertEqual(note.presentation, model.presentation)
        XCTAssertEqual([note.subject.pilotID, note.subject.displaySHA256], ["08", asset.display.sha256])
        XCTAssertEqual(note.subject.revision, 3)
        XCTAssertFalse(note.device.model.isEmpty)
        XCTAssertTrue(pilots.filter { $0 != asset }.allSatisfy { reopened.notes(for: $0).isEmpty })
        reopened.delete(note)
        XCTAssertEqual(PilotReviewModel(store: notes).notes, [])
    }

    @MainActor
    func testANoteIsNeverCarriedToAnotherRevisionOrPicture() throws {
        let current = try lionfishAsset(), old = try lionfishAsset { $0.replacingOccurrences(of: "adult-lateral-r3", with: "adult-lateral-r2").replacingOccurrences(of: "\"revision\": 3", with: "\"revision\": 2") }
        // The same revision number on different pixels.
        let swapped = try lionfishAsset { $0.replacingOccurrences(of: "7ed4b061", with: "00000000") }
        let model = PilotReviewModel(store: try notesFile())
        for asset in [old, swapped] { XCTAssertTrue(model.add([.looksCorrect], "", about: asset)) }
        XCTAssertEqual(old.revision, 2)
        XCTAssertEqual(model.notes(for: current), [])
        XCTAssertEqual(model.earlierNotes(for: current).count, 2)
        let exported = export([current], notes: model.notes)
        XCTAssertEqual(exported.pilots.first?.notes, [])
        XCTAssertEqual(exported.earlierNotes.count, 2)
        XCTAssertTrue(exported.summary.contains("not carried over"))
    }

    @MainActor
    func testAnUnreadableNotesFileIsKeptNotOverwritten() throws {
        let notes = try notesFile(), folder = notes.file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: notes.file)
        let model = PilotReviewModel(store: notes), asset = try lionfishAsset()
        XCTAssertNotNil(model.problem)
        XCTAssertTrue(model.add([.other], "", about: asset))
        let kept = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("notes-unreadable") }
        XCTAssertEqual(try kept.map { try String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8) }, ["not json"])
        XCTAssertEqual(PilotReviewModel(store: notes).notes.count, 1)
    }

    @MainActor
    func testANoteThatCannotBeSavedIsNotShownAsSaved() throws {
        let blocked = try notesFile()
        try FileManager.default.createDirectory(at: blocked.file.deletingLastPathComponent().deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: blocked.file.deletingLastPathComponent())  // a file where the folder should be
        let model = PilotReviewModel(store: blocked), asset = try lionfishAsset()
        XCTAssertFalse(model.add([.other], "", about: asset))
        XCTAssertEqual(model.notes, [])
        XCTAssertNotNil(model.problem)
    }

    // MARK: Loading check and export

    @MainActor
    func testTheLoadingCheckReadsAllFortyFilesAndTheExportReportsThem() async throws {
        let store = store(), pilots = await store.pilots(), model = PilotReviewModel(store: try notesFile())
        await model.loadAll(pilots, from: store)
        XCTAssertTrue(try XCTUnwrap(model.loadCheck).hasPrefix("40 of 40 pictures loaded."), model.loadCheck ?? "")
        XCTAssertTrue(model.loadCheck!.contains("512 px: 20 of 20"))
        XCTAssertEqual(model.measurements.count, 60)
        XCTAssertTrue(model.measurements.values.allSatisfy { $0.failure == nil && $0.drawnWidth.map { $0 > 0 } == true && $0.decodingMilliseconds != nil })
        let bytes = await store.cachedByteCount
        XCTAssertLessThanOrEqual(bytes, SpeciesIllustrationStore.cacheByteLimit)

        // Coming back from memory is not a new measurement.
        let before = model.measurements, request = SpeciesIllustrationRequest(speciesID: pilots[19].speciesID, rendition: .full, exact: true)
        let state = await store.load(.init(speciesID: request.speciesID, variant: .key(pilots[19].variant.key), rendition: .full, exact: true))
        XCTAssertEqual(state.image?.load.fromMemory, true)
        model.record(pilots[19], request, state, on: .preview)
        XCTAssertEqual(model.measurements, before)

        XCTAssertTrue(model.add([.looksCorrect], "Clear on\nthe boat", about: pilots[1]))
        let names = Dictionary(uniqueKeysWithValues: pilots.map { ($0.speciesID, (common: "Common \($0.pilot!.number)", scientific: "Scientific")) })
        let written = await model.export(pilots, names: names, from: store, app: AppInfo(version: "0.5", build: "3", channel: "debug"), to: temporaryFolder())
        let files = try XCTUnwrap(written)
        XCTAssertEqual(files.map(\.pathExtension), ["json", "md"])
        let export = try PilotReviewStore.decoder.decode(PilotReviewExport.self, from: Data(contentsOf: files[0]))
        XCTAssertEqual(export.pilots.map(\.subject), pilots.compactMap(PilotSubject.init))
        XCTAssertEqual(export.pilots.map(\.subject.revision), pilots.map(\.revision))
        XCTAssertEqual(export.pilots[1].notes, model.notes.map { $0 })
        XCTAssertEqual(export.measurements.count, 60)
        XCTAssertEqual(export.failures, [])
        XCTAssertTrue(export.pilots.allSatisfy { !$0.productionEligible })
        let summary = try String(contentsOf: files[1], encoding: .utf8)
        XCTAssertTrue(summary.contains("### 02 Common 02, r2\n- Looks correct: Clear on the boat (Row: App default."), summary)
        XCTAssertTrue(summary.contains("Not an approval"))
        XCTAssertTrue(summary.contains("Reviewed: 1 of 20"))
    }

    /// Everything the export can hold, by name. A new field has to be added here on purpose.
    func testTheExportHoldsOnlyTheListedFields() async throws {
        let asset = try lionfishAsset(), subject = try XCTUnwrap(PilotSubject(asset))
        let note = PilotReviewNote(id: UUID(), subject: subject, observations: [.other], note: "x", presentation: .init(), device: .current, createdAt: .now)
        let state = await store().load(.init(speciesID: lionfish))
        var export = export([asset], notes: [note], measurements: [PilotMeasurement(asset, .init(speciesID: lionfish), state)])
        XCTAssertEqual(export.failures, [])
        var keys: Set<String> = []
        func collect(_ value: Any) {
            if let object = value as? [String: Any] { keys.formUnion(object.keys); object.values.forEach(collect) }
            if let list = value as? [Any] { list.forEach(collect) }
        }
        collect(try JSONSerialization.jsonObject(with: PilotReviewStore.encoder.encode(export)))
        XCTAssertEqual(keys, ["schemaVersion", "kind", "meaning", "exportedAt", "device", "model", "system", "app", "version", "build", "configuration", "presentation",
                              "rowSize", "rendition", "background", "pilots", "subject", "pilotID", "speciesID", "assetID", "revision", "displaySHA256", "thumbnailSHA256",
                              "commonName", "scientificName", "displayWidth", "displayHeight", "displayBytes", "thumbnailBytes", "scientificQA", "technicalQA", "severity",
                              "productionEligible", "notes", "id", "observations", "note", "createdAt", "earlierNotes", "measurements", "requestedPixels", "file", "drawnWidth",
                              "drawnHeight", "waitedMilliseconds", "readingMilliseconds", "decodingMilliseconds", "decodedBytes", "memory", "cachedPictureBytes", "cacheLimitBytes", "failures"])
        export = self.export([asset], notes: [], measurements: [PilotMeasurement(asset, .init(speciesID: lionfish), .invalidAsset)], diagnostics: ["illustration checksumMismatch"])
        XCTAssertEqual(export.failures, ["08 r3 at 256 px: invalidAsset", "illustration checksumMismatch"])
    }

    // MARK: Helpers

    private func export(_ pilots: [SpeciesIllustration], notes: [PilotReviewNote], measurements: [PilotMeasurement] = [], diagnostics: [String] = []) -> PilotReviewExport {
        PilotReviewExport(illustrations: pilots, names: [:], notes: notes, presentation: .init(), measurements: measurements, cachedBytes: 0, diagnostics: diagnostics,
                          app: .init(version: "0.5", build: "3", configuration: "debug"))
    }

    private static func pack(_ folder: URL) -> IllustrationPack { IllustrationPack(directory: folder, cataloguePackVersion: 26, eligibility: .pilot) }

    private func store(_ decoder: CountingDecoder = CountingDecoder()) -> SpeciesIllustrationStore {
        SpeciesIllustrationStore(packs: { [Self.pack(Self.folder)] }, decoder: decoder, log: { _ in })
    }

    private func lionfishAsset(_ change: (String) -> String = { $0 }) throws -> SpeciesIllustration {
        let manifest = try String(contentsOf: Self.folder.appendingPathComponent("IllustrationManifest.json"), encoding: .utf8)
        let library = SpeciesIllustrationLibrary(manifest: Data(change(manifest).utf8), cataloguePackVersion: 26, eligibility: .pilot)
        return try XCTUnwrap(library.primary(of: lionfish))
    }

    /// A throwaway copy of the folder whose manifest text is changed.
    private func copy(_ change: (String) -> String) throws -> URL {
        let copy = temporaryFolder(), manifest = copy.appendingPathComponent("IllustrationManifest.json")
        try FileManager.default.copyItem(at: Self.folder, to: copy)
        try Data(change(String(contentsOf: manifest, encoding: .utf8)).utf8).write(to: manifest)
        return copy
    }

    private func notesFile() throws -> PilotReviewStore { PilotReviewStore(file: temporaryFolder().appendingPathComponent("PilotReview/notes.json")) }

    private func temporaryFolder() -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }
}
#endif
