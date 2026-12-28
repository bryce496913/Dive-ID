import XCTest
@testable import DiveID

/// Follow-up questions: which are asked, what an answer means to the engine, conflicts,
/// the session's answers and limits, the results screen's model, and what is saved.
/// `GuidedIdentificationEvaluationTests` runs whole conversations.
@MainActor
final class GuidedIdentificationTests: XCTestCase {
    private typealias Session = GuidedIdentificationSession
    private let engine = EvidenceIdentificationEngine()
    /// Read once for all these tests.
    private static var pack: OfflineIdentificationPack?
    private func global() async throws -> OfflineIdentificationPack {
        if let pack = Self.pack { return pack }
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        Self.pack = pack
        return pack
    }

    private func refinement(_ answers: GuidedAnswer...) -> SearchRefinement { var value = SearchRefinement(); value.guided = answers; return value }
    private func search(_ text: String, _ refinement: SearchRefinement? = nil) async throws -> (trace: EvidenceIdentificationEngine.Trace, guidance: RefinementGuidance) {
        try await engine.guidedTrace(description: text, refinement: refinement, pack: global())
    }
    private func top(_ text: String, _ refinement: SearchRefinement? = nil) async throws -> [String] { try await search(text, refinement).trace.result.candidates.map(\.profile.commonName) }
    private func read(_ text: String, _ refinement: SearchRefinement?) -> RefinementReader.Reading {
        RefinementReader.read(MarineObservationParser().parse(text), refinement, parser: MarineObservationParser())
    }
    private func results(_ text: String, _ refinement: SearchRefinement?) async throws -> Session.Results {
        let pack = try await global(), (trace, guidance) = try await search(text, refinement)
        let matches = trace.result.candidates.enumerated().map { rank, item in
            var match = LocalMarineLifeIdentificationService.match(for: item, pack: pack, observationDescription: text); match.rank = rank + 1; return match
        }
        return .init(matches: matches, assessment: trace.result.assessment, guidance: guidance)
    }
    private func question(_ topic: RefinementTopic, value: Double = 1) -> RefinementQuestion {
        RefinementQuestion(topic: topic, offered: Array(topic.choices.map(\.key).prefix(4)), offersSomethingElse: !topic.isExhaustive || topic.choices.count > 4, value: value)
    }
    /// Results without a search, for the session's own rules.
    private func made(_ topic: RefinementTopic?, stop: RefinementStop? = nil) -> Session.Results {
        .init(matches: [], assessment: nil, guidance: RefinementGuidance(question: topic.map { question($0) }, stop: stop))
    }

    // MARK: The questions

    func testQuestionsAreShortNeutralAndAnswerable() {
        for topic in RefinementTopic.allCases {
            XCTAssertTrue(topic.question.hasSuffix("?"), topic.question)
            XCTAssertLessThanOrEqual(topic.question.count, 50, topic.question)
            let words = (topic.question + " " + topic.choices.map(\.label).joined(separator: " ")).lowercased()
            for term in ["dorsal", "caudal", "pectoral", "barbel", "compressed", "lateral", "peduncle", "truncate", "isn't", "wasn't"] { XCTAssertFalse(words.contains(term), "\(topic): \(term)") }
            XCTAssertGreaterThan(topic.choices.count, 1); XCTAssertLessThanOrEqual(topic.choices.count, 16)
            XCTAssertEqual(Set(topic.choices.map(\.key)).count, topic.choices.count)
            if topic.showsEveryChoice { XCTAssertLessThanOrEqual(topic.choices.count, 4, "\(topic) would show too many") }
        }
    }

    func testEveryAnswerIsEvidenceAboutItsOwnTopic() {
        for topic in RefinementTopic.allCases {
            XCTAssertTrue(topic.observations(for: .notSure, offered: []).isEmpty, "“Not sure” is never evidence")
            for choice in topic.choices {
                XCTAssertTrue(choice.observations.allSatisfy { $0.certainty > 0 && $0.certainty <= 1 && !$0.phrase.isEmpty }, "\(topic) \(choice.key)")
            }
            if !topic.isExhaustive {
                let denied = topic.observations(for: .somethingElse, offered: topic.choices.map(\.key))
                XCTAssertFalse(denied.isEmpty); XCTAssertTrue(denied.allSatisfy { !$0.isPresent }, "“Something else” rules out what was offered")
            }
        }
    }

    func testEveryQuestionTopicComesUpAcrossTheCatalogueAndNoneIsAboutASpecies() async throws {
        var asked = Set<RefinementTopic>()
        let names = Set(try await global().profiles.map { $0.commonName.lowercased() })
        for text in ["angelfish with stripes", "brown eel", "small red fish hiding on the reef", "ray with a long tail", "spotted grouper", "puffer with spots", "yellow butterflyfish", "blue surgeonfish", "goatfish", "shark", "fish", "crab", "lobster", "sea cucumber", "snail with a shell"] {
            for question in try await search(text).guidance.ranked {
                asked.insert(question.topic)
                XCTAssertGreaterThan(question.offered.count, 1)
                XCTAssertGreaterThanOrEqual(question.value, IdentificationRefinementService().minimumValue)
                XCTAssertEqual(question.choices.map(\.key), question.topic.choices.map(\.key).filter(question.offered.contains), "always in the same order, whatever is likely")
                for choice in question.choices { XCTAssertFalse(names.contains(choice.label.lowercased()), choice.label) }
            }
        }
        XCTAssertGreaterThanOrEqual(asked.count, 14, "\(asked)")
    }

    func testTheSameSearchAlwaysAsksTheSameQuestion() async throws {
        let first = try await search("striped fish on the reef").guidance, second = try await search("striped fish on the reef").guidance
        XCTAssertEqual(first.ranked, second.ranked); XCTAssertNotNil(first.question)
    }

    func testNothingAlreadyDescribedIsAsked() async throws {
        let cases: [(String, Set<RefinementTopic>)] = [("blue fish with a yellow tail", [.animal, .bodyColor, .tailColor]), ("long shark with spots on the sand", [.animal, .shape, .markings, .place]),
                                                      ("small fish with three vertical black stripes", [.animal, .size, .markings, .stripeDirection, .stripeCount, .stripeColor]), ("fish with no stripes and no spots", [.animal, .markings]),
                                                      ("red fish, I couldn't see the tail", [.bodyColor, .tailColor, .tailShape])]
        for (text, known) in cases {
            let asked = Set(try await search(text).guidance.ranked.map(\.topic))
            XCTAssertTrue(asked.isDisjoint(with: known), "“\(text)” asked \(asked.intersection(known))")
        }
    }

    func testAnimalsAreOnlyAskedAboutPartsTheyHave() async throws {
        let ofFishes: Set<RefinementTopic> = [.tailColor, .tailShape, .finColor, .snout, .whiskers]
        for text in ["octopus", "red crab", "a jellyfish", "sea turtle", "starfish on the sand"] {
            let asked = Set(try await search(text).guidance.ranked.map(\.topic))
            XCTAssertTrue(asked.isDisjoint(with: ofFishes), "“\(text)” asked \(asked)")
        }
        let eel = Set(try await search("brown eel").guidance.ranked.map(\.topic))
        XCTAssertTrue(eel.isDisjoint(with: [.finColor, .tailShape, .antennae, .claws]), "\(eel)")
        // Something that turned out not to be a fish is not asked about fins either.
        let creature = Set(try await search("a weird creature", refinement(GuidedAnswer(.animal, .option("other")))).guidance.ranked.map(\.topic))
        XCTAssertFalse(creature.isEmpty); XCTAssertTrue(creature.isDisjoint(with: ofFishes))
        XCTAssertTrue(creature.contains(.bodyPlan), "legs, a shell or arms come next")
    }

    func testOnlyAnimalsWithLegsAreAskedTheirLegColour() async throws {
        for text in ["blue butterflyfish", "fish", "brown eel", "sea turtle"] {
            let asked = Set(try await search(text).guidance.ranked.map(\.topic))
            XCTAssertFalse(asked.contains(.limbColor), text)
        }
        XCTAssertFalse(RefinementTopic.limbColor.applies(to: read("a crab with no legs", nil).parsed))
        XCTAssertTrue(RefinementTopic.limbColor.applies(to: read("a crab", nil).parsed))
        XCTAssertTrue(RefinementTopic.described(in: read("a crab with blue legs", nil).parsed).contains(.limbColor))
    }

    func testVagueDescriptionsStartWithABroadQuestion() async throws {
        for text in ["A weird creature.", "A big animal."] { let first = try await search(text).guidance.question?.topic; XCTAssertEqual(first, .animal, text) }
        for text in ["Fish.", "Something blue.", "A weird creature.", "A big animal."] {
            let (trace, guidance) = try await search(text)
            XCTAssertTrue(trace.result.candidates.isEmpty, "“\(text)” is still not enough for a match")
            let first = try XCTUnwrap(guidance.question, text)
            XCTAssertTrue([.animal, .shape, .bodyColor].contains(first.topic), "“\(text)” asked \(first.topic)"); XCTAssertNil(guidance.stop)
        }
    }

    func testNamesAreNotQuestionedAndSharedNamesStillAre() async throws {
        for name in ["Zanclus cornutus", "Clown anemonefish"] {
            let result = try await search(name).guidance
            XCTAssertEqual(result.stop, .named, name); XCTAssertNil(result.question)
        }
        let shared = try await search("angelfish").guidance
        XCTAssertNil(shared.stop); XCTAssertNotNil(shared.question, "many species are called that")
        let absent = try await search("a dolphin jumping out of the water").guidance
        XCTAssertEqual(absent.stop, .outsideCatalogue); XCTAssertNil(absent.question)
    }

    func testSpeciesWithSilentRecordsDoNotDecideTheQuestion() throws {
        func profile(_ number: Int, tail: String?) -> LocalSpeciesProfile {
            LocalSpeciesProfile(id: UUID(), commonName: "S\(number)", scientificName: "Testus s\(number)", aliases: [], categories: ["fish"], colors: ["blue"], markings: [], bodyShapes: ["compressed"], habitats: [], regions: ["global"], behaviors: [], keywords: [],
                                minimumSizeCentimeters: nil, maximumSizeCentimeters: 20, minimumDepthMeters: nil, maximumDepthMeters: nil, summary: "", distinguishingFeatures: tail.map { ["\($0) tail."] } ?? [], typicalHabitat: "", geographicRange: "", cautions: [], imageAssetName: nil)
        }
        func evaluation(_ records: [LocalSpeciesProfile]) -> IdentificationRefinementService.Evaluation {
            let pack = OfflineIdentificationPack(metadata: OfflineIdentificationPackMetadata(id: .global, schemaVersion: 1, packVersion: 1, displayName: "Test", shortDescription: "", geographicScope: "", regionAliases: ["global"], speciesCount: records.count, speciesResourceName: "Test", imageSubdirectory: "Images", includedWithApp: false, lastDataReviewDate: nil), profiles: records)
            return IdentificationRefinementService().evaluate(.tailColor, records.indices.map { ($0, 1 / Double(records.count)) }, SpeciesProfileIndex(pack: pack))
        }
        guard case .question(let question) = evaluation([profile(1, tail: "Yellow"), profile(2, tail: "White"), profile(3, tail: "Yellow"), profile(4, tail: "White")]) else { return XCTFail("a clear difference") }
        XCTAssertEqual(question.offered, ["white", "yellow"], "only what the leaders have, in the fixed order")
        XCTAssertGreaterThan(question.value, 0.4)
        guard case .notRecorded = evaluation([profile(1, tail: "Yellow")] + (2...8).map { profile($0, tail: nil) }) else { return XCTFail("one record can't carry a question") }
        guard case .noDifference = evaluation((1...4).map { profile($0, tail: "Yellow") }) else { return XCTFail("all the same") }
    }

    // MARK: What an answer means

    func testNoAnswerOrNotSureChangesNothing() async throws {
        for text in ["blue fish with a yellow tail", "angelfish", "Fish.", "long brown thing hiding in a hole"] {
            let plain = try await engine.search(description: text, pack: global()), first = try await search(text).trace.result
            let unsure = try await search(text, refinement(GuidedAnswer(.tailColor, .notSure), GuidedAnswer(.size, .notSure), GuidedAnswer(.shape, .notSure))).trace.result
            for other in [first, unsure] {
                XCTAssertEqual(other.candidates.map(\.profile.id), plain.candidates.map(\.profile.id), text); XCTAssertEqual(other.candidates.map(\.score), plain.candidates.map(\.score), text)
            }
        }
        let asked = try await search("angelfish", refinement(GuidedAnswer(.bodyColor, .notSure))).guidance
        XCTAssertFalse(asked.ranked.contains { $0.topic == .bodyColor }, "and isn't asked again")
    }

    func testAnAnswerWorksLikeTheSameWordsInTheDescription() {
        let answered = read("small fish", refinement(GuidedAnswer(.bodyColor, .option("yellow")), GuidedAnswer(.markings, .option("stripes")), GuidedAnswer(.stripeDirection, .option("vertical")))).parsed
        XCTAssertEqual(answered.original, "small fish", "never added to the text")
        let patterns = answered.observations.compactMap { item -> PatternOrientation? in if case .pattern(.stripes, _, _, let way, _) = item.kind { return way }; return nil }
        XCTAssertEqual(patterns, [.vertical], "one pair of stripes, not two")
        XCTAssertTrue(answered.conflicts.isEmpty)
    }

    func testRepeatingTheDescriptionAddsNoEvidence() async throws {
        let text = "yellow fish with stripes", plain = try await search(text).trace.result
        let repeated = try await search(text, refinement(GuidedAnswer(.bodyColor, .option("yellow")), GuidedAnswer(.markings, .option("stripes")), GuidedAnswer(.animal, .option("fish")))).trace.result
        XCTAssertEqual(repeated.candidates.map(\.profile.id), plain.candidates.map(\.profile.id)); XCTAssertEqual(repeated.candidates.map(\.score), plain.candidates.map(\.score))
    }

    func testSomethingElseCountsAgainstWhatWasOffered() async throws {
        let text = "angelfish", offered = ["black", "blue", "yellow"]
        let before = try await search(text).trace, after = try await search(text, refinement(GuidedAnswer(.bodyColor, .somethingElse, offered: offered))).trace
        XCTAssertEqual(after.parsed.observations.filter { !$0.isPresent }.count, 3)
        XCTAssertNotEqual(after.ranked.map(\.index), before.ranked.map(\.index)); XCTAssertEqual(after.ranked.count, before.ranked.count, "nobody is excluded")
    }

    func testAnAnswerThatDisagreesReplacesTheClueAndLimitsConfidence() async throws {
        let text = "Blue fish with a yellow tail", answer = GuidedAnswer(.tailColor, .option("black"))
        let reading = read(text, refinement(answer)).parsed
        let tails = reading.observations.compactMap { item -> ColorSet? in if case .color(let color, .tail, false) = item.kind { return color.main }; return nil }
        XCTAssertEqual(tails, [ColorSet(.black)], "one tail colour, the later one"); XCTAssertEqual(reading.conflicts.count, 1); XCTAssertEqual(reading.conflicts.first?.isSettled, false)
        let outcome = try await search(text, refinement(answer)).trace
        XCTAssertLessThanOrEqual(outcome.result.candidates.first?.score ?? 0, 0.6); XCTAssertEqual(outcome.result.assessment?.conflicts.count, 1)

        let corrected = read(text, refinement(GuidedAnswer(.tailColor, .option("black"), isCorrection: true))).parsed
        XCTAssertEqual(corrected.conflicts.first?.isSettled, true, "saying it was wrong settles it")
        XCTAssertEqual(corrected.observations.count, MarineObservationParser().parse(text).observations.count)
        let same = try await top("Blue fish with a black tail"), viaCorrection = try await top(text, refinement(GuidedAnswer(.tailColor, .option("black"), isCorrection: true)))
        XCTAssertGreaterThanOrEqual(Set(same).intersection(viaCorrection).count, 6, "as if it had been written so")
        XCTAssertFalse(read(text, refinement(GuidedAnswer(.tailColor, .option("black"), isCorrection: true))).parsed.wordingQuery.contains("yellow"), "nor does the word find yellow animals")
    }

    /// Every "Add Details" choice is read as the thing it names, never as another animal.
    func testAddedDetailsAreReadAsTheirOwnQuestion() {
        for (dimension, options) in RefinementQuestions.options {
            for option in options {
                var added = SearchRefinement(); added.answers = [dimension: .values([option.key])]
                let found = read("small fish", added).parsed.observations.dropFirst(2)
                XCTAssertFalse(found.isEmpty, "\(dimension) \(option.key)")
                for item in found { if case .group = item.kind { XCTFail("\(option.key) was read as an animal") } }
                if dimension == .habitat { XCTAssertTrue(found.allSatisfy { if case .habitat = $0.kind { return true }; return false }, option.key) }
            }
        }
    }

    func testNearColoursAndSizesAreNotConflicts() {
        XCTAssertTrue(read("grey fish", refinement(GuidedAnswer(.bodyColor, .option("gray")))).parsed.conflicts.isEmpty)
        XCTAssertTrue(read("small fish", refinement(GuidedAnswer(.size, .option("tiny")))).parsed.conflicts.isEmpty)
        XCTAssertFalse(read("a very big fish", refinement(GuidedAnswer(.size, .option("tiny")))).parsed.conflicts.isEmpty)
        XCTAssertFalse(read("fish with stripes", refinement(GuidedAnswer(.markings, .option("plain")))).parsed.conflicts.isEmpty)
    }

    func testAnswersThatNoLongerApplyAreKeptAndNotUsed() async throws {
        let stripes = GuidedAnswer(.markings, .option("stripes")), way = GuidedAnswer(.stripeDirection, .option("vertical"))
        XCTAssertTrue(read("yellow fish", refinement(way, stripes)).setAside.isEmpty, "in any order")
        let changed = read("yellow fish", refinement(GuidedAnswer(.markings, .option("plain")), way))
        XCTAssertEqual(changed.setAside, [.stripeDirection])
        let alone = read("yellow fish", refinement(GuidedAnswer(.markings, .option("plain"))))
        XCTAssertEqual(changed.parsed.observations, alone.parsed.observations)
        let asked = try await search("yellow fish", refinement(GuidedAnswer(.markings, .option("plain")), way)).guidance
        XCTAssertEqual(asked.setAside, [.stripeDirection]); XCTAssertFalse(asked.ranked.contains { $0.topic == .stripeDirection })
    }

    func testAddDetailsAndQuestionsShareOneReading() async throws {
        var both = refinement(GuidedAnswer(.tailColor, .option("yellow")))
        both.answers = [.markings: .values(["stripes"]), .size: .measured(value: 20, unit: .centimetres), .behavior: .notSure]
        let (trace, guidance) = try await search("blue fish", both)
        XCTAssertTrue(trace.parsed.observations.contains { if case .pattern(.stripes, _, _, _, _) = $0.kind { return true }; return false })
        let asked = Set(guidance.ranked.map(\.topic))
        XCTAssertTrue(asked.isDisjoint(with: [.markings, .size, .activity, .company, .tailColor]), "added details aren't asked again: \(asked)")
        XCTAssertFalse(asked.isEmpty)
    }

    // MARK: The session

    func testAnswersAreTakenOnceAndOnlyForTheQuestionShown() {
        var session = Session(refinement: nil, results: made(.shape))
        XCTAssertFalse(session.answer(.option("fish"), to: .animal), "not the question shown")
        XCTAssertFalse(session.answer(.option("nonsense"), to: .shape))
        XCTAssertTrue(session.answer(.option("long"), to: .shape))
        XCTAssertTrue(session.isUpdating); XCTAssertEqual(session.displayedQuestion?.topic, .shape, "stays while the results update")
        XCTAssertFalse(session.answer(.option("tall"), to: .shape), "a second tap"); XCTAssertFalse(session.remove(.shape)); XCTAssertFalse(session.clear())
        XCTAssertEqual(session.answers.count, 1)
        XCTAssertFalse(session.update(made(.bodyColor), for: nil), "results of an older search")
        XCTAssertTrue(session.update(made(.bodyColor), for: session.refinement))
        XCTAssertEqual(session.question?.topic, .bodyColor); XCTAssertFalse(session.isUpdating)
    }

    func testSomethingElseFirstShowsTheOtherChoices() throws {
        var session = Session(refinement: nil, results: made(.bodyColor))
        let first = try XCTUnwrap(session.question)
        XCTAssertFalse(session.answer(.somethingElse, to: .bodyColor)); XCTAssertFalse(session.isUpdating); XCTAssertTrue(session.answers.isEmpty)
        let more = try XCTUnwrap(session.question)
        XCTAssertEqual(more.topic, .bodyColor); XCTAssertNotEqual(more.id, first.id); XCTAssertFalse(session.isChanging, "still a new question, which can be skipped")
        XCTAssertEqual(Set(more.offered).union(first.offered), Set(RefinementTopic.bodyColor.choices.map(\.key))); XCTAssertTrue(Set(more.offered).isDisjoint(with: first.offered))
        XCTAssertTrue(session.answer(.somethingElse, to: .bodyColor), "none of those either")
        XCTAssertEqual(Set(session.answers[0].offered), Set(RefinementTopic.bodyColor.choices.map(\.key)))
    }

    func testTheQuestionsStopAndCanGoOn() {
        func ask(_ session: inout Session, _ topics: [RefinementTopic], _ response: (RefinementQuestion) -> RefinementAnswer) {
            for _ in topics {
                guard let question = session.question else { return }
                XCTAssertTrue(session.answer(response(question), to: question.topic))
                let next = RefinementTopic.allCases.first { next in !session.answers.contains { $0.topic == next.rawValue } }
                XCTAssertTrue(session.update(made(next), for: session.refinement))
            }
        }
        var session = Session(refinement: nil, results: made(.animal))
        ask(&session, RefinementTopic.allCases) { .option($0.offered[0]) }
        XCTAssertEqual(session.answers.count, Session.questionLimit); XCTAssertEqual(session.stop, .limitReached); XCTAssertNil(session.question); XCTAssertTrue(session.canContinue)
        session.resume()
        XCTAssertNotNil(session.question); XCTAssertNil(session.stop)
        ask(&session, RefinementTopic.allCases) { _ in .notSure }
        XCTAssertEqual(session.stop, .repeatedNotSure); XCTAssertEqual(session.answers.count, Session.questionLimit + Session.notSureLimit)
        session.resume(); session.dismiss()
        XCTAssertEqual(session.stop, .dismissed); XCTAssertNil(session.question); XCTAssertTrue(session.canContinue, "and can come back")
        session.resume(); XCTAssertNotNil(session.question)
        XCTAssertEqual(Session(refinement: nil, results: made(nil, stop: .notRecorded)).stop, .notRecorded)
        var ahead = Session(refinement: nil, results: made(.shape, stop: .distinctive))
        XCTAssertNil(ahead.question); XCTAssertTrue(ahead.canContinue); ahead.resume(); XCTAssertNotNil(ahead.question, "the diver can still ask for more")
        let named = Session(refinement: nil, results: made(nil, stop: .named))
        XCTAssertFalse(named.canContinue); XCTAssertFalse(named.hasSomethingToShow)
    }

    func testChangingRemovingAndClearingRebuildTheEvidence() async throws {
        let text = "yellow fish with stripes"
        var session = Session(refinement: nil, results: try await results(text, nil))
        let first = session.current.matches.map(\.species.id), firstScores = session.current.matches.map(\.score)
        func settle(_ session: inout Session) async throws { let wanted = session.refinement, next = try await results(text, wanted); XCTAssertTrue(session.update(next, for: wanted)) }
        for _ in 0..<2 {
            let question = try XCTUnwrap(session.question)
            XCTAssertTrue(session.answer(.option(question.offered[0]), to: question.topic)); try await settle(&session)
        }
        let topics = session.answers.compactMap(\.refinementTopic), both = session.current.matches.map(\.score)
        // Change the first answer and change it back: nothing is left behind.
        session.change(topics[0]); XCTAssertTrue(session.isChanging)
        let changed = try XCTUnwrap(session.question); XCTAssertEqual(changed.topic, topics[0])
        XCTAssertTrue(session.answer(.option(changed.offered[1]), to: topics[0])); try await settle(&session)
        XCTAssertEqual(session.answers.count, 2)
        session.change(topics[0]); XCTAssertTrue(session.answer(.option(changed.offered[0]), to: topics[0])); try await settle(&session)
        XCTAssertEqual(session.current.matches.map(\.score), both)
        // Remove one: the same as never having answered it.
        XCTAssertTrue(session.remove(topics[1])); try await settle(&session)
        var one = SearchRefinement(); one.guided = session.answers
        let direct = try await results(text, one)
        XCTAssertEqual(session.current.matches.map(\.species.id), direct.matches.map(\.species.id))
        XCTAssertFalse(session.clear(), "the first results are still here: no search needed")
        XCTAssertEqual(session.current.matches.map(\.species.id), first); XCTAssertEqual(session.current.matches.map(\.score), firstScores)
        XCTAssertNil(session.refinement); XCTAssertNotNil(session.question)
    }

    func testAMistakeInTheDescriptionCanBeCorrected() async throws {
        let text = "blue fish with a yellow tail"
        var session = Session(refinement: nil, results: try await results(text, nil))
        XCTAssertEqual(Set(session.correctable.map(\.topic)), [.bodyColor, .tailColor])
        session.correct(.tailColor)
        XCTAssertTrue(session.isChanging); XCTAssertEqual(session.question?.offered.count, RefinementTopic.palette.count)
        XCTAssertTrue(session.answer(.option("black"), to: .tailColor)); XCTAssertEqual(session.answers.first?.isCorrection, true)
        let wanted = session.refinement, next = try await results(text, wanted)
        XCTAssertTrue(session.update(next, for: wanted))
        XCTAssertEqual(session.correctable.map(\.topic), [.bodyColor]); XCTAssertEqual(session.current.assessment?.conflicts.filter { !$0.isSettled }.count, 0)
    }

    // MARK: The results screen's model

    private func model(_ text: String, service: (any MarineLifeIdentificationService)? = nil, store: InMemoryIdentificationSessionStore = InMemoryIdentificationSessionStore(), session: UUID? = nil) async throws -> IdentificationResultsViewModel {
        let catalog = TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment)
        let id: UUID
        if let session { id = session } else { id = try await store.createSession(for: .init(source: .description(text), context: .init(region: .global)), photo: nil) }
        let model = IdentificationResultsViewModel(sessionID: id, service: service ?? LocalMarineLifeIdentificationService(catalogRepository: catalog, searchEngine: ConfiguredDescriptionSearchEngine()), sessionStore: store, catalog: catalog)
        await model.loadIfNeeded()
        return model
    }
    private func matches(_ model: IdentificationResultsViewModel) -> [IdentificationMatch] { if case .loaded(let matches) = model.state { return matches }; return [] }

    func testAnswersUpdateTheResultsInPlaceAndSurviveLeaving() async throws {
        let store = InMemoryIdentificationSessionStore(), model = try await model("yellow fish with stripes", store: store)
        let before = matches(model), topic = try XCTUnwrap(model.guided?.question?.topic), key = try XCTUnwrap(model.guided?.question?.offered.first)
        XCTAssertFalse(before.isEmpty, "results are there before any answer"); XCTAssertTrue(before.allSatisfy { $0.refinement == nil })
        model.answer(.option(key), to: topic)
        XCTAssertEqual(matches(model).map(\.id), before.map(\.id), "nothing is hidden while they update")
        model.answer(.option(key), to: topic)
        await model.waitForUpdate()
        XCTAssertEqual(model.guided?.answers.count, 1)
        let after = matches(model)
        XCTAssertNotEqual(after.map(\.score), before.map(\.score))
        XCTAssertTrue(after.allSatisfy { $0.refinement?.guided.map(\.topic) == [topic.rawValue] && $0.observationDescription == "yellow fish with stripes" })
        XCTAssertFalse(model.isRefined, "the same search, not a new one"); XCTAssertEqual(model.currentRefinement.guided.count, 1)
        // The screen rebuilt after a detail page, from the store.
        for _ in 0..<50 { if try await store.result(for: model.sessionID)?.guided?.answers.count == 1 { break }; try await Task.sleep(for: .milliseconds(10)) }
        let again = try await self.model("", store: store, session: model.sessionID)
        XCTAssertEqual(matches(again).map(\.species.id), after.map(\.species.id)); XCTAssertEqual(again.guided?.answers, model.guided?.answers)
        model.clearAnswers()
        XCTAssertEqual(matches(model).map(\.species.id), before.map(\.species.id)); XCTAssertTrue(matches(model).allSatisfy { $0.refinement == nil })
        let other = try await self.model("yellow fish with stripes", store: store)
        XCTAssertEqual(other.guided?.answers.count, 0, "a new search has no old answers")
    }

    func testAnEmptySearchCanBeQuestionedIntoResults() async throws {
        let model = try await model("Fish.")
        guard case .empty = model.state else { return XCTFail("“fish” alone matches nothing") }
        XCTAssertTrue(model.canRefine); XCTAssertNotNil(model.guided?.question)
        for _ in 0..<Session.questionLimit {
            guard let question = model.guided?.question else { break }
            model.answer(.option(question.offered[0]), to: question.topic); await model.waitForUpdate()
        }
        XCTAssertFalse(matches(model).isEmpty)
        XCTAssertLessThan(matches(model).first?.score ?? 1, 0.75, "a few general answers aren't an identification")
    }

    /// Fails or waits when told to.
    private actor Unreliable: MarineLifeIdentificationService {
        let real: LocalMarineLifeIdentificationService
        var fails = false, delay = Duration.zero
        init(_ real: LocalMarineLifeIdentificationService) { self.real = real }
        func set(fails: Bool = false, delay: Duration = .zero) { self.fails = fails; self.delay = delay }
        func identify(request: IdentificationRequest, processedPhoto: ProcessedPhoto?) async throws -> [IdentificationMatch] { try await identifyOutcome(request: request, processedPhoto: processedPhoto).matches }
        func identifyOutcome(request: IdentificationRequest, processedPhoto: ProcessedPhoto?) async throws -> IdentificationOutcome {
            if fails { throw LocalIdentificationError.catalogUnavailable }
            try await Task.sleep(for: delay)
            return try await real.identifyOutcome(request: request, processedPhoto: processedPhoto)
        }
    }

    func testAFailedOrCancelledUpdateLeavesTheLastResults() async throws {
        let service = Unreliable(LocalMarineLifeIdentificationService(catalogRepository: TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment), searchEngine: ConfiguredDescriptionSearchEngine()))
        let model = try await model("yellow fish with stripes", service: service), before = matches(model).map(\.id), question = try XCTUnwrap(model.guided?.question)
        await service.set(fails: true)
        model.answer(.option(question.offered[0]), to: question.topic); await model.waitForUpdate()
        XCTAssertEqual(matches(model).map(\.id), before); XCTAssertEqual(model.guided?.answers.count, 0); XCTAssertNotNil(model.guidedError); XCTAssertEqual(model.guided?.question, question, "it can be tried again")
        await service.set(delay: .seconds(20))
        model.answer(.option(question.offered[0]), to: question.topic); XCTAssertEqual(model.guided?.isUpdating, true)
        model.cancel()
        XCTAssertEqual(model.guided?.isUpdating, false); XCTAssertEqual(model.guided?.answers.count, 0); XCTAssertEqual(matches(model).map(\.id), before)
    }

    func testAddingDetailsCarriesTheAnswersAndReplacesOnlyWhatChanged() async throws {
        let store = InMemoryIdentificationSessionStore(), model = try await model("yellow fish", store: store)
        for _ in 0..<2 { let question = try XCTUnwrap(model.guided?.question); model.answer(.option(question.offered[0]), to: question.topic); await model.waitForUpdate() }
        let answered = try XCTUnwrap(model.guided?.answers)
        var draft = model.currentRefinement
        draft.answers[.habitat] = .values(["reef"])
        let started = await model.startRefinedSearch(draft), id = try XCTUnwrap(started), request = try await store.request(for: id)
        XCTAssertEqual(request.context.refinement?.guided, answered.filter { $0.refinementTopic != .place }); XCTAssertEqual(request.source, .description("yellow fish"))
        let refined = try await self.model("", store: store, session: id)
        XCTAssertEqual(refined.guided?.answers.count, request.context.refinement?.guided.count); XCTAssertFalse(refined.guided?.question?.topic == .place)
        // Clearing the answers there keeps the added detail.
        refined.clearAnswers(); await refined.waitForUpdate()
        XCTAssertEqual(refined.currentRefinement.answers[.habitat], .values(["reef"])); XCTAssertTrue(refined.currentRefinement.guided.isEmpty)
    }

    func testAnswersStillWorkWithThePreviousEngine() async throws {
        let engine = ConfiguredDescriptionSearchEngine(selection: .productionBM25, bundle: TestResources.productionBundle)
        let result = try await engine.search(description: "blue striped fish on the reef", refinement: refinement(GuidedAnswer(.tailColor, .option("yellow"))), pack: global())
        XCTAssertNil(result.guidance, "it asks nothing"); XCTAssertFalse(result.candidates.isEmpty)
    }

    // MARK: Explanations and saving

    func testAChangedLeaderIsExplainedFromItsRecord() async throws {
        let text = "yellow fish with stripes"
        var session = Session(refinement: nil, results: try await results(text, nil)), notes: [String] = []
        for _ in 0..<5 {
            guard let question = session.question else { break }
            let old = session.current.matches.first?.species.id
            XCTAssertTrue(session.answer(.option(question.offered[0]), to: question.topic)); let wanted = session.refinement, next = try await results(text, wanted)
            XCTAssertTrue(session.update(next, for: wanted))
            guard let note = session.changeNote else { continue }
            notes.append(note)
            XCTAssertNotEqual(old, session.current.matches.first?.species.id); XCTAssertTrue(note.hasPrefix(session.current.matches[0].species.commonName))
            XCTAssertNil(note.range(of: "%|[0-9]\\.[0-9]|probab|certain", options: .regularExpression), note)
        }
        XCTAssertFalse(notes.isEmpty)
    }

    func testAnswersAreSavedExportedAndRestored() async throws {
        let first = try await results("yellow fish with stripes", nil).matches.first
        var match = try XCTUnwrap(first)
        match.observationDescription = "yellow fish with stripes"
        match.refinement = refinement(GuidedAnswer(.tailColor, .option("black")), GuidedAnswer(.markings, .notSure), GuidedAnswer(.bodyColor, .somethingElse, offered: ["black"], isCorrection: true))
        let saved = SavedIdentification(match: match)
        XCTAssertEqual(saved.observationDescription, "yellow fish with stripes")
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("saved.json")
        _ = try await JSONSavedIdentificationRepository(fileURL: file).save(saved)
        let relaunched = try await JSONSavedIdentificationRepository(fileURL: file).fetchAll()
        XCTAssertEqual(relaunched.first?.refinement, match.refinement)
        let export = DiveLogExport.wholeLog([], unassigned: relaunched), rows = DiveLogScreenTests.parseCSV(export.csv())
        XCTAssertEqual(rows[1][rows[0].firstIndex(of: "observation_details_added")!], "Tail colour: Black; Markings: Not sure; Body colour: Something else")
        XCTAssertEqual(rows[1][rows[0].firstIndex(of: "observation_description")!], "yellow fish with stripes")
        let restored = InMemorySavedIdentificationRepository()
        _ = try await restored.importBackup(try DiveLogBackup.read(try export.json()))
        let back = await restored.fetchAll()
        XCTAssertEqual(back.first?.refinement, match.refinement)
    }

    func testEarlierAndNewerFilesOpen() throws {
        let before = SearchRefinement(answers: [.markings: .values(["stripes"])]), text = String(decoding: try JSONEncoder().encode(before), as: UTF8.self)
        XCTAssertFalse(text.contains("guided"), "files without answers are written as before")
        XCTAssertEqual(try JSONDecoder().decode(SearchRefinement.self, from: Data(text.utf8)), before)
        // A question a newer version may ask: shown as saved, and not used.
        let data = try JSONEncoder().encode(refinement(GuidedAnswer(.tailColor, .option("black"))))
        let newer = Data(String(decoding: data, as: UTF8.self).replacingOccurrences(of: "tailColor", with: "eyeColor").utf8)
        let decoded = try JSONDecoder().decode(SearchRefinement.self, from: newer)
        XCTAssertEqual(decoded.guided.first?.text, "Black"); XCTAssertNil(decoded.guided.first?.refinementTopic)
        XCTAssertEqual(read("yellow fish", decoded).parsed.observations, read("yellow fish", nil).parsed.observations)
    }
}
