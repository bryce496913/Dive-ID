import Foundation
import XCTest
@testable import DiveID

/// Runs the same sessions with several ways of choosing questions and weighing answers.
///
/// Nothing here runs unless DIVEID_GUIDED_COMPARE names a report. DIVEID_GUIDED_SUITES picks from
/// `known` (the 80 sessions of CC-007), `development`, `fins`, `others`, `check`, `others-check`, `catalogue-development` and
/// `catalogue-check`; DIVEID_GUIDED_POLICIES picks from `policies`.
/// Check suites report totals only, so nobody can tune on a single case of theirs.
/// Data/Evaluation/GuidedProtocol.v2.json says what each suite is for.
final class GuidedPolicyComparisonTests: XCTestCase {
    typealias Evaluation = GuidedIdentificationEvaluationTests

    struct Suite { let name: String; let sessions: [(scenario: Evaluation.Scenario, truth: [String: [String]])]; let pack: OfflineIdentificationPack; let isFrozen: Bool }

    static let policies: [String: @Sendable () -> EvidenceIdentificationEngine] = [
        "CC-007A": { EvidenceIdentificationEngine(refining: .cc007A) },
        "CC-007B": { EvidenceIdentificationEngine() },
        "CC-007E": { var weights = EvidenceWeights.standard; weights.sharedNamesDescribe = false; return EvidenceIdentificationEngine(ranker: SpeciesEvidenceRanker(weights: weights), confidence: .cc007E) },
        // The current engine without the questions CC-007E added for sharks, rays and invertebrates.
        "old-questions": { var service = IdentificationRefinementService(); service.omitted = [.discShape, .tailLength, .tailMarks, .width, .rough, .backFins, .backFinTip, .tailEdge, .limbBands, .seeThrough, .shellKind, .skin]; return EvidenceIdentificationEngine(refining: service) },
        // One part at a time, each added to CC-007A.
        "coverage": { engine { $0.weighing.comparesWithLikely = true; $0.weighing.ignoresSilence = true } },
        "utility": { engine { $0.usesAgreement = true; $0.looksAhead = 0.5; $0.repetitionCost = 0.6; $0.knowsGroupShape = true } },
        "incomplete": { engine { $0.comparesAllWording = true; $0.weighing.ignoresSilence = true; $0.ignoresEmptyNo = true } },
        "contradictions": { engine { $0.weighing.mindsDoubtfulTails = true; $0.weighing.sparesAgreement = true; $0.weighing.most = 1.6; $0.weighing.least = -1.2 } },
    ]

    private static func engine(_ change: (inout IdentificationRefinementService) -> Void) -> EvidenceIdentificationEngine {
        var service = IdentificationRefinementService.cc007A
        change(&service)
        return EvidenceIdentificationEngine(refining: service)
    }

    /// A listed policy, or for trying values out "name:key=value;key=value" from CC-007B.
    static func engine(_ text: String) -> (@Sendable () -> EvidenceIdentificationEngine)? {
        if let known = policies[text] { return known }
        guard let colon = text.firstIndex(of: ":") else { return nil }
        var service = IdentificationRefinementService(), weights = EvidenceWeights.standard, rules = ConfidenceRules.standard
        for pair in text[text.index(after: colon)...].split(separator: ";") {
            let parts = pair.split(separator: "=")
            guard parts.count == 2, let value = Double(parts[1]) else { return nil }
            switch parts[0] {
            case "likely": service.weighing.comparesWithLikely = value > 0
            case "silence": service.weighing.ignoresSilence = value > 0
            case "most": service.weighing.most = value
            case "least": service.weighing.least = value
            case "wt": service.weighing.temperature = value
            case "agree": service.usesAgreement = value > 0
            case "no": service.ignoresEmptyNo = value > 0
            case "group": service.knowsGroupShape = value > 0
            case "deep": service.comparesAllWording = value > 0
            case "spares": service.weighing.sparesAgreement = value > 0
            case "tails": service.weighing.mindsDoubtfulTails = value > 0
            case "repeat": service.repetitionCost = value
            case "ahead": service.looksAhead = value
            case "min": service.minimumValue = value
            case "known": service.minimumKnown = value
            case "noFinColour": if value > 0 { service.omitted.insert(.finColor) }
            case "noFinTips": if value > 0 { service.omitted.insert(.finTips) }
            case "unsure": service.afterUnsure = value
            case "finKnown": service.minimumKnownFins = value
            case "n": service.considered = Int(value)
            case "t": service.temperature = value
            // One of these per run: kept totals don't know the weights they were made with.
            case "renown": weights.renown = value
            case "familiarity": weights.familiarity = value
            // Match strengths alone: "e=1" for the rules before CC-007F, then one at a time.
            case "e": if value > 0 { rules = .cc007E; weights.sharedNamesDescribe = false }
            case "shared": weights.sharedNamesDescribe = value > 0
            case "words": rules.ignoresNameWords = value > 0
            case "lead": rules.lead = value
            case "names": rules.ignoresNames = value > 0
            case "checked": rules.ignoresUnconfirmed = value > 0
            default: return nil
            }
        }
        let confidence = rules
        let chosen = service, ranker = SpeciesEvidenceRanker(weights: weights)
        return { EvidenceIdentificationEngine(ranker: ranker, refining: chosen, confidence: confidence) }
    }

    func testComparePolicies() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["DIVEID_GUIDED_COMPARE"] else { throw XCTSkip("Set DIVEID_GUIDED_COMPARE to compare question policies.") }
        func list(_ key: String, _ standard: String) -> [String] { (environment[key] ?? standard).split(separator: ",").map(String.init) }
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        var results: [[String: Any]] = []
        for suiteName in list("DIVEID_GUIDED_SUITES", "known,development") {
            for suite in try await Self.suites(suiteName, pack: pack) {
                for policy in list("DIVEID_GUIDED_POLICIES", "CC-007A") {
                    let engine = try XCTUnwrap(Self.engine(policy), "no policy \(policy)")
                    let outcomes = try await Self.outcomes(suite, engine)
                    let summary = Self.summary(outcomes)
                    FileHandle.standardError.write(Data("GUIDED \(suite.name) \(policy) \(Self.line(summary))\n".utf8))
                    // By kind of animal too, still as totals.
                    let groups = Dictionary(grouping: outcomes) { $0.scenario.tags.dropFirst().first ?? "" }.mapValues(Self.summary)
                    var result: [String: Any] = ["suite": suite.name, "policy": policy, "summary": summary]
                    if suite.name.hasPrefix("others") { result["groups"] = groups; for (name, value) in groups.sorted(by: { $0.key < $1.key }) { FileHandle.standardError.write(Data("  \(name) \(Self.line(value))\n".utf8)) } }
                    if !suite.isFrozen { result["sessions"] = outcomes.map(Self.json) }
                    results.append(result)
                }
            }
        }
        let report: [String: Any] = ["schemaVersion": 1, "pack": "\(pack.metadata.id.rawValue):\(pack.metadata.packVersion)", "evidence": pack.enrichment.version, "environment": IdentificationEngineEvaluationTests.environmentDescription,
            "questionLimit": GuidedIdentificationSession.questionLimit, "results": results,
            "note": "Synthetic sessions with a simulated diver. The catalogue suites answer from the app's own records, so they test the method and never the facts. None of this shows how real divers will fare."]
        try (JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) + Data([10])).write(to: URL(fileURLWithPath: path))
    }

    private static func outcomes(_ suite: Suite, _ engine: @escaping @Sendable () -> EvidenceIdentificationEngine) async throws -> [Evaluation.Outcome] {
        let pack = suite.pack
        _ = try await engine().guidedTrace(description: "brown fish with a long tail", refinement: nil, pack: pack)
        return try await withThrowingTaskGroup(of: Evaluation.Outcome.self) { group in
            var waiting = suite.sessions[...], outcomes: [Evaluation.Outcome] = []
            func start() { if let next = waiting.popFirst() { group.addTask { try await Evaluation.run(next.scenario, truth: next.truth, pack: pack, engine: engine()).outcome } } }
            for _ in 0..<(Int(ProcessInfo.processInfo.environment["DIVEID_GUIDED_TASKS"] ?? "") ?? 3) { start() }
            while let done = try await group.next() { outcomes.append(done); start() }
            return outcomes.sorted { $0.scenario.id < $1.scenario.id }
        }
    }

    // MARK: Suites

    static func suites(_ name: String, pack: OfflineIdentificationPack) async throws -> [Suite] {
        func written(_ fixture: String, isFrozen: Bool) throws -> [Suite] {
            let fixture = try Evaluation.fixture(fixture)
            return [Suite(name: name, sessions: fixture.scenarios.map { ($0, fixture.species[$0.species ?? ""] ?? [:]) }, pack: pack, isFrozen: isFrozen)]
        }
        switch name {
        case "known": return try written("GuidedScenarios.v1", isFrozen: false)
        case "development": return try written("GuidedDevelopment.v2", isFrozen: false)
        case "fins": return try written("GuidedFins.v1", isFrozen: false)
        case "others": return try written("GuidedOthers.v1", isFrozen: false)
        case "check": return try written("GuidedCheck.v2", isFrozen: true)
        case "others-check": return try written("GuidedOthersCheck.v1", isFrozen: true)
        case "catalogue-development", "catalogue-check", "catalogue-check-2": return catalogue(name, pack: pack)
        // Every ray and skate once in each, with different things forgotten and mistaken (CC-007F).
        case "catalogue-rays", "catalogue-rays-2", "catalogue-rays-3": return Array(catalogue(name, only: "ray", pack: pack).prefix(1))
        default: XCTFail("no suite \(name)"); return []
        }
    }

    /// 150 species picked by a hash of the suite's name, a short description from one or two things on
    /// record and answers from the rest. The simulated diver forgets as often as `memorability` says and
    /// is wrong one time in ten. In the second suite the app has only the species' records, while the
    /// diver still knows what the evidence beside them says: the right species is thinly recorded.
    static func catalogue(_ name: String, only group: String? = nil, pack: OfflineIdentificationPack) -> [Suite] {
        let index = SpeciesProfileIndex(pack: pack)
        func chance(_ parts: String...) -> Double { Double(StableDigest.fnv1a64Hex(Data(([name] + parts).joined(separator: "|").utf8)).suffix(6).reduce(0) { $0 * 16 + Int(String($1), radix: 16)! }) / Double(1 << 24) }
        let chosen = index.profiles.indices.map { ($0, chance("pick", index.profiles[$0].id.uuidString)) }.sorted { $0.1 < $1.1 }.map(\.0)
        var sessions: [(scenario: Evaluation.Scenario, truth: [String: [String]])] = [], used = Set<UUID>()
        for position in chosen where sessions.count < 150 && group.map(index.profiles[position].groups.contains) ?? true {
            let profile = index.profiles[position], id = profile.id.uuidString
            var truth: [String: [String]] = [:], wrong: [String: [String]] = [:], known: [String] = []
            for topic in RefinementTopic.allCases {
                let reading = TopicReading(topic, profile)
                guard reading.isSuited, reading.trust >= 0.5 else { continue }
                let right = topic.choices.indices.filter { reading.shares[$0] > 0.001 }
                truth[topic.rawValue] = right.sorted { reading.shares[$0] == reading.shares[$1] ? $0 < $1 : reading.shares[$0] > reading.shares[$1] }.map { topic.choices[$0].key }
                if chance("remember", id, topic.rawValue) < topic.memorability || topic == .animal { known.append(topic.rawValue) }
                let others = topic.choices.indices.filter { !right.contains($0) }
                if topic != .animal, !others.isEmpty, chance("mistake", id, topic.rawValue) < 0.1 { wrong[topic.rawValue] = [topic.choices[others[Int(chance("which", id, topic.rawValue) * Double(others.count))]].key] }
            }
            // A session needs something to describe and something left to ask.
            guard truth.count >= 5, let color = truth["bodyColor"]?.first ?? nil else { continue }
            let word = ["shark", "ray", "eel"].first(where: profile.groups.contains) ?? (truth["animal"] == ["other"] ? "creature" : "fish")
            let markings = truth["markings"].map { $0[0] == "patches" ? "blotches" : $0[0] }
            let description = "\(color) \(word)" + (chance("markings", id) < 0.5 ? markings.map { " with \($0)" } ?? "" : "")
            sessions.append((.init(id: "\(name)-\(String(format: "%03d", sessions.count + 1))", description: description, tags: [truth.count >= 14 ? "well recorded" : "thinly recorded"],
                                   species: pack.profiles[position].scientificName, wrong: wrong, knowsOnly: known), truth))
            used.insert(profile.id)
        }
        let hidden = OfflineIdentificationPack(metadata: pack.metadata, profiles: pack.profiles, enrichment: SpeciesEnrichment(version: pack.enrichment.version + "-hidden-" + name, forms: pack.enrichment.forms.filter { !used.contains($0.key) }))
        return [Suite(name: name, sessions: sessions, pack: pack, isFrozen: name.hasPrefix("catalogue-check")), Suite(name: name + "-hidden", sessions: sessions, pack: hidden, isFrozen: name.hasPrefix("catalogue-check"))]
    }

    // MARK: Figures

    /// Also counts what the older summary doesn't: positions below the ten shown, and what the questions were worth.
    static func summary(_ outcomes: [Evaluation.Outcome]) -> [String: Any] {
        let targeted = outcomes.filter { $0.scenario.species != nil && !$0.scenario.tags.contains("named") }, count = Double(max(1, targeted.count))
        func places(_ position: (Evaluation.Outcome) -> Int, _ rank: (Evaluation.Outcome) -> Int?) -> [String: Any] {
            func within(_ limit: Int) -> Int { targeted.filter { (rank($0) ?? .max) <= limit }.count }
            return ["top1": within(1), "top3": within(3), "top5": within(5), "top10": within(10), "within50": targeted.filter { position($0) > 0 && position($0) <= 50 }.count,
                    "meanReciprocalRank": three(targeted.reduce(0) { $0 + (position($1) > 0 ? 1 / Double(position($1)) : 0) } / count)]
        }
        func isHigh(_ confidence: Double, _ rank: Int?) -> Bool { confidence >= IdentificationEngineEvaluationTests.highConfidence && rank != 1 }
        /// Good and strong matches at the top, right and wrong. A wrong one counts also where the catalogue has no such animal.
        func matches(_ confidence: (Evaluation.Outcome) -> Double, _ rank: (Evaluation.Outcome) -> Int?) -> [String: Int] {
            outcomes.reduce(into: ["rightGood": 0, "rightStrong": 0, "wrongGood": 0, "wrongStrong": 0]) { found, outcome in
                let value = confidence(outcome)
                guard value >= IdentificationEngineEvaluationTests.highConfidence else { return }
                found[(rank(outcome) == 1 && outcome.scenario.species != nil ? "right" : "wrong") + (value >= 0.85 ? "Strong" : "Good"), default: 0] += 1
            }
        }
        let outside = outcomes.filter { $0.scenario.species == nil }, turns = targeted.flatMap { outcome in outcome.turns.enumerated().map { (outcome, $0.offset, $0.element) } }
        let moves = turns.map { outcome, step, turn in log2(Double(max(1, step == 0 ? outcome.initialPosition : outcome.turns[step - 1].position))) - log2(Double(max(1, turn.position))) }
        let answered = turns.filter { $0.2.answer != AppCopy.notSure }.count
        var reached: [String: Int] = [:]
        for outcome in targeted { for (name, limit) in [("first", 1), ("top3", 3), ("top10", 10)] {
            if let step = ([outcome.initialRank] + outcome.turns.map(\.rank)).firstIndex(where: { ($0 ?? .max) <= limit }) { reached["\(name)After\(step)", default: 0] += 1 }
        } }
        let times = outcomes.flatMap(\.questionMs).sorted()
        return ["sessions": outcomes.count, "withASpecies": targeted.count, "initial": places(\.initialPosition, \.initialRank), "refined": places(\.finalPosition, \.finalRank),
                "improved": targeted.filter { ($0.finalRank ?? 11) < ($0.initialRank ?? 11) }.count, "worsened": targeted.filter { ($0.finalRank ?? 11) > ($0.initialRank ?? 11) }.count,
                "startedOutsideTen": targeted.filter { $0.initialRank == nil }.count, "recovered": targeted.filter { $0.initialRank == nil && $0.finalRank != nil }.count,
                "wrongHighConfidenceInitial": targeted.filter { isHigh($0.initialConfidence, $0.initialRank) }.count, "wrongHighConfidenceRefined": targeted.filter { isHigh($0.finalConfidence, $0.finalRank) }.count,
                "matchesInitial": matches(\.initialConfidence, \.initialRank), "matchesRefined": matches(\.finalConfidence, \.finalRank),
                "abstained": outside.filter { $0.stop == RefinementStop.outsideCatalogue.rawValue && $0.finalRank == nil }.count, "outsideCatalogue": outside.count,
                "questions": three(Double(turns.count) / count), "answered": three(Double(answered) / count), "helpfulAnswers": three(Double(moves.filter { $0 > 0.1 }.count) / count), "harmfulAnswers": three(Double(moves.filter { $0 < -0.1 }.count) / count),
                "notSure": turns.count - answered, "askedWithLowCoverage": turns.filter { $0.2.known < 0.6 }.count, "bitsPerQuestion": three(moves.reduce(0, +) / Double(max(1, moves.count))),
                "stops": Dictionary(grouping: outcomes, by: \.stop).mapValues(\.count), "reached": reached,
                "milliseconds": ["median": three(times[times.count / 2]), "p95": three(times[times.count * 95 / 100]), "maximum": three(times.last ?? 0)]]
    }

    private static func three(_ value: Double) -> Double { (value * 1000).rounded() / 1000 }

    private static func line(_ summary: [String: Any]) -> String {
        func places(_ key: String) -> String { let values = summary[key] as! [String: Any]; return ["top1", "top3", "top5", "top10", "within50"].map { "\(values[$0]!)" }.joined(separator: "/") + " mrr \(values["meanReciprocalRank"]!)" }
        return "n\(summary["withASpecies"]!) \(places("initial")) → \(places("refined")) | up \(summary["improved"]!) down \(summary["worsened"]!) recovered \(summary["recovered"]!)/\(summary["startedOutsideTen"]!) wrongHigh \(summary["wrongHighConfidenceRefined"]!) matches \((summary["matchesRefined"] as! [String: Int]).sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: " ")) | q \(summary["questions"]!) help \(summary["helpfulAnswers"]!) harm \(summary["harmfulAnswers"]!) unsure \(summary["notSure"]!) | \(summary["stops"]!) \((summary["milliseconds"] as! [String: Double])["median"]!) ms"
    }

    private static func json(_ outcome: Evaluation.Outcome) -> [String: Any] {
        var value = Evaluation.json(outcome)
        value["known"] = outcome.turns.map { three($0.known) }
        value["leadersAtTheStart"] = outcome.initialLeaders
        value["leadersAtTheEnd"] = outcome.finalLeaders
        value["plausible"] = outcome.turns.map { three($0.plausible) }
        return value
    }
}
