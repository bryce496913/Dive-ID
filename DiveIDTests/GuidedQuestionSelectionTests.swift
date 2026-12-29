import XCTest
@testable import DiveID

/// How a question is chosen when records are incomplete, and what its answer then counts for.
/// Small made-up catalogues, so each rule is tested on its own; the last tests use the real one.
@MainActor
final class GuidedQuestionSelectionTests: XCTestCase {
    private typealias Service = IdentificationRefinementService
    private let service = Service()

    // MARK: A small catalogue

    private func species(_ name: String, body: String = "blue", tail: String? = nil, shapes: [String] = ["compressed"], markings: [String] = [], features: [String] = [], categories: [String] = ["fish"], sizes: Double = 20) -> LocalSpeciesProfile {
        LocalSpeciesProfile(id: UUID(), commonName: name, scientificName: "Testus \(name.lowercased())", aliases: [], categories: categories, colors: [body], markings: markings, bodyShapes: shapes, habitats: [], regions: ["global"], behaviors: [], keywords: [],
                            minimumSizeCentimeters: nil, maximumSizeCentimeters: sizes, minimumDepthMeters: nil, maximumDepthMeters: nil, summary: "", distinguishingFeatures: (tail.map { ["\($0) tail."] } ?? []) + features, typicalHabitat: "", geographicRange: "", cautions: [], imageAssetName: nil)
    }
    private func pack(_ records: [LocalSpeciesProfile]) -> OfflineIdentificationPack {
        OfflineIdentificationPack(metadata: OfflineIdentificationPackMetadata(id: .global, schemaVersion: 1, packVersion: 1, displayName: "Test", shortDescription: "", geographicScope: "", regionAliases: ["global"], speciesCount: records.count, speciesResourceName: "Test", imageSubdirectory: "Images", includedWithApp: false, lastDataReviewDate: nil), profiles: records)
    }
    private func assess(_ topic: RefinementTopic, _ records: [LocalSpeciesProfile], weights: [Double]? = nil, by service: Service? = nil) -> Service.Assessment {
        let sum = weights?.reduce(0, +) ?? 1
        return (service ?? self.service).assess(topic, records.indices.map { ($0, (weights?[$0] ?? 1 / Double(records.count)) / sum) }, SpeciesProfileIndex(pack: pack(records)))
    }
    private func isAsked(_ assessment: Service.Assessment) -> Bool { if case .question = assessment.outcome { return true }; return false }

    /// A misspelt choice would say nothing, and a test about it would prove nothing.
    private func check(_ answers: [GuidedAnswer]) {
        for answer in answers { if case .option(let key) = answer.response { XCTAssertNotNil(answer.refinementTopic?.choice(key), key) } }
    }

    /// Totals after the answers less those of the description, by common name.
    private func changes(_ text: String, _ answers: [GuidedAnswer], _ records: [LocalSpeciesProfile], weighing: AnswerWeighing = AnswerWeighing(), ignoresEmptyNo: Bool = true) async throws -> [String: Double] {
        check(answers)
        let index = SpeciesProfileIndex(pack: pack(records)), parser = MarineObservationParser(index: index), ranker = SpeciesEvidenceRanker()
        var refinement = SearchRefinement(); refinement.guided = answers
        let reading = RefinementReader.read(parser.parse(text), refinement, parser: parser, ignoresEmptyNo: ignoresEmptyNo)
        let balance = try await weighing.balance(reading, ranker: ranker, index: index, catalogue: UUID().uuidString, store: AnswerTotalsStore())
        let before = try ranker.totals(reading.before, index: index), after = try ranker.totals(reading.parsed, index: index)
        return Dictionary(uniqueKeysWithValues: records.indices.map { (records[$0].commonName, after[$0] - before[$0] + (balance.isEmpty ? 0 : balance[$0])) })
    }

    // MARK: Coverage

    func testCoverageCountsTheSpeciesThatFitAndNotTheCatalogue() {
        // Tail colours are on record for 2 of 20 species: hardly known, and known for the two that matter.
        let records = [species("A", tail: "Yellow"), species("B", tail: "White")] + (1...18).map { species("Silent\($0)") }
        let likely = assess(.tailColor, records, weights: [10, 10] + Array(repeating: 0.2, count: 18))
        XCTAssertTrue(isAsked(likely), likely.reason)
        XCTAssertEqual(likely.known, 20 / 23.6, accuracy: 0.001); XCTAssertEqual(likely.unknown, 1 - likely.known, accuracy: 1e-9)
        XCTAssertEqual(likely.speaking, 2); XCTAssertEqual(likely.candidates, 20)
        let even = assess(.tailColor, records)
        XCTAssertFalse(isAsked(even)); XCTAssertEqual(even.reason, "too few records say")
        // The other way round: known for those far behind says nothing about the leaders.
        XCTAssertFalse(isAsked(assess(.tailColor, records, weights: [0.2, 0.2] + Array(repeating: 2, count: 18))))
    }

    func testAQuestionIsWorthLessTheFewerRecordsAnswerIt() {
        let full = assess(.tailColor, (0..<10).map { species("S\($0)", tail: $0 % 2 == 0 ? "Yellow" : "White") })
        let half = assess(.tailColor, (0..<10).map { species("S\($0)", tail: $0 >= 5 ? nil : $0 % 2 == 0 ? "Yellow" : "White") })
        XCTAssertTrue(isAsked(full) && isAsked(half)); XCTAssertGreaterThan(full.value, half.value * 1.3)
    }

    func testAnswersExpectedAddUpAndLeaveOutTheSilent() {
        let found = assess(.tailColor, [species("A", tail: "Yellow"), species("B", tail: "Yellow"), species("C", tail: "White"), species("D")])
        XCTAssertEqual(found.answers.reduce(0) { $0 + $1.chance }, 1, accuracy: 1e-9)
        XCTAssertEqual(found.answers.first { $0.key == "yellow" }?.chance ?? 0, 2 / 3, accuracy: 0.001, "a silent record is not a vote")
    }

    func testRepeatingTheBodyColourIsWorthLess() {
        let same = [species("A", body: "blue", tail: "Blue"), species("B", body: "yellow", tail: "Yellow"), species("C", body: "blue", tail: "Blue"), species("D", body: "yellow", tail: "Yellow")]
        let other = [species("A", body: "blue", tail: "Yellow"), species("B", body: "blue", tail: "White"), species("C", body: "blue", tail: "Yellow"), species("D", body: "blue", tail: "White")]
        let repeated = assess(.tailColor, same), fresh = assess(.tailColor, other)
        XCTAssertGreaterThan(repeated.repetition, 0.9); XCTAssertLessThan(fresh.repetition, 0.1)
        XCTAssertLessThan(repeated.value, fresh.value * 0.6)
        let before = assess(.tailColor, same, by: .cc007A)
        XCTAssertEqual(before.repetition, 0, "CC-007A didn't look")
    }

    // MARK: What an answer counts for

    func testASilentRecordNeitherGainsNorLoses() async throws {
        let records = [species("Yellow", tail: "Yellow"), species("White", tail: "White"), species("Silent")]
        let after = try await changes("blue fish", [GuidedAnswer(.tailColor, .option("yellow"))], records)
        XCTAssertGreaterThan(try XCTUnwrap(after["Yellow"]), 0.2); XCTAssertLessThan(try XCTUnwrap(after["White"]), 0)
        XCTAssertEqual(try XCTUnwrap(after["Silent"]), 0, accuracy: 1e-9)
    }

    func testWhatEveryLikelySpeciesSharesLeavesASilentOneInPlace() async throws {
        // Every record that says anything says yellow, so yellow sets none of them apart.
        let records = (1...5).map { species("Yellow\($0)", tail: "Yellow") } + [species("Silent")]
        let answer = [GuidedAnswer(.tailColor, .option("yellow"))]
        let now = try await changes("blue fish", answer, records), before = try await changes("blue fish", answer, records, weighing: .asDescribed)
        XCTAssertEqual(try XCTUnwrap(now["Yellow1"]) - XCTUnwrap(now["Silent"]), 0, accuracy: 0.05)
        XCTAssertGreaterThan(try XCTUnwrap(before["Yellow1"]) - XCTUnwrap(before["Silent"]), 0.2, "CC-007A put it behind all of them")
    }

    func testOneAnswerIsLimitedSoAMistakeCanBeMadeGood() async throws {
        let records = [species("Yellow", tail: "Yellow"), species("White", tail: "White")] + (1...30).map { species("Other\($0)", tail: "White") }
        let limits = AnswerWeighing()
        for key in ["yellow", "white", "black"] {
            for (name, change) in try await changes("blue fish", [GuidedAnswer(.tailColor, .option(key))], records) {
                XCTAssertLessThanOrEqual(change, limits.most + 1e-9, name); XCTAssertGreaterThanOrEqual(change, limits.least - 1e-9, name)
            }
        }
        // Wrong about the tail, right about the stripes' colour and the size: ahead again.
        let mixed = [species("Right", tail: "White", markings: ["black stripes"], features: ["Black stripes."])]
            + (1...6).map { species("Wrong\($0)", tail: "Yellow", markings: ["red stripes"], features: ["Red stripes."], sizes: 150) }
        let answers = [GuidedAnswer(.tailColor, .option("yellow")), GuidedAnswer(.markings, .option("stripes")), GuidedAnswer(.stripeColor, .option("black")), GuidedAnswer(.size, .option("small"))]
        let behind = try await changes("blue fish", Array(answers.prefix(1)), mixed), ahead = try await changes("blue fish", answers, mixed)
        XCTAssertLessThan(try XCTUnwrap(behind["Right"]), try XCTUnwrap(behind["Wrong1"])); XCTAssertGreaterThan(try XCTUnwrap(ahead["Right"]), try XCTUnwrap(ahead["Wrong1"]))
    }

    /// D-CC-46: a tail recorded only as "truncate" is unknown to the search, and the record keeps it.
    func testATailRecordedOnlyAsTruncateIsSetAsideUntilVerified() async throws {
        let pack = try await global(), index = try await SpeciesProfileIndexStore.shared.index(for: pack)
        let setAside = index.profiles.indices.filter { index.profiles[$0].tailIsSetAside }
        XCTAssertGreaterThan(setAside.count, 100)
        let records = Dictionary(uniqueKeysWithValues: pack.profiles.map { ($0.id, $0) })
        for position in setAside {
            let profile = index.profiles[position], reading = TopicReading(.tailShape, profile)
            XCTAssertEqual(records[profile.id]?.tailShape, "truncate", "the record isn't changed")
            XCTAssertFalse(profile.knowsTailShape)
            XCTAssertTrue(profile.features.isDisjoint(with: FeatureSet([.forkedTail, .crescentTail, .roundedTail, .pointedTail, .squareTail])))
            XCTAssertEqual(reading.trust, 0)
        }
        // Confirmed by another source, or told apart by one: that shape is used, whichever it is.
        let truncate = index.profiles.filter { records[$0.id]?.tailShape == "truncate" }
        XCTAssertTrue(truncate.allSatisfy { $0.tailIsSetAside != $0.knowsTailShape })
        XCTAssertTrue(truncate.contains { $0.knowsTailShape && $0.features.contains(FeatureSet(.squareTail)) })
        XCTAssertTrue(truncate.contains { $0.knowsTailShape && !$0.features.contains(FeatureSet(.squareTail)) })
        // Among set-aside records only, the tail's shape is never asked.
        let found = service.assess(.tailShape, setAside.prefix(20).map { ($0, 0.05) }, index)
        XCTAssertFalse(isAsked(found)); XCTAssertEqual(found.known, 0)
        XCTAssertGreaterThan(found.setAside, 0)
        // No answer about the tail puts any of them down.
        var refinement = SearchRefinement()
        let parser = MarineObservationParser(index: index), ranker = SpeciesEvidenceRanker()
        for key in ["straight", "forked"] {
            refinement.guided = [GuidedAnswer(.tailShape, .option(key))]
            let reading = RefinementReader.read(parser.parse("blue fish"), refinement, parser: parser)
            let balance = try await AnswerWeighing().balance(reading, ranker: ranker, index: index, catalogue: UUID().uuidString)
            let before = try ranker.totals(reading.before, index: index), after = try ranker.totals(reading.parsed, index: index)
            // A name such as "Squaretail coralgrouper" says it too, and isn't the doubtful field.
            for position in setAside where !index.profiles[position].nameFeatures.contains(FeatureSet(.squareTail)) {
                let change = after[position] - before[position] + balance[position]
                XCTAssertGreaterThanOrEqual(change, -1e-9, key); XCTAssertLessThanOrEqual(change, 0.3 + 1e-9, key)
            }
        }
    }

    func testARecordThatGivesTheAnswerIsNotPutDownByIt() async throws {
        // "Long and slender" covers both, and the evidence alone holds only the second.
        let pack = try await global(), index = try await SpeciesProfileIndexStore.shared.index(for: pack), ranker = SpeciesEvidenceRanker(), parser = MarineObservationParser(index: index)
        let answer = GuidedAnswer(.shape, .option("long"))
        check([answer])
        let long = try XCTUnwrap(RefinementTopic.shape.choices.firstIndex { $0.key == "long" })
        var refinement = SearchRefinement(); refinement.guided = [answer]
        let reading = RefinementReader.read(parser.parse("yellow fish"), refinement, parser: parser)
        let before = try ranker.totals(reading.before, index: index), after = try ranker.totals(reading.parsed, index: index)
        let balance = try await AnswerWeighing().balance(reading, ranker: ranker, index: index, catalogue: UUID().uuidString)
        let agreeing = index.profiles.indices.filter { let record = TopicReading(.shape, index.profiles[$0]); return record.isRecorded && record.shares[long] >= AnswerWeighing.agreeingShare }
        XCTAssertGreaterThan(agreeing.count, 1000)
        var strict = AnswerWeighing(); strict.sparesAgreement = false
        let without = try await strict.balance(reading, ranker: ranker, index: index, catalogue: UUID().uuidString)
        XCTAssertTrue(agreeing.contains { after[$0] - before[$0] + without[$0] < -0.05 }, "compared with slender fishes, torpedo-shaped ones would fall for being long")
        for position in agreeing { XCTAssertGreaterThanOrEqual(after[position] - before[position] + balance[position], -1e-9, pack.profiles[position].scientificName) }
    }

    func testNoClearMarkingsAndNoLongSpinesAreKeptAndCountForNothing() async throws {
        let records = [species("Striped", markings: ["black stripes"]), species("Plain")]
        let after = try await changes("blue fish", [GuidedAnswer(.markings, .option("plain")), GuidedAnswer(.spines, .option("no"))], records)
        XCTAssertEqual(after["Striped"], 0); XCTAssertEqual(after["Plain"], 0)
        // Stripes in the description can still be taken back.
        let corrected = RefinementReader.read(MarineObservationParser().parse("blue fish with stripes"), { var value = SearchRefinement(); value.guided = [GuidedAnswer(.markings, .option("plain"), isCorrection: true)]; return value }(), parser: MarineObservationParser(), ignoresEmptyNo: true).parsed
        XCTAssertFalse(corrected.observations.contains { if case .pattern = $0.kind { return $0.isPresent }; return false })
    }

    // MARK: On the real catalogue

    private static var loaded: OfflineIdentificationPack?
    private func global() async throws -> OfflineIdentificationPack {
        if let pack = Self.loaded { return pack }
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        Self.loaded = pack
        return pack
    }
    private func search(_ text: String, _ answers: [GuidedAnswer] = [], _ service: Service? = nil) async throws -> (trace: EvidenceIdentificationEngine.Trace, guidance: RefinementGuidance) {
        check(answers)
        var refinement = SearchRefinement(); refinement.guided = answers
        return try await EvidenceIdentificationEngine(refining: service ?? Service()).guidedTrace(description: text, refinement: answers.isEmpty ? nil : refinement, pack: global())
    }
    private func position(_ name: String, _ trace: EvidenceIdentificationEngine.Trace) async throws -> Int {
        let pack = try await global()
        return try XCTUnwrap(trace.compared.firstIndex { pack.profiles[$0.index].scientificName == name }) + 1
    }

    func testWithoutAnswersNothingIsDifferent() async throws {
        for text in ["blue fish with a yellow tail", "angelfish", "Fish.", "weird fish that looked like a rock", "Zanclus cornutus", "brown shark on the sand"] {
            let now = try await search(text).trace, before = try await search(text, [], .cc007A).trace
            XCTAssertEqual(now.compared.map(\.index), before.compared.map(\.index), text); XCTAssertEqual(now.compared.map(\.total), before.compared.map(\.total), text)
            XCTAssertEqual(now.result.candidates.map(\.score), before.result.candidates.map(\.score), text)
        }
    }

    func testRecordsOfPlainFishesHaveStripesTooSoNoMarkingsRulesNothingOut() async throws {
        let answer = [GuidedAnswer(.markings, .option("plain"))]
        let plain = try await search("yellow fish").trace, now = try await search("yellow fish", answer).trace, before = try await search("yellow fish", answer, .cc007A).trace
        XCTAssertEqual(now.compared.map(\.total), plain.compared.map(\.total)); XCTAssertNotEqual(before.compared.map(\.total), plain.compared.map(\.total), "CC-007A counted it")
    }

    func testCorrectingTheDescriptionCountsAsIfWrittenThatWay() async throws {
        let corrected = try await search("blue fish with a yellow tail", [GuidedAnswer(.tailColor, .option("black"), isCorrection: true)]).trace
        let before = try await search("blue fish with a yellow tail", [GuidedAnswer(.tailColor, .option("black"), isCorrection: true)], .cc007A).trace
        XCTAssertEqual(corrected.compared.map(\.total), before.compared.map(\.total), "only answers to questions are weighed against rivals")
    }

    func testRemovedAndChangedAnswersLeaveNothingBehind() async throws {
        let colour = GuidedAnswer(.bodyColor, .option("yellow")), shape = GuidedAnswer(.shape, .option("tall")), tail = GuidedAnswer(.tailColor, .option("black"))
        let wanted = try await search("small fish", [colour, tail]).trace
        _ = try await search("small fish", [colour, shape, tail]); _ = try await search("small fish", [GuidedAnswer(.bodyColor, .option("blue")), tail])
        let again = try await search("small fish", [colour, tail]).trace
        XCTAssertEqual(again.compared.map(\.index), wanted.compared.map(\.index)); XCTAssertEqual(again.compared.map(\.total), wanted.compared.map(\.total))
        let unsure = try await search("small fish", [colour, GuidedAnswer(.size, .notSure), GuidedAnswer(.finColor, .notSure), tail]).trace
        XCTAssertEqual(unsure.compared.map(\.total), wanted.compared.map(\.total), "“Not sure” is not evidence")
    }

    func testNoSpeciesIsEverLeftOutAndALowOneCanComeBack() async throws {
        let count = try await global().profiles.count
        let first = try await search("small red fish").trace
        XCTAssertEqual(first.compared.count, count)
        let after = try await search("small red fish", [GuidedAnswer(.markings, .option("stripes")), GuidedAnswer(.stripeColor, .option("black")), GuidedAnswer(.stripeDirection, .option("vertical"))]).trace
        XCTAssertEqual(after.compared.count, count)
        let old = try await position("Centropyge loriculus", first), new = try await position("Centropyge loriculus", after)
        XCTAssertGreaterThan(old, 20, "not among the results at first"); XCTAssertLessThanOrEqual(new, 10)
    }

    func testAnAnswerSharedByTheLikelySpeciesNeverRaisesConfidenceByItself() async throws {
        let pack = try await global()
        let (trace, _) = try await search("red octopus with white spots", [GuidedAnswer(.size, .option("medium")), GuidedAnswer(.place, .option("sand"))])
        for item in trace.compared.prefix(20) {
            XCTAssertLessThanOrEqual(item.evidence, item.contributions.reduce(0) { $0 + $1.value } + 1e-9, pack.profiles[item.index].commonName)
        }
    }

    func testTheShapeANameGivesIsNotAsked() async throws {
        for text in ["stingray on the sand", "brown eel", "yellow seahorse"] {
            let asked = Set(try await search(text).guidance.ranked.map(\.topic))
            XCTAssertFalse(asked.contains(.shape), text)
        }
        let fish = Set(try await search("yellow fish").guidance.ranked.map(\.topic))
        XCTAssertTrue(fish.contains(.shape))
    }

    func testInvertebratesAreAskedWhatTellsThemApart() async throws {
        for (text, wanted) in [("a crab", Set<RefinementTopic>([.bodyColor, .markings, .claws, .limbColor])), ("octopus", [.bodyColor, .markings, .size]), ("lobster", [.bodyColor, .markings, .claws, .antennae]), ("snail with a shell", [.bodyColor, .markings, .size])] {
            let guidance = try await search(text).guidance, first = try XCTUnwrap(guidance.question, text)
            XCTAssertTrue(wanted.contains(first.topic), "“\(text)” asked \(first.topic)")
        }
    }

    func testEveryWeighedTopicSaysWhyItWasOrWasNotAsked() async throws {
        let guidance = try await search("striped fish on the reef").guidance
        XCTAssertGreaterThan(guidance.assessments.count, guidance.ranked.count)
        for item in guidance.assessments {
            XCTAssertFalse(item.reason.isEmpty, "\(item.topic)"); XCTAssertEqual(isAsked(item), item.reason == "useful")
            if isAsked(item) { XCTAssertGreaterThanOrEqual(item.value, service.minimumValue) }
        }
        XCTAssertEqual(guidance.question?.value, guidance.assessments.map(\.value).max(), "the best is asked")
        let report = try await IdentificationDiagnostics.explain("striped fish on the reef", refinement: { var value = SearchRefinement(); value.guided = [GuidedAnswer(.stripeColor, .option("black"))]; return value }(), pack: global())
        for part in ["records say", "answers expected:", "gain ", "asked, worth most", "After ", "answers against rivals"] { XCTAssertTrue(report.contains(part), part) }
    }

    func testUnknownAnswerScoringIsKeptForRepeatsAndCanBeCancelled() async throws {
        let index = try await SpeciesProfileIndexStore.shared.index(for: global()), store = AnswerTotalsStore(capacity: 2), ranker = SpeciesEvidenceRanker()
        let parsed = MarineObservationParser(index: index).parse("blue fish")
        let first = try await store.totals(parsed, catalogue: "a", ranker: ranker, index: index), again = try await store.totals(parsed, catalogue: "a", ranker: ranker, index: index)
        XCTAssertEqual(first, again); XCTAssertEqual(first, try ranker.totals(parsed, index: index))
        let task = Task { try await AnswerTotalsStore().totals(parsed, catalogue: "a", ranker: ranker, index: index) }
        task.cancel()
        do { _ = try await task.value; XCTFail("cancelled") } catch { XCTAssertTrue(error is CancellationError) }
    }
}
