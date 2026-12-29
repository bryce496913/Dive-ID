import Foundation
import XCTest
@testable import DiveID

/// One visit to the visual builder: the closest species so far, the search it starts, what
/// comes back from the results, and what a saved sighting and an export keep.
@MainActor
final class VisualIdentificationSessionTests: XCTestCase {
    private static let sharedCatalog = TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment)
    private var catalog: BundleMarineSpeciesCatalogRepository { Self.sharedCatalog }
    private func service() -> LocalMarineLifeIdentificationService { LocalMarineLifeIdentificationService(catalogRepository: catalog, searchEngine: ConfiguredDescriptionSearchEngine(selection: .productionDefault, bundle: TestResources.productionBundle)) }
    private func session(_ service: (any MarineLifeIdentificationService)? = nil, store: InMemoryIdentificationSessionStore = .init(), delay: Duration = .milliseconds(1), note: String = "", refinement: SearchRefinement = .init()) async -> VisualIdentificationSession {
        let session = VisualIdentificationSession(note: note, refinement: refinement, sessionStore: store, service: service ?? self.service(), catalog: catalog,
                                                  regionRepository: MutableSelectedDiveRegionRepository(initialRegion: .global), previewDelay: delay)
        await session.load()
        return session
    }
    private func pick(_ session: VisualIdentificationSession, _ picks: (VisualDescription.Section, String)...) { for (section, key) in picks { session.edit { $0.toggle(key, in: section) } } }

    // MARK: The closest so far

    func testChoicesAloneLeadToNamesAndNothingChosenToNone() async {
        let session = await session()
        XCTAssertEqual(session.preview, .nothing); XCTAssertFalse(session.canSearch)
        pick(session, (.animal, "shark"), (.markings, "spots"), (.size, "person"))
        await session.waitForPreview()
        guard case .closest(let list) = session.preview else { return XCTFail("\(session.preview)") }
        XCTAssertFalse(list.isEmpty); XCTAssertLessThanOrEqual(list.count, VisualIdentificationSession.previewLimit)
        XCTAssertFalse(AppCopy.visualPreview(session.preview).contains(where: \.isNumber), "never a count of matches")
        session.clearAll(); XCTAssertEqual(session.preview, .nothing)
    }

    func testTooLittleAsksForMore() async {
        let session = await session()
        pick(session, (.habitat, "reef")); await session.waitForPreview()
        XCTAssertEqual(session.preview, .none(needsMore: true)); XCTAssertTrue(session.canSearch, "the results then ask a question")
        session.edit { $0.toggleUnsure(.habitat) }
        XCTAssertEqual(session.preview, .nothing); XCTAssertTrue(session.canSearch)
    }

    func testQuickTapsAreOneSearchAndTheLastOneCounts() async {
        let service = RecordingService(), session = await session(service, delay: .milliseconds(40))
        for key in ["reef", "sand", "wreck", "wall"] { pick(session, (.habitat, key)) }
        await session.waitForPreview()
        let requests = await service.requests
        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.context.refinement?.visual?.habitats, ["reef", "sand", "wreck", "wall"])
    }

    func testAnOlderSearchNeverReplacesANewerOne() async {
        let service = RecordingService(holdsFirst: true), session = await session(service)
        pick(session, (.animal, "fish"))
        await service.waitForCalls(1)
        pick(session, (.animal, "fish"), (.animal, "ray"))
        await session.waitForPreview()
        XCTAssertEqual(session.preview.species.map(\.name), ["Species 2"])
        await service.release()
        for _ in 0..<20 { await Task.yield() }
        XCTAssertEqual(session.preview.species.map(\.name), ["Species 2"], "the first, late answer is dropped")
    }

    func testAFailedPreviewLeavesTheSearchUsable() async {
        let session = await session(RecordingService(fails: true))
        pick(session, (.animal, "fish")); await session.waitForPreview()
        XCTAssertEqual(session.preview, .failed); XCTAssertTrue(session.canSearch)
    }

    func testTheRequestIsChoicesAndNeverInventedText() async throws {
        let store = InMemoryIdentificationSessionStore(), session = await session(store: store)
        pick(session, (.animal, "ray"), (.shape, "flat"), (.markings, "spots"))
        let id = try await unwrap(session.submit()), request = try await store.request(for: id)
        XCTAssertEqual(request.source, .description("")); XCTAssertEqual(request.context.region, .global)
        XCTAssertEqual(request.context.refinement, SearchRefinement(visual: session.visual))
        session.setNote("  under a ledge ")
        let noted = try await store.request(for: try await unwrap(session.submit()))
        XCTAssertEqual(noted.source, .description("under a ledge"), "the note as written")
        XCTAssertNil(noted.context.refinesSessionID)
    }
    private func unwrap(_ id: UUID?) async throws -> UUID { try XCTUnwrap(id) }

    // MARK: Changing one's mind

    func testClearAllCanBeUndoneUntilSomethingElseIsChosen() async {
        let session = await session(note: "near the wreck")
        pick(session, (.animal, "fish"), (.shape, "tall"))
        let visual = session.visual
        session.clearAll()
        XCTAssertTrue(session.isEmpty); XCTAssertTrue(session.canUndoClear)
        session.undoClear()
        XCTAssertEqual(session.visual, visual); XCTAssertEqual(session.note, "near the wreck"); XCTAssertFalse(session.canUndoClear)
        session.clearAll(); pick(session, (.animal, "eel")); XCTAssertFalse(session.canUndoClear)
    }

    func testAChoiceReplacesAnOlderAnswerAboutTheSameThing() async {
        let session = await session()
        pick(session, (.animal, "fish"))
        session.takeBack(SearchRefinement(answers: [.markings: .values(["spots"]), .behavior: .notSure], guided: [.init(.tailColor, .option("yellow"), offered: ["yellow"]), .init(.size, .option("small"), offered: ["small"])]))
        session.edit { $0.toggleColor("black", part: "tail") }
        XCTAssertEqual(session.answers.guided.map(\.topic), ["size"])
        pick(session, (.markings, "bars"))
        XCTAssertNil(session.answers.answers[.markings]); XCTAssertEqual(session.answers.answers[.behavior], .notSure)
        session.removeDetail(.behavior); session.removeAnswer(session.answers.guided[0])
        XCTAssertTrue(session.answers.isEmpty)
    }

    func testChangingTheAnimalNeverLosesAChoice() async {
        let session = await session()
        pick(session, (.animal, "fish"), (.shape, "tall"), (.features, "tail-forked"))
        pick(session, (.animal, "fish"), (.animal, "crustacean"))
        XCTAssertEqual(session.setAside.count, 2)
        pick(session, (.animal, "crustacean"), (.animal, "fish"))
        XCTAssertTrue(session.setAside.isEmpty); XCTAssertEqual(session.visual.shape, "tall")
    }

    // MARK: Through the results and back

    private func builder(_ router: AppRouter) async -> VisualIdentificationSession {
        router.navigate(to: .visualIdentification)
        let session = router.visualSession(service: service(), catalog: catalog, regionRepository: MutableSelectedDiveRegionRepository(initialRegion: .global))
        await session.load()
        return session
    }
    private func results(_ router: AppRouter, _ id: UUID) async -> IdentificationResultsViewModel {
        let model = router.resultsModel(sessionID: id, service: service(), catalog: catalog)
        await model.loadIfNeeded()
        return model
    }

    func testFromAnEmptyBuilderToQuestionsASpeciesAndBack() async throws {
        let store = InMemoryIdentificationSessionStore(), router = AppRouter(sessionStore: store), session = await builder(router)
        pick(session, (.animal, "fish"), (.shape, "tall")); session.edit { $0.toggleColor("yellow", part: "body") }
        let first = try await unwrap(session.submit())
        router.navigate(to: .identificationResults(sessionID: first))
        let model = await results(router, first)
        guard case .loaded(let matches) = model.state else { return XCTFail("no matches") }
        XCTAssertEqual(model.visualChoices, session.visual); XCTAssertFalse(model.isRefined, "choices are the search, not an added detail")
        XCTAssertTrue(model.canRefine)
        XCTAssertTrue(matches.allSatisfy { $0.observationDescription.isEmpty && $0.refinement?.visual == session.visual })

        // A follow-up question about something not chosen, answered in place.
        let question = try XCTUnwrap(model.guided?.question)
        XCTAssertFalse([.animal, .shape, .bodyColor].contains(question.topic))
        model.answer(.option(question.offered[0]), to: question.topic); await model.waitForUpdate()
        XCTAssertEqual(model.guided?.answers.count, 1)

        // A species page and back: everything as it was.
        guard case .loaded(let now) = model.state, let match = now.first else { return XCTFail("no matches after the answer") }
        router.navigate(to: .speciesDetail(match.species, match)); router.goBack()
        XCTAssertTrue(router.resultsModel(sessionID: first, service: service(), catalog: catalog) === model)

        // Back in the builder the answer is still there, and the choices are the same visit's.
        router.goBack()
        XCTAssertTrue(router.visualSession(service: service(), catalog: catalog, regionRepository: MutableSelectedDiveRegionRepository(initialRegion: .global)) === session)
        XCTAssertEqual(session.answers.guided.map(\.topic), [question.topic.rawValue])
        let second = try await unwrap(session.submit()), request = try await store.request(for: second)
        XCTAssertEqual(request.context.refinement?.guided.count, 1); XCTAssertEqual(request.context.refinement?.visual, session.visual)

        // Leaving the builder ends the visit.
        router.path = []
        XCTAssertFalse(router.visualSession(service: service(), catalog: catalog, regionRepository: MutableSelectedDiveRegionRepository(initialRegion: .global)) === session)
    }

    func testDetailsAddedOnTheResultsKeepTheChoices() async throws {
        let store = InMemoryIdentificationSessionStore(), router = AppRouter(sessionStore: store), session = await builder(router)
        pick(session, (.animal, "turtle"))
        let first = try await unwrap(session.submit())
        router.navigate(to: .identificationResults(sessionID: first))
        let model = await results(router, first), wanted = SearchRefinement(answers: [.markings: .values(["patches"])])
        let started = await model.startRefinedSearch(wanted), refined = try XCTUnwrap(started)
        let request = try await store.request(for: refined)
        XCTAssertEqual(request.context.refinement, SearchRefinement(answers: wanted.answers, visual: session.visual), "the sheet can't lose the choices")
        router.showRefinedResults(refined, refinement: try XCTUnwrap(request.context.refinement), root: first, replacingRefined: nil)
        let second = await results(router, refined)
        XCTAssertTrue(second.isRefined); XCTAssertEqual(second.rootSessionID, first)
        // "Change" goes straight to the builder, past both results pages.
        router.editVisualDescription(note: "", refinement: second.currentRefinement)
        XCTAssertEqual(router.path, [.visualIdentification]); XCTAssertEqual(session.answers.answers, wanted.answers)
    }

    func testAWrittenSearchGoesOnInTheBuilder() async throws {
        let store = InMemoryIdentificationSessionStore(), router = AppRouter(sessionStore: store)
        let id = try await store.createSession(for: .init(source: .description("small fish under a ledge"), context: .init(region: .global)))
        router.path = [.descriptionSearch, .identificationResults(sessionID: id)]
        router.editVisualDescription(note: "small fish under a ledge", refinement: SearchRefinement(guided: [.init(.tailColor, .option("yellow"), offered: ["yellow"])]))
        XCTAssertEqual(router.path.last, .visualIdentification)
        let session = router.visualSession(service: service(), catalog: catalog, regionRepository: MutableSelectedDiveRegionRepository(initialRegion: .global))
        XCTAssertEqual(session.note, "small fish under a ledge"); XCTAssertEqual(session.answers.guided.count, 1); XCTAssertTrue(session.visual.isEmpty)
        // Going back leaves the written search as it was.
        router.goBack(); await router.waitForSessionUpdates()
        let kept = try await store.request(for: id)
        XCTAssertNil(kept.context.refinement)
    }

    // MARK: Saved, exported and restored

    func testASavedSightingKeepsTheChoicesAndIsNotWrittenText() async throws {
        var visual = VisualDescription(); visual.toggle("fish", in: .animal); visual.toggleColor("orange", part: "body"); visual.toggle("bars", in: .markings); visual.toggleMarkingColor("white", pattern: "bars")
        let request = IdentificationRequest(source: .description(""), context: .init(region: .global, refinement: SearchRefinement(visual: visual)))
        var match = try await XCTUnwrapAsync(await service().identifyOutcome(request: request, processedPhoto: nil).matches.first)
        match.refinement = request.context.refinement
        let saved = SavedIdentification(match: match)
        XCTAssertEqual(saved.observationDescription, "", "nothing is written for the diver")
        XCTAssertEqual(saved.refinement?.visual, visual); XCTAssertFalse(saved.isFromFieldGuide)

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("saved.json")
        _ = try await JSONSavedIdentificationRepository(fileURL: file).save(saved)
        let relaunched = try await JSONSavedIdentificationRepository(fileURL: file).fetchAll()
        XCTAssertEqual(relaunched.first?.refinement?.visual, visual)

        let export = DiveLogExport.wholeLog([], unassigned: relaunched), rows = DiveLogScreenTests.parseCSV(export.csv())
        func value(_ column: String) throws -> String { rows[1][try XCTUnwrap(rows[0].firstIndex(of: column))] }
        XCTAssertEqual(try value("saved_from"), "visual"); XCTAssertEqual(try value("observation_description"), ""); XCTAssertEqual(try value("observation_details_added"), "")
        XCTAssertEqual(try value("visual_description"), "Animal: Fish; Colours: Body: Orange; Markings: White vertical bars")
        let restored = InMemorySavedIdentificationRepository()
        _ = try await restored.importBackup(try DiveLogBackup.read(try export.json()))
        let back = await restored.fetchAll()
        XCTAssertEqual(back.first?.refinement?.visual, visual)
    }
    private func XCTUnwrapAsync<T>(_ value: T?) async throws -> T { try XCTUnwrap(value) }

    // MARK: Pictures

    func testEveryChoiceHasADrawingThatReads() throws {
        for section in VisualDescription.Section.allCases where section != .colors {
            for option in VisualTraits.everyOption(section) {
                let drawing = try XCTUnwrap(VisualPictogram.of(section, option.key), "\(section) \(option.key)")
                for text in [drawing.base, drawing.line, drawing.bold, drawing.fill] { XCTAssertNotNil(VisualPictogram.elements(text), "\(section) \(option.key)") }
                XCTAssertFalse((drawing.line + drawing.bold + drawing.fill).isEmpty, option.key)
            }
            XCTAssertEqual(Set(VisualPictogram.all[section]?.keys ?? [:].keys), Set(VisualTraits.everyOption(section).map(\.key)), "no drawing without a choice")
        }
        XCTAssertNil(VisualPictogram.elements("M 1")); XCTAssertNil(VisualPictogram.elements("Q 1 2"))
    }
}

/// Answers with a species named after the call, and can hold the first call back.
private actor RecordingService: MarineLifeIdentificationService {
    private(set) var requests: [IdentificationRequest] = []
    private let holdsFirst: Bool, fails: Bool
    private var held: CheckedContinuation<Void, Never>?
    init(holdsFirst: Bool = false, fails: Bool = false) { self.holdsFirst = holdsFirst; self.fails = fails }

    func identify(request: IdentificationRequest, processedPhoto: ProcessedPhoto?) async throws -> [IdentificationMatch] {
        requests.append(request)
        let number = requests.count
        if fails { throw LocalIdentificationError.catalogUnavailable }
        // Doesn't notice being cancelled, as a slow search might not.
        if holdsFirst, number == 1 { await withCheckedContinuation { held = $0 } }
        let species = Species(id: UUID(), commonName: "Species \(number)", scientificName: "s", summary: "", visualCharacteristics: [], habitat: "", geographicRange: "", imageAssetName: nil)
        return [IdentificationMatch(id: species.id, species: species, score: 0.5, scoreKind: .relativeMatch)]
    }
    func waitForCalls(_ count: Int) async { while requests.count < count { try? await Task.sleep(for: .milliseconds(2)) } }
    func release() { held?.resume(); held = nil }
}
