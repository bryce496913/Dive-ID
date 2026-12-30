import Foundation
import XCTest
@testable import DiveID

/// Whole visits to the visual builder with a simulated diver, against the Global pack: choices,
/// first matches, then up to five follow-up questions. Data/Evaluation/VisualProtocol.v1.json
/// says what is measured.
///
/// `testDevelopment…` always runs. DIVEID_VISUAL_REPORT writes the full report with both
/// suites (check as totals only); DIVEID_VISUAL_PRINT prints each development case.
final class VisualIdentificationEvaluationTests: XCTestCase {
    struct Case: Decodable {
        let id: String, tags: [String], species: [String]
        var group: String?
        let visual: VisualDescription
        let truth: [String: [String]]
    }
    struct Fixture: Decodable { let suiteID, provenance: String; let cases: [Case] }
    struct Answer: Encodable { let question, answer: String; let rank: Int? }
    struct Outcome {
        let item: Case
        var initial: EvidenceIdentificationEngine.Trace, final: EvidenceIdentificationEngine.Trace
        var initialRank: Int?, finalRank: Int?
        var answers: [Answer] = []
        var stop = "", asksKnown: [String] = [], milliseconds: [Double] = []
    }

    static func fixture(_ name: String) throws -> Fixture { try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: TestResources.fixture(named: name))) }

    static func run(_ item: Case, pack: OfflineIdentificationPack, engine: EvidenceIdentificationEngine = .init()) async throws -> Outcome {
        let targets = Set(pack.profiles.filter { item.species.contains($0.scientificName) }.map(\.id))
        func search(_ refinement: SearchRefinement) async throws -> (EvidenceIdentificationEngine.Trace, GuidedIdentificationSession.Results, Double) {
            let start = ContinuousClock.now
            let (trace, guidance) = try await engine.guidedTrace(description: "", refinement: refinement, pack: pack)
            let elapsed = IdentificationEngineEvaluationTests.milliseconds(start.duration(to: .now))
            let matches = trace.result.candidates.enumerated().map { rank, candidate in
                var match = LocalMarineLifeIdentificationService.match(for: candidate, pack: pack, observationDescription: ""); match.rank = rank + 1; return match
            }
            return (trace, .init(matches: matches, assessment: trace.result.assessment, guidance: guidance), elapsed)
        }
        func rank(_ trace: EvidenceIdentificationEngine.Trace) -> Int? { trace.result.candidates.firstIndex { targets.contains($0.profile.id) }.map { $0 + 1 } }
        let start = SearchRefinement(visual: item.visual)
        let (first, results, ms) = try await search(start)
        var outcome = Outcome(item: item, initial: first, final: first, initialRank: rank(first), finalRank: rank(first))
        outcome.milliseconds.append(ms)
        var session = GuidedIdentificationSession(refinement: start, results: results)
        let known = Self.chosenTopics(item.visual)
        while let question = session.question {
            if known.contains(question.topic) { outcome.asksKnown.append(question.topic.rawValue) }
            let seen = item.truth[question.topic.rawValue]
            let answer: RefinementAnswer = seen.map { values in values.first(where: question.offered.contains).map { .option($0) } ?? (question.offersSomethingElse ? .somethingElse : .notSure) } ?? .notSure
            guard session.answer(answer, to: question.topic) else { continue }  // showed the other choices first
            let wanted = try XCTUnwrap(session.refinement)
            let (trace, next, ms) = try await search(wanted)
            XCTAssertTrue(session.update(next, for: wanted))
            outcome.final = trace; outcome.finalRank = rank(trace); outcome.milliseconds.append(ms)
            let words: String = { switch answer { case .option(let key): question.topic.choice(key)?.label ?? key; case .somethingElse: "Something else"; default: "Not sure" } }()
            outcome.answers.append(Answer(question: question.prompt, answer: words, rank: outcome.finalRank))
        }
        outcome.stop = "\(session.current.guidance.question == nil ? "nothing left to ask" : "five questions")"
        return outcome
    }

    // MARK: Scoring

    struct Totals: Encodable {
        var speciesCases = 0, first = [0, 0], firstThree = [0, 0], firstTen = [0, 0], reciprocal = [0.0, 0.0]
        var groupCases = 0, rightGroupFirst = [0, 0], rightGroupInTen = [0, 0]
        var openCases = 0, openShownAsGood = [0, 0]
        var wrongShownAsGood = [0, 0], nothingShown = [0, 0], questions = 0, askedWhatWasChosen = 0
    }

    static func isGood(_ trace: EvidenceIdentificationEngine.Trace) -> Bool { (trace.result.candidates.first?.score ?? 0) >= 0.65 }

    static func totals(_ outcomes: [Outcome], groups: [UUID: Set<String>]) -> Totals {
        var sum = Totals()
        for outcome in outcomes {
            sum.questions += outcome.answers.count; sum.askedWhatWasChosen += outcome.asksKnown.count
            for (index, value) in [(outcome.initial, outcome.initialRank), (outcome.final, outcome.finalRank)].enumerated() {
                let (trace, rank) = value, item = outcome.item, shown = trace.result.candidates.map(\.profile)
                if trace.result.candidates.isEmpty { sum.nothingShown[index] += 1 }
                if !item.species.isEmpty {
                    if index == 0 { sum.speciesCases += 1 }
                    if let rank { sum.reciprocal[index] += 1 / Double(rank); sum.firstTen[index] += rank <= 10 ? 1 : 0; sum.firstThree[index] += rank <= 3 ? 1 : 0; sum.first[index] += rank == 1 ? 1 : 0 }
                    if rank != 1, isGood(trace) { sum.wrongShownAsGood[index] += 1 }
                } else if let group = item.group {
                    if index == 0 { sum.groupCases += 1 }
                    let right = shown.map { groups[$0.id]?.contains(group) ?? false }
                    if right.first == true { sum.rightGroupFirst[index] += 1 } else if isGood(trace) { sum.wrongShownAsGood[index] += 1 }
                    if !right.isEmpty, right.filter({ $0 }).count * 2 > right.count { sum.rightGroupInTen[index] += 1 }
                } else {
                    if index == 0 { sum.openCases += 1 }
                    if isGood(trace) { sum.openShownAsGood[index] += 1 }
                }
            }
        }
        return sum
    }

    /// What a diver would say they had already answered, from the sections alone: written apart
    /// from the app's own reading, so that it can catch a fault in it.
    static func chosenTopics(_ visual: VisualDescription) -> Set<RefinementTopic> {
        var topics = Set<RefinementTopic>()
        if !visual.animals.isEmpty { topics.insert(.animal) }
        if visual.shape != nil { topics.insert(.shape) }
        for (part, topic) in [("body", RefinementTopic.bodyColor), ("tail", .tailColor), ("fins", .finColor), ("head", .headColor), ("legs", .limbColor)] where visual.colors[part] != nil { topics.insert(topic) }
        if !visual.markings.isEmpty || visual.isPlain { topics.insert(.markings) }
        if visual.markings.contains(where: { ["bars", "lines", "diagonal"].contains($0.pattern) }) { topics.insert(.stripeDirection) }
        if visual.size != nil || visual.length != nil { topics.insert(.size) }
        if !visual.habitats.isEmpty { topics.insert(.place) }
        if !VisualTraits.companyKeys.isDisjoint(with: visual.behaviors) { topics.insert(.company) }
        if !Set(visual.behaviors).subtracting(VisualTraits.companyKeys).isEmpty { topics.insert(.activity) }
        if !VisualTraits.tailKeys.isDisjoint(with: visual.features) { topics.insert(.tailShape) }
        if visual.depthBand != nil || visual.depth != nil { topics.insert(.depth) }
        return topics
    }

    struct Report: Encodable {
        struct Shown: Encodable { let name, scientificName: String; let confidence: Double }
        struct Line: Encodable { let id: String; let tags: [String]; let chosen, expected: [String]; let initialRank: Int?; let initial: [Shown]; let answers: [Answer]; let finalRank: Int?; let final: [Shown]; let stop: String }
        struct Suite: Encodable { let suiteID: String; let cases: Int; let totals: Totals; let typeTotals: [String: Totals]?; let results: [Line]? }
        var schemaVersion = 1
        let provenance: String, suites: [Suite]
    }

    static func shown(_ trace: EvidenceIdentificationEngine.Trace, limit: Int = 3) -> [Report.Shown] {
        trace.result.candidates.prefix(limit).map { .init(name: $0.profile.commonName, scientificName: $0.profile.scientificName, confidence: ($0.score * 100).rounded() / 100) }
    }

    private func outcomes(_ fixture: Fixture, _ pack: OfflineIdentificationPack) async throws -> [Outcome] {
        // The one setting the protocol lets the development cases decide; the app leaves it off.
        var refining = IdentificationRefinementService()
        refining.visualAddsWording = ProcessInfo.processInfo.environment["DIVEID_VISUAL_WORDING"] != nil
        let engine = EvidenceIdentificationEngine(refining: refining)
        var result: [Outcome] = []
        for item in fixture.cases { result.append(try await Self.run(item, pack: pack, engine: engine)) }
        return result
    }

    func testDevelopmentCasesFromChoicesToFinalMatches() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global), fixture = try Self.fixture("VisualDevelopment.v1"), environment = ProcessInfo.processInfo.environment
        let groups = Dictionary(uniqueKeysWithValues: try await SpeciesProfileIndexStore.shared.index(for: pack).profiles.map { ($0.id, $0.groups) })
        let results = try await outcomes(fixture, pack), totals = Self.totals(results, groups: groups)
        XCTAssertEqual(totals.askedWhatWasChosen, 0, "\(results.filter { !$0.asksKnown.isEmpty }.map { ($0.item.id, $0.asksKnown) })")
        XCTAssertEqual(totals.openShownAsGood, [0, 0], "nothing certain from little evidence")
        for item in fixture.cases { XCTAssertTrue(item.visual.choices.allSatisfy { $0.text.isEmpty == false }, item.id) }
        if environment["DIVEID_VISUAL_PRINT"] != nil {
            for outcome in results {
                let line = { (trace: EvidenceIdentificationEngine.Trace) in Self.shown(trace).map { "\($0.name) \($0.confidence)" }.joined(separator: ", ") }
                print("VIS \(outcome.item.id) \(outcome.initialRank.map(String.init) ?? "-")→\(outcome.finalRank.map(String.init) ?? "-") [\(outcome.item.species.first ?? outcome.item.group ?? "?")] \(line(outcome.initial))\n      " + outcome.answers.map { "\($0.question) \($0.answer) (\($0.rank.map(String.init) ?? "-"))" }.joined(separator: " | ") + "\n      \(line(outcome.final))")
            }
        }
        func text(_ totals: Totals) throws -> String { let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]; return String(decoding: try encoder.encode(totals), as: UTF8.self) }
        print("VISUAL development \(try text(totals))")
        guard let path = environment["DIVEID_VISUAL_REPORT"] else { return }
        let check = try Self.fixture("VisualCheck.v1"), checked = Self.totals(try await outcomes(check, pack), groups: groups)
        print("VISUAL check \(try text(checked))")
        let kinds = ["reef", "shark", "ray", "eel", "seahorse", "turtle", "crustacean", "mollusk", "octopus", "lookalike", "brief", "mistake", "vague"]
        let types = Dictionary(uniqueKeysWithValues: kinds.map { kind in (kind, Self.totals(results.filter { $0.item.tags.contains(kind) }, groups: groups)) })
        let lines = results.map { outcome in
            Report.Line(id: outcome.item.id, tags: outcome.item.tags, chosen: outcome.item.visual.summaryLines, expected: outcome.item.group.map { ["any " + $0] } ?? outcome.item.species, initialRank: outcome.initialRank,
                        initial: Self.shown(outcome.initial), answers: outcome.answers, finalRank: outcome.finalRank, final: Self.shown(outcome.final), stop: outcome.stop)
        }
        let report = Report(provenance: fixture.provenance, suites: [
            .init(suiteID: fixture.suiteID, cases: results.count, totals: totals, typeTotals: types, results: lines),
            .init(suiteID: check.suiteID, cases: check.cases.count, totals: checked, typeTotals: nil, results: nil)])
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try (encoder.encode(report) + Data("\n".utf8)).write(to: URL(fileURLWithPath: path))
    }

    /// CC-007E's sharks, rays and invertebrates. The check cases give totals only, whatever is printed.
    func testSharksRaysAndInvertebratesFromChoicesToFinalMatches() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global), fixture = try Self.fixture("VisualOthers.v1"), environment = ProcessInfo.processInfo.environment
        for item in fixture.cases + (try Self.fixture("VisualOthersCheck.v1").cases) { XCTAssertFalse(item.visual.observations.isEmpty, item.id) }
        let results = try await outcomes(fixture, pack), totals = Self.totals(results, groups: [:])
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        if environment["DIVEID_VISUAL_PRINT"] != nil {
            for outcome in results {
                print("OTHERS \(outcome.item.id) \(outcome.initialRank.map(String.init) ?? "-")→\(outcome.finalRank.map(String.init) ?? "-") [\(outcome.item.species.first ?? "?")] \(Self.shown(outcome.initial).map(\.name))\n      " + outcome.answers.map { "\($0.question) \($0.answer) (\($0.rank.map(String.init) ?? "-"))" }.joined(separator: " | ") + "\n      \(Self.shown(outcome.final).map(\.name))")
            }
        }
        print("OTHERS development \(totals)")
        guard let path = environment["DIVEID_VISUAL_OTHERS_REPORT"] else { return }
        let check = try Self.fixture("VisualOthersCheck.v1"), checked = Self.totals(try await outcomes(check, pack), groups: [:])
        print("OTHERS check \(checked)")
        let report = Report(provenance: fixture.provenance, suites: [
            .init(suiteID: fixture.suiteID, cases: results.count, totals: totals, typeTotals: nil, results: nil),
            .init(suiteID: check.suiteID, cases: check.cases.count, totals: checked, typeTotals: nil, results: nil)])
        try (encoder.encode(report) + Data("\n".utf8)).write(to: URL(fileURLWithPath: path))
    }

    /// CC-007I.1's sea stars, sea anemones and hermit crabs, by tapping alone.
    func testStarsAnemonesAndHermitCrabsFromChoicesToFinalMatches() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global), fixture = try Self.fixture("VisualExpansion.v1")
        let results = try await outcomes(fixture, pack), offered = Set(VisualTraits.animals.map(\.key))
        for outcome in results {
            XCTAssertFalse(outcome.item.visual.observations.isEmpty, outcome.item.id); XCTAssertTrue(offered.isSuperset(of: outcome.item.visual.animals))
            // Whatever is chosen, the matches are of the kind of animal that was tapped.
            let group = ["star": "starfish", "anemone": "sea anemone", "hermit": "hermit crab"][outcome.item.visual.animals[0]]!
            let index = try await SpeciesProfileIndexStore.shared.index(for: pack)
            for item in outcome.final.compared.prefix(3) { XCTAssertTrue(index.profiles[item.index].groups.contains(group), "\(outcome.item.id): \(pack.profiles[item.index].scientificName)") }
            if ProcessInfo.processInfo.environment["DIVEID_VISUAL_PRINT"] != nil {
                let before = outcome.initialRank ?? 0, after = outcome.finalRank ?? 0, asked = outcome.answers.map { $0.question + "=" + $0.answer }.joined(separator: "; ")
                let names = outcome.final.compared.prefix(3).map { pack.profiles[$0.index].scientificName }.joined(separator: ", ")
                print("VISUALEXPANSION \(outcome.item.id) \(outcome.item.species[0]) \(before) → \(after); first \(names); \(asked)")
            }
        }
        func within(_ n: Int, _ rank: (Outcome) -> Int?) -> Int { results.filter { (1...n).contains(rank($0) ?? 0) }.count }
        print("VISUALEXPANSION \(results.count) cases: first, three, ten from choices \([1, 3, 10].map { within($0, \.initialRank) }), after questions \([1, 3, 10].map { within($0, \.finalRank) })")
        XCTAssertGreaterThanOrEqual(within(10, \.finalRank), 12)
    }

    /// Prints how long a visit's steps take when DIVEID_VISUAL_PERF is set. Times depend on the
    /// machine, so none is asserted.
    func testHowLongAnUpdateTakes() async throws {
        let cases = try Self.fixture("VisualDevelopment.v1").cases
        // Always checked: working out what choices mean gives the same answer every time.
        for item in cases { XCTAssertEqual(item.visual.observations, item.visual.observations) }
        guard ProcessInfo.processInfo.environment["DIVEID_VISUAL_PERF"] != nil else { return }
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global), engine = EvidenceIdentificationEngine(), clock = ContinuousClock()
        func ms(_ start: ContinuousClock.Instant) -> Double { IdentificationEngineEvaluationTests.milliseconds(start.duration(to: clock.now)) }
        func line(_ name: String, _ values: [Double]) { let sorted = values.sorted(); print("VISUALPERF \(name) median \(sorted[sorted.count / 2]) ms, 95th \(sorted[sorted.count * 95 / 100]) ms, worst \(sorted.last!) ms, \(sorted.count) times") }
        func memory() -> String { (try? String(contentsOfFile: "/proc/self/status", encoding: .utf8))?.split(separator: "\n").first { $0.hasPrefix("VmRSS") }.map(String.init) ?? "unknown" }
        _ = try await engine.guidedTrace(description: "", refinement: SearchRefinement(visual: cases[0].visual), pack: pack)
        let before = memory()
        line("options, one build of every section", (0..<200).map { _ in let start = clock.now; for section in VisualDescription.Section.allCases { _ = VisualTraits.offered(section, for: ["fish"], without: []) }; return ms(start) })
        line("pictograms, one parse of all", (0..<50).map { _ in let start = clock.now; for item in VisualPictogram.all.values.flatMap(\.values) { for text in [item.base, item.line, item.bold, item.fill] { _ = VisualPictogram.elements(text) } }; return ms(start) })
        line("one tap to observations", cases.map { item in let start = clock.now; var visual = item.visual; visual.toggle("hovering", in: .behavior); _ = visual.observations; _ = visual.choices; return ms(start) })
        var searches: [Double] = []
        for _ in 0..<4 { for item in cases { let start = clock.now; _ = try await engine.guidedTrace(description: "", refinement: SearchRefinement(visual: item.visual), pack: pack); searches.append(ms(start)) } }
        line("closest species for the choices", searches)
        print("VISUALPERF memory before \(before), after \(searches.count) searches \(memory())")
    }
}
