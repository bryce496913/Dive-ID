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

    func testZoomStaysFiniteAndInBoundsWhateverIsReported() {
        let size = CGSize(width: 400, height: 600), far = CGSize(width: 9_999, height: -9_999)
        var zoom = PilotZoom()
        zoom.zoom(to: 4, about: .zero, in: size)
        let before = zoom
        for bad in [Double.nan, .infinity, -.infinity] {
            zoom.zoom(to: bad, about: .zero, in: size)
            zoom.zoom(to: 2, about: CGSize(width: bad, height: 0), in: size)
            zoom.pan(to: CGSize(width: 0, height: bad), in: size)
        }
        XCTAssertEqual(zoom, before)
        // The space shrinks, as when the phone turns: the edge stays outside it.
        zoom.pan(to: far, in: size)
        XCTAssertEqual(zoom.offset, CGSize(width: 600, height: -900))
        zoom.clamp(in: CGSize(width: 600, height: 200))
        XCTAssertEqual(zoom.offset, CGSize(width: 600, height: -300))
        zoom.clamp(in: .zero)
        XCTAssertEqual(zoom.offset, .zero)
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

        let reopened = open(notes), note = try XCTUnwrap(reopened.notes(for: asset).first)
        XCTAssertEqual(reopened.notes, model.notes)
        XCTAssertEqual(note.observations, [.tooSmall, .poorContrast])
        XCTAssertEqual(note.note, "Tail fades")
        XCTAssertEqual(note.presentation, model.presentation)
        XCTAssertEqual([note.subject.pilotID, note.subject.displaySHA256], ["08", asset.display.sha256])
        XCTAssertEqual(note.subject.revision, 3)
        XCTAssertFalse(note.device.model.isEmpty)
        XCTAssertTrue(pilots.filter { $0 != asset }.allSatisfy { reopened.notes(for: $0).isEmpty })
        reopened.delete(note)
        XCTAssertEqual(open(notes).notes, [])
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
        let model = open(notes), asset = try lionfishAsset()
        XCTAssertNotNil(model.problem)
        XCTAssertTrue(model.add([.other], "", about: asset))
        let kept = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("notes-unreadable") }
        XCTAssertEqual(try kept.map { try String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8) }, ["not json"])
        XCTAssertEqual(open(notes).notes.count, 1)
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

    /// Not damaged, only unreadable at that moment: the notes come back, and nothing replaced them.
    @MainActor
    func testNotesThatCannotBeReadForAMomentAreNeverSavedOver() async throws {
        let notes = try notesFile(), asset = try lionfishAsset(), file = notes.file, away = file.appendingPathExtension("away")
        XCTAssertTrue(open(notes).add([.tooSmall], "first", about: asset))
        // A folder in the file's place exists and can't be read as one.
        try FileManager.default.moveItem(at: file, to: away)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        let model = open(notes)
        XCTAssertNotNil(model.problem)
        XCTAssertFalse(model.add([.other], "second", about: asset))
        let exported = await model.export([asset], names: [:], from: store(), to: temporaryFolder())
        XCTAssertNil(exported, "an export without the notes would look like a review of nothing")
        var isFolder: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path, isDirectory: &isFolder) && isFolder.boolValue, "left alone")

        try FileManager.default.removeItem(at: file)
        try FileManager.default.moveItem(at: away, to: file)
        XCTAssertTrue(model.add([.other], "second", about: asset))
        XCTAssertNil(model.problem)
        XCTAssertEqual(open(notes).notes.map(\.note), ["first", "second"])
    }

    /// SwiftUI may make a model it throws away, so making one must not touch the file.
    @MainActor
    func testMakingAModelReadsNothing() throws {
        let notes = try notesFile(), folder = notes.file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("damaged".utf8).write(to: notes.file)
        for _ in 1...3 { _ = PilotReviewModel(store: notes) }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["notes.json"])
    }

    @MainActor
    func testAHalfWrittenNoteSurvivesAndBecomesANoteOnce() async throws {
        let notes = try notesFile(), pilots = await store().pilots(), asset = try XCTUnwrap(pilots.first { $0.speciesID == lionfish }), other = pilots[0]
        let model = open(notes)
        model[draft: asset] = PilotDraft(observations: [.tooSmall], note: "The tail")
        model[draft: other] = PilotDraft(note: " \n")
        XCTAssertEqual(model.notes, [])
        model.saveDrafts()

        let reopened = open(notes)
        XCTAssertEqual(reopened[draft: asset], PilotDraft(observations: [.tooSmall], note: "The tail"))
        XCTAssertTrue(reopened[draft: other].isEmpty)
        XCTAssertTrue(reopened.addDraft(for: asset))
        XCTAssertFalse(reopened.addDraft(for: asset), "nothing left to save")
        let last = open(notes)
        XCTAssertEqual(last.notes.map(\.note), ["The tail"])
        XCTAssertTrue(last[draft: asset].isEmpty)
        // Another revision's draft is another draft.
        let old = try lionfishAsset { $0.replacingOccurrences(of: "adult-lateral-r3", with: "adult-lateral-r2").replacingOccurrences(of: "\"revision\": 3", with: "\"revision\": 2") }
        last[draft: old] = PilotDraft(note: "r2")
        XCTAssertTrue(last[draft: asset].isEmpty)
    }

    /// Storage full: what was typed stays on screen to try again.
    @MainActor
    func testADraftThatCannotBeSavedIsKept() throws {
        let notes = try notesFile(), model = open(notes), asset = try lionfishAsset()
        model[draft: asset] = PilotDraft(note: "keep me")
        try FileManager.default.createDirectory(at: notes.file.deletingLastPathComponent().deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: notes.file.deletingLastPathComponent())
        XCTAssertFalse(model.addDraft(for: asset))
        XCTAssertEqual(model[draft: asset].note, "keep me")
        XCTAssertNotNil(model.problem)
        try FileManager.default.removeItem(at: notes.file.deletingLastPathComponent())
        XCTAssertTrue(model.addDraft(for: asset))
        XCTAssertEqual(open(notes).notes.map(\.note), ["keep me"])
    }

    /// CC-004A wrote this shape. Its notes must open unchanged.
    @MainActor
    func testAFileFromBeforeDraftsStillOpens() throws {
        let notes = try notesFile(), asset = try lionfishAsset(), model = open(notes)
        XCTAssertTrue(model.add([.tooLarge], "", about: asset))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: notes.file)) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["schemaVersion", "notes"], "the same file, unless something is half written")
        XCTAssertEqual(open(notes).notes, model.notes)
    }

    @MainActor
    func testAnyTextComesBackExactlyFromTheFileAndTheExport() async throws {
        let texts = [String(repeating: "long ", count: 4_000) + "end", "Línea ñ 深海 🐠👩🏽‍🔬 e\u{301}", "one\ntwo\r\n\nthree", "\"quoted\" \\ /\ttab",
                     "# *not* a [link](x) `code` | <b>&amp;</b> ~~ _it_", "\u{0}\u{7}\u{2028}x"]
        let notes = try notesFile(), asset = try lionfishAsset(), model = open(notes)
        for (index, text) in texts.enumerated() { XCTAssertTrue(model.add([], text, about: asset, now: Date(timeIntervalSince1970: Double(1_800_000_000 + index)))) }
        XCTAssertEqual(open(notes).notes.map(\.note), texts)
        let written = await model.export([asset], names: [:], from: store(), to: temporaryFolder()), files = try XCTUnwrap(written)
        let export = try PilotReviewStore.decoder.decode(PilotReviewExport.self, from: Data(contentsOf: files[0]))
        XCTAssertEqual(export.pilots[0].notes.map(\.note), texts)
        let lines = try String(contentsOf: files[1], encoding: .utf8).split(separator: "\n").filter { $0.hasPrefix("- Note: ") }
        XCTAssertEqual(lines.count, texts.count, "one line each, whatever was typed")
        XCTAssertTrue(lines[2].hasPrefix("- Note: one two three ("), String(lines[2]))
        XCTAssertTrue(lines[4].hasPrefix(#"- Note: # \*not\* a \[link\](x) \`code\` \| \<b\>\&amp;\</b\> \~\~ \_it\_ ("#), String(lines[4]))
    }

    // MARK: Loading check and export

    @MainActor
    func testAnExportNeverRemovesTheOneBeingShared() async throws {
        let model = open(try notesFile()), store = store(), pilots = await store.pilots(), folder = temporaryFolder()
        let first = await model.export(pilots, names: [:], from: store, to: folder), second = await model.export(pilots, names: [:], from: store, to: folder)
        let files = try XCTUnwrap(first) + XCTUnwrap(second)
        XCTAssertEqual(Set(files.map(\.path)).count, 6)
        XCTAssertTrue(files.allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
        let export = try PilotReviewStore.decoder.decode(PilotReviewExport.self, from: Data(contentsOf: files[0]))
        XCTAssertEqual(export.pilots.count, 20)
        XCTAssertTrue(export.pilots.allSatisfy(\.notes.isEmpty))
        XCTAssertTrue(export.summary.contains("Reviewed: 0 of 20"))

        // An hour later nobody is still copying them.
        for file in files { try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(-7_200)], ofItemAtPath: file.deletingLastPathComponent().path) }
        let third = await model.export(pilots, names: [:], from: store, to: folder)
        XCTAssertFalse(files.contains { FileManager.default.fileExists(atPath: $0.path) })
        XCTAssertTrue(try XCTUnwrap(third).allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
    }

    @MainActor
    func testAnExportWithNoPilotsIsStillAReview() async throws {
        let folder = temporaryFolder(), store = SpeciesIllustrationStore(packs: { [Self.pack(folder)] }, decoder: CountingDecoder(), log: { _ in }), model = open(try notesFile())
        let pilots = await store.pilots()
        XCTAssertEqual(pilots, [])
        await model.loadAll(pilots, from: store)
        let written = await model.export(pilots, names: [:], from: store, to: temporaryFolder()), files = try XCTUnwrap(written)
        let export = try PilotReviewStore.decoder.decode(PilotReviewExport.self, from: Data(contentsOf: files[0]))
        XCTAssertEqual(export.pilots, [])
        XCTAssertEqual(export.failures.count, 1, "says why there are none")
    }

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
        XCTAssertEqual(files.map(\.pathExtension), ["json", "md", "csv"])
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
        let rows = try String(contentsOf: files[2], encoding: .utf8).components(separatedBy: "\r\n"), subject = try XCTUnwrap(PilotSubject(pilots[1]))
        XCTAssertEqual(rows.count, 3, "the header, the one note and the end of the file")
        XCTAssertTrue(rows[1].hasPrefix("\(subject.speciesID.uuidString.lowercased()),Common 02,Scientific,pilot,02,2,\(subject.displaySHA256),\(subject.thumbnailSHA256),Looks correct,\"Clear on\nthe boat\","), rows[1])
        XCTAssertTrue(rows[1].hasSuffix(",yes"))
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
                              "commonName", "scientificName", "displayWidth", "displayHeight", "displayBytes", "thumbnailBytes", "scientificQA", "technicalQA", "severity", "group",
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

    private static func pack(_ folder: URL) -> IllustrationPack { IllustrationPack(directory: folder, cataloguePackVersion: 27, eligibility: .pilot) }

    private func store(_ decoder: CountingDecoder = CountingDecoder()) -> SpeciesIllustrationStore {
        SpeciesIllustrationStore(packs: { [Self.pack(Self.folder)] }, decoder: decoder, log: { _ in })
    }

    private func lionfishAsset(_ change: (String) -> String = { $0 }) throws -> SpeciesIllustration {
        let manifest = try String(contentsOf: Self.folder.appendingPathComponent("IllustrationManifest.json"), encoding: .utf8)
        let library = SpeciesIllustrationLibrary(manifest: Data(change(manifest).utf8), cataloguePackVersion: 27, eligibility: .pilot)
        return try XCTUnwrap(library.primary(of: lionfish))
    }

    /// A throwaway copy of the folder whose manifest text is changed.
    private func copy(_ change: (String) -> String) throws -> URL {
        let copy = temporaryFolder(), manifest = copy.appendingPathComponent("IllustrationManifest.json")
        try copyPilots(from: Self.folder, to: copy)
        try Data(change(String(contentsOf: manifest, encoding: .utf8)).utf8).write(to: manifest)
        return copy
    }

    /// A model that has read its notes, as the gallery's has.
    @MainActor private func open(_ store: PilotReviewStore) -> PilotReviewModel {
        let model = PilotReviewModel(store: store)
        model.open()
        return model
    }

    private func notesFile() throws -> PilotReviewStore { PilotReviewStore(file: temporaryFolder().appendingPathComponent("PilotReview/notes.json")) }

    private func temporaryFolder() -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }
}
#endif
