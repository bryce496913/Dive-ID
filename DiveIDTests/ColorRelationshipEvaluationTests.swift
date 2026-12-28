import Foundation
import XCTest
@testable import DiveID

/// Which colour is where: each case is one sighting in words and as choices in the visual builder.
/// Checks what is read from the words, how the animals that fit are ranked, and whether the ways
/// of describing it agree. Data/Evaluation/ColorProtocol.v1.json says what is measured.
///
/// DIVEID_COLOR_REPORT writes the full report with both suites (check as totals only);
/// DIVEID_COLOR_PRINT prints each development case; DIVEID_COLOR_TRACE explains the case or
/// visual development case it names, for the species in DIVEID_COLOR_TRACE_SPECIES.
final class ColorRelationshipEvaluationTests: XCTestCase {
    struct Case: Decodable { let id: String, tags: [String], text: String; let visual: VisualDescription; let species, lower, readings: [String] }
    struct Fixture: Decodable { let suiteID, provenance: String; let cases: [Case] }
    static let methods = ["words", "choices", "both"]
    struct Totals: Codable, Equatable {
        var cases = 0, first = 0, firstThree = 0, firstFive = 0, firstTen = 0, inPool = 0, reciprocal = 0.0
        var orderCases = 0, ordered = 0, openCases = 0, openShownAsGood = 0, wrongShownAsGood = 0, wrongShownAsStrong = 0, nothingShown = 0
    }
    struct Outcome { let item: Case; var ranks: [Int?] = [], full: [Int?] = [], ordered: [Bool] = [], top: [[DescriptionSearchCandidate]] = []; var missed: [String] = [] }

    static func fixture(_ name: String) throws -> Fixture { try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: TestResources.fixture(named: name))) }
    static func pack() async throws -> OfflineIdentificationPack { try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global) }

    // MARK: Readings

    /// What a case lists as read, or with "-" as wrong: "tail:yellow", "fins!:black" (an edge),
    /// "back?:yellow" (doubtful), "body*:yellow" (all or most of it), "spots:white", "stripes".
    static func missed(_ readings: [String], in parsed: ParsedDescription) -> [String] {
        readings.filter { reading in
            let isDenied = reading.hasPrefix("-"), text = isDenied ? String(reading.dropFirst()) : reading
            let parts = text.split(separator: ":").map(String.init), wanted = parts.count > 1 ? ColorSet(names: parts[1].split(separator: ",").map(String.init)) : []
            var name = parts[0]
            func take(_ mark: String) -> Bool { guard name.hasSuffix(mark) else { return false }; name.removeLast(); return true }
            let isWhole = take("*"), isDoubtful = take("?"), isEdge = take("!")
            let found = parsed.observations.contains { item in
                guard item.isPresent else { return false }
                if isDoubtful, item.certainty >= 1 { return false }
                switch item.kind {
                case .color(let color, let region, let edge):
                    guard String(describing: region) == name, edge == isEdge, !wanted.isDisjoint(with: color.main) else { return false }
                    return !isWhole || item.extent != .unspecified
                case .pattern(let kind, let colors, _, let orientation, _):
                    guard String(describing: kind) == name || name == "bars" && kind == .stripes && orientation == .vertical else { return false }
                    let own = colors.reduce(into: ColorSet()) { $0.formUnion($1.main) }
                    return wanted.isEmpty || wanted.isSubset(of: own) || !own.isDisjoint(with: wanted) && wanted.colors.count == 2 && wanted.contains(ColorSet(.black)) && wanted.contains(ColorSet(.brown))
                default: return false
                }
            }
            return found == isDenied
        }
    }

    // MARK: Search

    static func refinement(_ item: Case) -> SearchRefinement { SearchRefinement(visual: item.visual) }

    static func run(_ item: Case, pack: OfflineIdentificationPack, engine: EvidenceIdentificationEngine = .init()) async throws -> Outcome {
        var outcome = Outcome(item: item)
        outcome.missed = missed(item.readings, in: MarineObservationParser(index: try await SpeciesProfileIndexStore.shared.index(for: pack)).parse(item.text))
        let names = Dictionary(uniqueKeysWithValues: pack.profiles.enumerated().map { ($1.scientificName, $0) })
        let fits = Set(item.species.compactMap { names[$0] }), lower = Set(item.lower.compactMap { names[$0] })
        for method in methods {
            let trace = try await engine.guidedTrace(description: method == "choices" ? "" : item.text, refinement: method == "words" ? nil : refinement(item), pack: pack).trace
            let order = trace.ranked.isEmpty ? trace.compared : trace.ranked
            let ids = Set(fits.map { pack.profiles[$0].id })
            outcome.ranks.append(trace.result.candidates.firstIndex { ids.contains($0.profile.id) }.map { $0 + 1 })
            let best = order.firstIndex { fits.contains($0.index) }, wrong = order.firstIndex { lower.contains($0.index) }
            outcome.full.append(best.map { $0 + 1 })
            outcome.ordered.append((best ?? .max) < (wrong ?? .max))
            outcome.top.append(Array(trace.result.candidates.prefix(3)))
        }
        return outcome
    }

    static func totals(_ outcomes: [Outcome], method: Int) -> Totals {
        var sum = Totals()
        for outcome in outcomes {
            let item = outcome.item, top = outcome.top[method].first?.score ?? 0
            if outcome.top[method].isEmpty { sum.nothingShown += 1 }
            if item.species.isEmpty {
                sum.openCases += 1; if top >= 0.65 { sum.openShownAsGood += 1 }
            } else {
                sum.cases += 1
                if let rank = outcome.ranks[method] { sum.first += rank == 1 ? 1 : 0; sum.firstThree += rank <= 3 ? 1 : 0; sum.firstFive += rank <= 5 ? 1 : 0; sum.firstTen += 1; sum.reciprocal += 1 / Double(rank) }
                if let full = outcome.full[method], full <= 50 { sum.inPool += 1 }
                if outcome.ranks[method] != 1 { sum.wrongShownAsGood += top >= 0.65 ? 1 : 0; sum.wrongShownAsStrong += top >= 0.85 ? 1 : 0 }
                if !item.lower.isEmpty { sum.orderCases += 1; sum.ordered += outcome.ordered[method] ? 1 : 0 }
            }
        }
        sum.reciprocal = (sum.reciprocal * 1000).rounded() / 1000
        return sum
    }

    struct Report: Encodable {
        struct Shown: Encodable { let name, scientificName: String; let confidence: Double }
        struct Line: Encodable { let id: String; let tags: [String]; let text: String; let chosen, fits, missedReadings: [String]; let ranks, places: [String: Int]; let ordered: [String: Bool]; let first: [String: [Shown]] }
        struct Suite: Encodable { let suiteID: String; let cases, casesWithReadings, readAsListed: Int; let totals: [String: Totals]; var kinds: [String: Totals]?; var results: [Line]? }
        var schemaVersion = 1
        let provenance: String, suites: [Suite]
    }

    private static func suite(_ fixture: Fixture, _ outcomes: [Outcome], detailed: Bool) -> Report.Suite {
        let read = outcomes.filter { !$0.item.readings.isEmpty }
        var suite = Report.Suite(suiteID: fixture.suiteID, cases: outcomes.count, casesWithReadings: read.count, readAsListed: read.filter(\.missed.isEmpty).count,
                                 totals: Dictionary(uniqueKeysWithValues: methods.enumerated().map { ($1, totals(outcomes, method: $0)) }))
        guard detailed else { return suite }
        let tags = Set(outcomes.flatMap(\.item.tags))
        suite.kinds = Dictionary(uniqueKeysWithValues: tags.map { tag in (tag, totals(outcomes.filter { $0.item.tags.contains(tag) }, method: 0)) })
        suite.results = outcomes.map { outcome in
            func byMethod<Value>(_ values: [Value?]) -> [String: Value] { zip(methods, values).reduce(into: [:]) { $0[$1.0] = $1.1 } }
            return .init(id: outcome.item.id, tags: outcome.item.tags, text: outcome.item.text, chosen: outcome.item.visual.summaryLines, fits: outcome.item.species, missedReadings: outcome.missed,
                         ranks: byMethod(outcome.ranks), places: byMethod(outcome.full), ordered: byMethod(outcome.ordered.map(Optional.some)),
                         first: byMethod(outcome.top.map { .some($0.map { .init(name: $0.profile.commonName, scientificName: $0.profile.scientificName, confidence: ($0.score * 100).rounded() / 100) }) }))
        }
        return suite
    }

    func testColourRelationsOnDevelopmentCases() async throws {
        let pack = try await Self.pack(), fixture = try Self.fixture("ColorDevelopment.v1"), environment = ProcessInfo.processInfo.environment
        func outcomes(_ fixture: Fixture) async throws -> [Outcome] {
            try await withThrowingTaskGroup(of: (Int, Outcome).self) { group in
                var waiting = Array(fixture.cases.enumerated())[...], results: [(Int, Outcome)] = []
                func start() { if let next = waiting.popFirst() { group.addTask { (next.offset, try await Self.run(next.element, pack: pack)) } } }
                for _ in 0..<3 { start() }
                while let done = try await group.next() { results.append(done); start() }
                return results.sorted { $0.0 < $1.0 }.map(\.1)
            }
        }
        let results = try await outcomes(fixture), suite = Self.suite(fixture, results, detailed: true)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        print("COLOUR development read \(suite.readAsListed) of \(suite.casesWithReadings) \(String(decoding: try encoder.encode(suite.totals), as: UTF8.self))")
        if environment["DIVEID_COLOR_PRINT"] != nil {
            for outcome in results {
                print("COL \(outcome.item.id) \(outcome.full.map { $0.map(String.init) ?? "-" }.joined(separator: "/")) \(outcome.item.text)\(outcome.missed.isEmpty ? "" : "  MISSED \(outcome.missed)")\n      "
                    + outcome.top.map { $0.map { "\($0.profile.scientificName) \(($0.score * 100).rounded() / 100)" }.joined(separator: ", ") }.joined(separator: "\n      "))
            }
        }
        guard let path = environment["DIVEID_COLOR_REPORT"] else { return }
        let check = try Self.fixture("ColorCheck.v1"), checked = Self.suite(check, try await outcomes(check), detailed: false)
        print("COLOUR check read \(checked.readAsListed) of \(checked.casesWithReadings) \(String(decoding: try encoder.encode(checked.totals), as: UTF8.self))")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try (encoder.encode(Report(provenance: fixture.provenance, suites: [suite, checked])) + Data("\n".utf8)).write(to: URL(fileURLWithPath: path))
    }

    /// Why each species is where it is, for one case.
    func testExplainOneCase() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard let id = environment["DIVEID_COLOR_TRACE"] else { throw XCTSkip("Set DIVEID_COLOR_TRACE to a case to explain it.") }
        let pack = try await Self.pack(), index = try await SpeciesProfileIndexStore.shared.index(for: pack)
        let visual = try VisualIdentificationEvaluationTests.fixture("VisualDevelopment.v1").cases.first { $0.id == id }
        let own = try Self.fixture("ColorDevelopment.v1").cases.first { $0.id == id }
        let wanted = (environment["DIVEID_COLOR_TRACE_SPECIES"] ?? "").split(separator: ",").map(String.init)
        func line(_ item: SpeciesEvidence, _ rank: Int) -> String {
            let look = index.profiles[item.index].appearances[item.appearance]
            return "\(rank). \(pack.profiles[item.index].commonName) (\(pack.profiles[item.index].scientificName)) total \(String(format: "%.2f", item.total)) = evidence \(String(format: "%.2f", item.evidence)), answers \(String(format: "%.2f", item.answerBalance)), familiarity \(String(format: "%.2f", item.familiarity)), wording \(String(format: "%.2f", item.wording)); form \(look.lifeStage?.rawValue ?? "usual"), body \(look.bodyColors.colors), listed \(look.colors.colors)\n"
                + item.contributions.map { "      \(String(format: "%+.2f", $0.value)) \($0.kind.rawValue): \($0.summary) [\($0.source?.rawValue ?? "-")]" }.joined(separator: "\n") + (item.unrecorded.isEmpty ? "" : "\n      not recorded: \(item.unrecorded.joined(separator: ", "))")
        }
        func show(_ trace: EvidenceIdentificationEngine.Trace, _ title: String) {
            let order = trace.ranked.isEmpty ? trace.compared : trace.ranked
            print("TRACE \(title)\nread: \(trace.parsed.observations.map { "\($0.phrase) \($0.certainty)" })")
            let shown = Array(order.prefix(Int(environment["DIVEID_COLOR_TRACE_TOP"] ?? "") ?? 5).enumerated()) + order.enumerated().filter { wanted.contains(pack.profiles[$0.element.index].scientificName) }
            for (rank, item) in shown { print(line(item, rank + 1)) }
        }
        if let visual {
            let outcome = try await VisualIdentificationEvaluationTests.run(visual, pack: pack)
            show(outcome.initial, "\(id) at first"); show(outcome.final, "\(id) after \(outcome.answers.map { "\($0.question) \($0.answer) → \($0.rank.map(String.init) ?? "-")" })")
        } else if let own {
            for (method, refinement) in [("words", nil), ("choices", Self.refinement(own))] as [(String, SearchRefinement?)] {
                show(try await EvidenceIdentificationEngine().guidedTrace(description: method == "words" ? own.text : "", refinement: refinement, pack: pack).trace, "\(id) \(method): \(own.text)")
            }
        } else { XCTFail("no case \(id)") }
    }
}
