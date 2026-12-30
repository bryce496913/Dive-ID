import XCTest
@testable import DiveID

/// The ten questions about sea stars, sea anemones and hermit crabs, answered by a diver who saw
/// one of 24 species (`GuidedExpansion.v1`, written before the first run), and what happens when
/// answers clash, change, are taken back or are "Not sure".
///
/// DIVEID_GUIDED_EXPANSION_PRINT prints each conversation.
final class GuidedExpansionTests: XCTestCase {
    private typealias Guided = GuidedIdentificationEvaluationTests
    private static let new: Set<RefinementTopic> = [.armedKind, .armCount, .armShape, .surface, .tentacles, .tentacleTips, .guests, .homeShell, .clawSize, .hairy]
    private static func pack() async throws -> OfflineIdentificationPack { try await TestResources.catalogRepository(access: .experimentalDevelopment).loadPack(id: .global) }
    private func search(_ text: String, _ answers: [GuidedAnswer] = []) async throws -> (trace: EvidenceIdentificationEngine.Trace, guidance: RefinementGuidance) {
        try await EvidenceIdentificationEngine().guidedTrace(description: text, refinement: answers.isEmpty ? nil : SearchRefinement(guided: answers), pack: try await Self.pack())
    }
    private func leader(_ trace: EvidenceIdentificationEngine.Trace) -> String { trace.result.candidates.first?.profile.scientificName ?? "none" }

    func testEveryAnswerHelpsAndEveryQuestionSuitsTheAnimal() async throws {
        let fixture = try Guided.fixture("GuidedExpansion.v1"), pack = try await Self.pack(), prints = ProcessInfo.processInfo.environment["DIVEID_GUIDED_EXPANSION_PRINT"] != nil
        let index = try await SpeciesProfileIndexStore.shared.index(for: pack), byName = Dictionary(uniqueKeysWithValues: zip(pack.profiles.map(\.scientificName), index.profiles))
        var afterEach: [Int: [Int]] = [:], asked: [String: Int] = [:], better: [String: [Int]] = [:], unsuited: [String] = [], good = (right: 0, wrong: 0)
        for scenario in fixture.scenarios {
            let outcome = try await Guided.run(scenario, truth: fixture.species[scenario.species!]!, pack: pack).outcome, groups = byName[scenario.species!]!.groups
            let positions = [outcome.initialPosition] + outcome.turns.map(\.position)
            for step in 0...GuidedIdentificationSession.questionLimit { afterEach[step, default: []].append(positions[min(step, positions.count - 1)]) }
            for (turn, before) in zip(outcome.turns, positions) {
                asked[turn.topic, default: 0] += 1
                better[turn.topic, default: [0, 0, 0]][turn.answer == AppCopy.notSure || turn.position == before ? 1 : turn.position < before ? 0 : 2] += 1
                let topic = RefinementTopic(rawValue: turn.topic)!
                if let about = topic.isAbout, about.isDisjoint(with: groups) { unsuited.append("\(scenario.id) \(turn.topic)") }
                if [.finTips, .finColor, .tailColor, .tailLength, .discShape, .snout, .backFins, .whiskers].contains(topic) { unsuited.append("\(scenario.id) \(turn.topic)") }
            }
            XCTAssertEqual(Set(outcome.turns.map(\.topic)).count, outcome.turns.count, "\(scenario.id): asked twice")
            if outcome.finalConfidence >= ConfidenceReliabilityTests.good { if outcome.finalRank == 1 { good.right += 1 } else { good.wrong += 1 } }
            if prints {
                let turns = outcome.turns.map { "\($0.topic)=\($0.answer) → \($0.position)" }.joined(separator: "; ")
                print("GX \(scenario.id) \(scenario.species!) “\(scenario.description)” \(outcome.initialPosition); \(turns) | \(outcome.finalTop) \(String(format: "%.2f", outcome.finalConfidence)) \(outcome.stop)")
            }
        }
        for step in afterEach.keys.sorted() {
            let list = afterEach[step]!, within = { (n: Int) in list.filter { $0 > 0 && $0 <= n }.count }
            print("GUIDEDEXPANSION after \(step) answers: first \(within(1)), three \(within(3)), ten \(within(10)), median position \(list.sorted()[list.count / 2])")
        }
        print("GUIDEDEXPANSION topics asked \(asked.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value) (better, same, worse \(better[$0.key]!))" }.joined(separator: "; ")); good \(good)")
        XCTAssertEqual(unsuited, [], "about another animal")
        func ten(_ step: Int) -> Int { afterEach[step]!.filter { $0 > 0 && $0 <= 10 }.count }
        XCTAssertGreaterThan(ten(GuidedIdentificationSession.questionLimit), ten(0), "the questions help")
    }

    /// What was described isn't asked, whichever words said it.
    func testWhatWasSaidIsNotAsked() async throws {
        for (text, topics) in [("starfish with five long thin arms", [.armCount, .armShape]), ("smooth starfish", [.surface]), ("carpet anemone", [.tentacles]), ("anemone with clownfish in it", [.guests]),
                               ("anemone with bubble tips", [.tentacleTips]), ("hairy hermit crab with one big claw", [.hairy, .clawSize]), ("hermit crab", [.homeShell, .bodyPlan, .armedKind])] as [(String, [RefinementTopic])] {
            var answers: [GuidedAnswer] = []
            for _ in 0..<GuidedIdentificationSession.questionLimit {
                guard let question = try await search(text, answers).guidance.question else { break }
                XCTAssertFalse(topics.contains(question.topic), "\(text): asks \(question.topic)")
                answers.append(GuidedAnswer(question.topic, .option(question.offered[0]), offered: question.offered))
            }
        }
    }

    func testNotSureAndNothingISawCountForNothing() async throws {
        for (text, kinds) in [("orange starfish", [.armCount, .armShape, .surface]), ("green anemone", [.tentacles, .tentacleTips, .guests]), ("brown hermit crab", [.clawSize, .hairy])] as [(String, [RefinementTopic])] {
            let plain = try await search(text).trace
            for topic in kinds {
                let unsure = try await search(text, [GuidedAnswer(topic, .notSure)]).trace
                XCTAssertEqual(unsure.compared.map(\.total), plain.compared.map(\.total), "\(text): \(topic)")
            }
        }
        // Not having seen a fish in it doesn't mean that none lives there.
        let plain = try await search("green anemone").trace, none = try await search("green anemone", [GuidedAnswer(.guests, .option("none"))]).trace
        XCTAssertEqual(none.compared.map(\.total), plain.compared.map(\.total))
    }

    func testChangedAndRemovedAnswersLeaveNothingBehind() async throws {
        let five = GuidedAnswer(.armCount, .option("five")), many = GuidedAnswer(.armCount, .option("many")), spines = GuidedAnswer(.surface, .option("spines"))
        let wanted = try await search("red starfish", [many, spines]).trace
        _ = try await search("red starfish", [five, spines]); _ = try await search("red starfish", [five])
        let changed = try await search("red starfish", [many, spines]).trace
        XCTAssertEqual(changed.compared.map(\.index), wanted.compared.map(\.index)); XCTAssertEqual(changed.compared.map(\.total), wanted.compared.map(\.total))
        let plain = try await search("red starfish").trace, removed = try await search("red starfish", []).trace
        XCTAssertEqual(plain.compared.map(\.total), removed.compared.map(\.total))
        // The answer matters: five arms and many lead to different animals.
        let index = try await SpeciesProfileIndexStore.shared.index(for: try await Self.pack())
        for (answer, feature) in [(five, AnatomyFeature.fiveArms), (many, .manyArms)] {
            let top = try await search("red starfish", [answer]).trace.compared.prefix(3)
            XCTAssertTrue(top.allSatisfy { index.profiles[$0.index].features.contains(FeatureSet(feature)) }, "\(feature)")
        }
    }

    /// The description says one thing and the answer another: nothing is sure, and neither is dropped.
    func testAClashIsShownAndHoldsConfidence() async throws {
        let (trace, _) = try await search("smooth purple starfish with five arms", [GuidedAnswer(.armCount, .option("many"))])
        XCTAssertEqual(trace.parsed.conflicts.map(\.isSettled), [false])
        XCTAssertLessThan(trace.result.candidates.first?.score ?? 0, ConfidenceReliabilityTests.good, leader(trace))
        // Changing one's mind about the description is a correction: what was written no longer counts.
        let text = "hermit crab with hairy orange legs", fixed = try await search(text, [GuidedAnswer(.hairy, .option("no"), isCorrection: true)]).trace
        XCTAssertEqual(fixed.parsed.conflicts.map(\.isSettled), [true])
        XCTAssertFalse(fixed.parsed.observations.contains { $0.isPresent && $0.kind == .feature(.hairy) })
        let hairy = try await search(text).trace
        XCTAssertNotEqual(leader(hairy), leader(fixed))
    }

    /// Stopping early keeps what was answered and never invents confidence.
    func testAPartialConversationKeepsItsAnswers() async throws {
        let answers = [GuidedAnswer(.armedKind, .option("star")), GuidedAnswer(.armCount, .option("many"))]
        let (trace, guidance) = try await search("something with arms", answers), index = try await SpeciesProfileIndexStore.shared.index(for: try await Self.pack())
        XCTAssertTrue(trace.compared.prefix(3).allSatisfy { index.profiles[$0.index].groups.contains("starfish") })
        XCTAssertLessThan(trace.result.candidates.first?.score ?? 0, ConfidenceReliabilityTests.good)
        XCTAssertNotNil(guidance.question); XCTAssertFalse([.armedKind, .armCount, .homeShell].contains(guidance.question?.topic))
    }
}
