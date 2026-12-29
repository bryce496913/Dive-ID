import Foundation
import XCTest
@testable import DiveID

/// Whole follow-up conversations with a simulated diver, against the Global pack. The diver
/// knows the animal from the fixture (field-guide knowledge, not the app's records), picks the
/// true choice when it is offered, "Something else" when it isn't, and "Not sure" about the rest.
///
/// `testEveryScenario…` always runs. Set DIVEID_GUIDED_REPORT to write the full report, and
/// DIVEID_GUIDED_PRINT to print each conversation.
final class GuidedIdentificationEvaluationTests: XCTestCase {
    struct Scenario: Decodable {
        let id, description: String
        let tags: [String]
        var species: String? = nil
        var wrong: [String: [String]]? = nil
        var knowsOnly: [String]? = nil
        var expectedStops: [String]? = nil
    }
    struct Fixture: Decodable { let suiteID, provenance: String; let species: [String: [String: [String]]]; let scenarios: [Scenario] }

    struct Turn { let topic, prompt, answer: String; let isWrong: Bool; let rank: Int?; let position: Int; let top: String; let confidence: Double; let shown: Int; let plausible, value, known: Double }
    struct Outcome {
        let scenario: Scenario
        var initialRank: Int?, initialTop: String, initialConfidence: Double, initialShown: Int
        var turns: [Turn] = []
        var stop = ""
        var questionMs: [Double] = []
        var taps = 0
        /// Every position, also below the ten shown; 0 before anything is compared.
        var initialPosition = 0, finalPosition = 0
        /// The first three matches shown.
        var initialLeaders: [String] = [], finalLeaders: [String] = []
        var finalRank: Int? { turns.last.map(\.rank) ?? initialRank }
        var finalConfidence: Double { turns.last?.confidence ?? initialConfidence }
        var finalTop: String { turns.last?.top ?? initialTop }
    }

    static func fixture(_ name: String = "GuidedScenarios.v1") throws -> Fixture { try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: TestResources.fixture(named: name))) }

    /// What the simulated diver says.
    static func reply(_ question: RefinementQuestion, _ scenario: Scenario, _ truth: [String: [String]]) -> (RefinementAnswer, isWrong: Bool) {
        if let wrong = scenario.wrong?[question.topic.rawValue]?.first, question.offered.contains(wrong) { return (.option(wrong), true) }
        if let known = scenario.knowsOnly, !known.contains(question.topic.rawValue) { return (.notSure, false) }
        guard var seen = truth[question.topic.rawValue] else { return (.notSure, false) }
        // The frozen fixture names each colour; the question asks about the bright ones together.
        if question.topic == .finTips { seen = seen.map { ["yellow", "blue"].contains($0) ? "bright" : $0 } }
        if let key = seen.first(where: question.offered.contains) { return (.option(key), false) }
        return (question.offersSomethingElse ? .somethingElse : .notSure, false)
    }

    static func run(_ scenario: Scenario, truth: [String: [String]], pack: OfflineIdentificationPack, limit: Int = GuidedIdentificationSession.questionLimit, engine: EvidenceIdentificationEngine = .init()) async throws -> (outcome: Outcome, session: GuidedIdentificationSession) {
        let target = pack.profiles.first { $0.scientificName == scenario.species }?.id
        func search(_ refinement: SearchRefinement?) async throws -> (GuidedIdentificationSession.Results, Double, Int) {
            let start = ContinuousClock.now
            let (trace, guidance) = try await engine.guidedTrace(description: scenario.description, refinement: refinement, pack: pack)
            let elapsed = IdentificationEngineEvaluationTests.milliseconds(start.duration(to: .now))
            let matches = trace.result.candidates.enumerated().map { rank, item in
                var match = LocalMarineLifeIdentificationService.match(for: item, pack: pack, observationDescription: scenario.description)
                match.rank = rank + 1
                return match
            }
            let position = target.flatMap { id in trace.compared.firstIndex { pack.profiles[$0.index].id == id } }.map { $0 + 1 } ?? 0
            return (.init(matches: matches, assessment: trace.result.assessment, guidance: guidance), elapsed, position)
        }
        func leaders(_ results: GuidedIdentificationSession.Results) -> [String] { results.matches.prefix(3).map(\.species.commonName) }
        func rank(_ matches: [IdentificationMatch]) -> Int? { matches.first { $0.species.id == target }?.rank }
        let (first, firstMs, firstPosition) = try await search(nil)
        var session = GuidedIdentificationSession(refinement: nil, results: first, limit: limit)
        var outcome = Outcome(scenario: scenario, initialRank: rank(first.matches), initialTop: first.matches.first?.species.commonName ?? "none", initialConfidence: first.matches.first?.score ?? 0, initialShown: first.matches.count)
        outcome.questionMs.append(firstMs); outcome.initialPosition = firstPosition; outcome.finalPosition = firstPosition
        outcome.initialLeaders = leaders(first); outcome.finalLeaders = leaders(first)
        var taps = 0
        while let question = session.question {
            let (answer, isWrong) = reply(question, scenario, truth), plausible = session.current.guidance.plausible
            let isAnswered = session.answer(answer, to: question.topic)
            // "Something else" can first show the topic's other choices: still one question.
            if !isAnswered { XCTAssertNotNil(question.more); XCTAssertEqual(session.question?.topic, question.topic); taps += 1; continue }
            taps += 1
            let wanted = session.refinement
            let (results, ms, position) = try await search(wanted)
            XCTAssertTrue(session.update(results, for: wanted))
            outcome.questionMs.append(ms); outcome.finalPosition = position; outcome.finalLeaders = leaders(results)
            outcome.turns.append(Turn(topic: question.topic.rawValue, prompt: question.prompt, answer: session.answers.last!.text, isWrong: isWrong, rank: rank(results.matches), position: position,
                top: results.matches.first?.species.commonName ?? "none", confidence: results.matches.first?.score ?? 0, shown: results.matches.count, plausible: plausible, value: question.value, known: question.known))
        }
        outcome.taps = taps
        outcome.stop = session.stop?.rawValue ?? ""
        return (outcome, session)
    }

    func testEveryScenarioAsksSensiblyAndNeverInventsConfidence() async throws {
        let fixture = try Self.fixture(), environment = ProcessInfo.processInfo.environment
        XCTAssertGreaterThanOrEqual(fixture.scenarios.count, 50)
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        _ = try await EvidenceIdentificationEngine().guidedTrace(description: "brown fish with a long tail", refinement: nil, pack: pack)
        // Scenarios are independent; a few at a time keeps the run short. Timings are taken alone.
        let isTiming = environment["DIVEID_GUIDED_REPORT"] != nil
        var outcomes: [Outcome] = []
        try await withThrowingTaskGroup(of: Outcome.self) { group in
            var waiting = fixture.scenarios[...]
            for _ in 0..<(isTiming ? 1 : 3) { if let next = waiting.popFirst() { group.addTask { try await Self.run(next, truth: fixture.species[next.species ?? ""] ?? [:], pack: pack).outcome } } }
            while let done = try await group.next() {
                outcomes.append(done)
                if let next = waiting.popFirst() { group.addTask { try await Self.run(next, truth: fixture.species[next.species ?? ""] ?? [:], pack: pack).outcome } }
            }
        }
        outcomes.sort { $0.scenario.id < $1.scenario.id }
        for outcome in outcomes {
            let topics = outcome.turns.map(\.topic), id = "\(outcome.scenario.id) \(outcome.scenario.description)"
            XCTAssertEqual(Set(topics).count, topics.count, "\(id): asked twice")
            XCTAssertLessThanOrEqual(topics.count, GuidedIdentificationSession.questionLimit, id)
            XCTAssertFalse(outcome.stop.isEmpty, id)
            if let expected = outcome.scenario.expectedStops { XCTAssertTrue(expected.contains(outcome.stop), "\(id): \(outcome.stop)") }
            if outcome.turns.allSatisfy({ $0.answer == AppCopy.notSure }) {
                XCTAssertEqual(outcome.finalConfidence, outcome.initialConfidence, "\(id): “Not sure” is not evidence"); XCTAssertEqual(outcome.finalTop, outcome.initialTop)
            }
            if environment["DIVEID_GUIDED_PRINT"] != nil { print(Self.text(outcome)) }
        }
        let summary = Self.summary(outcomes)
        print("GUIDED \(summary)")
        if let path = environment["DIVEID_GUIDED_REPORT"] {
            let report: [String: Any] = ["schemaVersion": 1, "suiteID": fixture.suiteID, "provenance": fixture.provenance, "pack": "\(pack.metadata.id.rawValue):\(pack.metadata.packVersion)",
                "environment": IdentificationEngineEvaluationTests.environmentDescription, "questionLimit": GuidedIdentificationSession.questionLimit, "summary": summary, "scenarios": outcomes.map(Self.json),
                "note": "Synthetic, oracle-assisted: the simulated diver never misremembers unless the scenario says so. This shows what the questions can do with good answers, not how real divers will fare."]
            try (JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) + Data([10])).write(to: URL(fileURLWithPath: path))
        }
    }

    /// What every question can read about every species, exactly as the app reads it. Set
    /// DIVEID_TOPIC_READINGS to write it for Tools/Identification/topic_coverage.py, and
    /// DIVEID_TOPIC_EVIDENCE to read another evidence file ("none" for the records alone).
    func testWhatEachQuestionKnowsAcrossTheCatalogue() async throws {
        let environment = ProcessInfo.processInfo.environment
        var pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        if let other = environment["DIVEID_TOPIC_EVIDENCE"] {
            let evidence = other == "none" ? .none : try XCTUnwrap(SpeciesEnrichment(data: Data(contentsOf: URL(fileURLWithPath: other))))
            pack = OfflineIdentificationPack(metadata: pack.metadata, profiles: pack.profiles, enrichment: evidence)
        }
        let index = SpeciesProfileIndex(pack: pack)
        var topics: [String: [Int]] = [:]
        for topic in RefinementTopic.allCases {
            // -1: makes no sense for the animal. 0: not recorded. Otherwise the choices its record allows, one bit each.
            topics[topic.rawValue] = index.profiles.map { profile in
                let reading = TopicReading(topic, profile)
                guard reading.isSuited else { return -1 }
                return reading.trust < 0.5 ? 0 : (0..<16).reduce(0) { reading.shares[$1] > 0.001 ? $0 | 1 << $1 : $0 }
            }
            // CC-007I: questions about sea stars, sea anemones and hermit crabs wait until the catalogue has them.
            if let kinds = topic.isAbout, !kinds.contains(where: { index.groupSizes[$0] != nil }) { continue }
            if environment["DIVEID_TOPIC_EVIDENCE"] == nil { XCTAssertTrue(topics[topic.rawValue]!.contains { $0 > 0 }, "\(topic) is recorded for no species") }
        }
        // A silent record is never a "no".
        for topic in [RefinementTopic.claws, .antennae, .whiskers, .head, .snout, .spines] {
            let no = 1 << (topic.choices.count - 1)
            XCTAssertFalse(topics[topic.rawValue]!.contains(no), "\(topic): not mentioned was read as none")
        }
        guard let path = environment["DIVEID_TOPIC_READINGS"] else { return }
        let report: [String: Any] = ["species": pack.profiles.map { $0.id.uuidString.lowercased() }, "topics": topics,
                                     "questions": Dictionary(uniqueKeysWithValues: RefinementTopic.allCases.map { ($0.rawValue, $0.question) }), "order": RefinementTopic.allCases.map(\.rawValue)]
        try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]).write(to: URL(fileURLWithPath: path))
    }

    static func text(_ outcome: Outcome) -> String {
        var lines = ["\(outcome.scenario.id) “\(outcome.scenario.description)” → \(outcome.scenario.species ?? "-") | start #\(outcome.initialRank.map(String.init) ?? "-") (of all \(outcome.initialPosition)) top \(outcome.initialTop) \(String(format: "%.2f", outcome.initialConfidence))"]
        lines += outcome.turns.map { "    \($0.prompt) \($0.answer)\($0.isWrong ? " (wrong)" : "") [\(String(format: "%.2f", $0.value)) bits, \(String(format: "%.0f", $0.plausible)) plausible] → #\($0.position) top \($0.top) \(String(format: "%.2f", $0.confidence)) (\($0.shown))" }
        lines.append("    stop \(outcome.stop), position \(outcome.initialPosition) → \(outcome.finalPosition)")
        return lines.joined(separator: "\n")
    }

    static func json(_ outcome: Outcome) -> [String: Any] {
        func optional(_ value: Int?) -> Any { value.map { $0 as Any } ?? NSNull() }
        func round(_ value: Double) -> Double { (value * 1000).rounded() / 1000 }
        return ["id": outcome.scenario.id, "description": outcome.scenario.description, "species": outcome.scenario.species ?? "", "tags": outcome.scenario.tags,
                "initial": ["rank": optional(outcome.initialRank), "positionAmongAll": outcome.initialPosition, "top": outcome.initialTop, "confidence": round(outcome.initialConfidence), "shown": outcome.initialShown],
                "questions": outcome.turns.map { ["topic": $0.topic, "question": $0.prompt, "answer": $0.answer, "wrong": $0.isWrong, "rank": optional($0.rank), "positionAmongAll": $0.position, "top": $0.top, "confidence": round($0.confidence), "shown": $0.shown, "expectedBits": round($0.value)] },
                "final": ["rank": optional(outcome.finalRank), "positionAmongAll": outcome.finalPosition, "top": outcome.finalTop, "confidence": round(outcome.finalConfidence)], "stop": outcome.stop]
    }

    static func summary(_ outcomes: [Outcome]) -> [String: Any] {
        let targeted = outcomes.filter { $0.scenario.species != nil && !$0.scenario.tags.contains("named") }
        func within(_ limit: Int, _ rank: (Outcome) -> Int?) -> Int { targeted.filter { (rank($0) ?? .max) <= limit }.count }
        func isHigh(_ confidence: Double, _ rank: Int?) -> Bool { confidence >= IdentificationEngineEvaluationTests.highConfidence && rank != 1 }
        let times = outcomes.flatMap(\.questionMs).sorted(), asked = targeted.map { Double($0.turns.count) }
        return ["scenarios": outcomes.count, "withASpecies": targeted.count,
                "initial": ["top1": within(1, \.initialRank), "top3": within(3, \.initialRank), "top5": within(5, \.initialRank), "top10": within(10, \.initialRank)],
                "refined": ["top1": within(1, \.finalRank), "top3": within(3, \.finalRank), "top5": within(5, \.finalRank), "top10": within(10, \.finalRank)],
                "improved": targeted.filter { ($0.finalRank ?? 11) < ($0.initialRank ?? 11) }.map(\.scenario.id), "worsened": targeted.filter { ($0.finalRank ?? 11) > ($0.initialRank ?? 11) }.map(\.scenario.id),
                "wrongHighConfidenceInitial": targeted.filter { isHigh($0.initialConfidence, $0.initialRank) }.map(\.scenario.id), "wrongHighConfidenceRefined": targeted.filter { isHigh($0.finalConfidence, $0.finalRank) }.map(\.scenario.id),
                "averageQuestions": IdentificationEngineEvaluationTests.round2(asked.reduce(0, +) / Double(max(1, asked.count))),
                "averageTaps": IdentificationEngineEvaluationTests.round2(targeted.map { Double($0.taps) }.reduce(0, +) / Double(max(1, targeted.count))),
                "stops": Dictionary(grouping: outcomes, by: \.stop).mapValues(\.count),
                "searchAndQuestionMs": ["median": IdentificationEngineEvaluationTests.round2(times[times.count / 2]), "p95": IdentificationEngineEvaluationTests.round2(times[times.count * 95 / 100]), "maximum": IdentificationEngineEvaluationTests.round2(times.last ?? 0)]]
    }
}
