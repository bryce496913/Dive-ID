import Foundation
import XCTest
@testable import DiveID

/// The nudibranchs and mantis shrimps of Data/GlobalMarine/Expansion2. They are staged and not in the
/// app: these tests put them beside the catalogue in memory, to see what it would do with them. The
/// scenarios (`MacroDevelopment.v1`) are synthetic and were written before any of this was built.
///
/// DIVEID_MACRO_REPORT names a report, DIVEID_MACRO_PRINT prints each scenario, and DIVEID_MACRO_SPEED
/// times searches with and without the staged species.
final class MacroEvaluationTests: XCTestCase {
    typealias Case = ExpansionEvaluationTests.Case
    typealias Outcome = ExpansionEvaluationTests.Outcome
    /// What a scenario says besides: the animal isn't among the staged ones, or isn't of this group.
    private struct Extra: Decodable { let id: String; var isOutside: Bool?; var notGroup: String? }
    private struct Extras: Decodable { let cases: [Extra] }
    private static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    /// The catalogue without set 2, and with it. Everything the catalogue already has stays as it is.
    static func packs() async throws -> (now: OfflineIdentificationPack, trial: OfflineIdentificationPack, staged: [LocalSpeciesProfile]) {
        let folder = root.appendingPathComponent("Data/GlobalMarine/Expansion2")
        guard FileManager.default.fileExists(atPath: folder.path) else { throw XCTSkip("the staged species are only in the repository") }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let staged = try decoder.decode([LocalSpeciesProfile].self, from: Data(contentsOf: folder.appendingPathComponent("Records.json")))
        let looks = try XCTUnwrap(SpeciesEnrichment(data: Data(contentsOf: folder.appendingPathComponent("Looks.json"))))
        let all = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        let ids = Set(staged.map(\.id)), old = all.profiles.filter { !ids.contains($0.id) }
        let now = old.count == all.profiles.count ? all : OfflineIdentificationPack(metadata: all.metadata, profiles: old, enrichment: all.enrichment.covering(old))
        let evidence = SpeciesEnrichment(version: now.enrichment.version + "+" + looks.version, forms: now.enrichment.forms.merging(looks.forms) { $1 }, languages: now.enrichment.languages)
        return (now, OfflineIdentificationPack(metadata: now.metadata, profiles: now.profiles + staged, enrichment: evidence), staged)
    }

    private func fixture() throws -> (ExpansionEvaluationTests.Fixture, [String: Extra]) {
        let data = try Data(contentsOf: TestResources.fixture(named: "MacroDevelopment.v1"))
        return (try JSONDecoder().decode(ExpansionEvaluationTests.Fixture.self, from: data), Dictionary(uniqueKeysWithValues: try JSONDecoder().decode(Extras.self, from: data).cases.map { ($0.id, $0) }))
    }

    private func search(_ text: String, _ pack: OfflineIdentificationPack, _ refinement: SearchRefinement? = nil) async throws -> (trace: EvidenceIdentificationEngine.Trace, guidance: RefinementGuidance) {
        try await EvidenceIdentificationEngine().guidedTrace(description: text, refinement: refinement, pack: pack)
    }

    // MARK: What always holds

    func testTheStagedSpeciesFitTheCatalogue() async throws {
        let (now, trial, staged) = try await Self.packs()
        XCTAssertGreaterThanOrEqual(staged.count, 50)
        XCTAssertEqual(trial.profiles.count, now.profiles.count + staged.count)
        XCTAssertEqual(Set(trial.profiles.map(\.id)).count, trial.profiles.count)
        XCTAssertEqual(Set(trial.profiles.map { $0.scientificName.lowercased() }).count, trial.profiles.count)
        XCTAssertTrue(staged.allSatisfy { $0.review?.status == .draft && $0.review?.verifiedBy == nil && $0.bundledImage == nil && $0.imageAssetName == nil })
        let index = SpeciesProfileIndex(pack: trial), byID = Dictionary(uniqueKeysWithValues: index.profiles.map { ($0.id, $0) })
        for profile in staged {
            let groups = try XCTUnwrap(byID[profile.id]).groups, isMantis = profile.taxonomy?.order == "Stomatopoda"
            XCTAssertEqual(groups.contains("mantis shrimp"), isMantis, profile.scientificName)
            XCTAssertEqual(groups.contains("nudibranch"), !isMantis, profile.scientificName)
            XCTAssertEqual(groups.contains("sea slug"), !isMantis, profile.scientificName)
            XCTAssertFalse(groups.contains("shrimp") || groups.contains("lobster"), "\(profile.scientificName) is no shrimp")
        }
    }

    /// Set 2 is prepared and not let in: the catalogue has neither group, and says so.
    func testWithoutTheSetNothingIsOfferedForThem() async throws {
        let (now, _, _) = try await Self.packs(), absent = VisualTraits.absentAnimals(from: now.profiles)
        XCTAssertTrue(absent.isSuperset(of: ["slug", "mantis"]))
        XCTAssertFalse(VisualTraits.offered(.animal, for: [], without: absent).contains { ["slug", "mantis"].contains($0.key) })
        for section in VisualDescription.Section.allCases {
            XCTAssertFalse(VisualTraits.offered(section, for: [], without: absent, showsAll: true).contains { $0.kinds.map { $0.isSubset(of: ["slug", "mantis"]) } ?? false }, section.rawValue)
        }
        for text in ["nudibranch", "blue sea slug with a yellow edge", "mantis shrimp"] {
            let found = try await search(text, now)
            XCTAssertEqual(found.trace.result.assessment?.level, .noSupportedMatch, text)
            XCTAssertTrue(found.trace.result.candidates.isEmpty, text)
        }
    }

    func testWithTheSetTheBuilderOffersThem() async throws {
        let (_, trial, _) = try await Self.packs(), absent = VisualTraits.absentAnimals(from: trial.profiles)
        XCTAssertTrue(absent.isDisjoint(with: ["slug", "mantis"]))
        let sizes = VisualTraits.offered(.size, for: ["slug"], without: absent).map(\.key)
        XCTAssertEqual(sizes, ["mm5", "mm10", "cm2", "cm5", "cm10", "cm20", "over20"])
        XCTAssertEqual(VisualTraits.offered(.features, for: ["mantis"], without: absent).filter { ["clubs", "spears", "stalkedEyes"].contains($0.key) }.count, 3)
        XCTAssertFalse(VisualTraits.offered(.features, for: ["fish"], without: absent).contains { $0.key == "cerata" })
        // Chosen and written, a colour means the same.
        var visual = VisualDescription()
        visual.toggle("slug", in: .animal); visual.toggleColor("orange", part: "horns"); visual.toggleColor("yellow", part: "edge"); visual.toggleColor("orange", part: "growthTips")
        let kinds = Set(visual.observations.map(\.kind)), written = Set(MarineObservationParser().parse("sea slug with orange horns, a yellow edge and orange tipped fingers").observations.map(\.kind))
        for region in [BodyRegion.rhinophores, .mantleEdge, .cerata] {
            func has(_ kinds: Set<DiverObservation.Kind>) -> Bool { kinds.contains { if case .color(_, region, let isEdge) = $0 { return isEdge == (region == .cerata) }; return false } }
            XCTAssertTrue(has(kinds), "chosen \(region)"); XCTAssertTrue(has(written), "written \(region)")
        }
    }

    // MARK: Words

    private func colors(_ text: String) -> [String] {
        MarineObservationParser().parse(text).observations.compactMap { if case .color(let color, let region, let isEdge) = $0.kind { return "\(region)\(isEdge ? "!" : ""):\(color.words)" }; return nil }.sorted()
    }
    private func features(_ text: String) -> Set<AnatomyFeature> {
        Set(MarineObservationParser().parse(text).observations.compactMap { if $0.isPresent, case .feature(let feature) = $0.kind { return feature }; return nil })
    }

    /// A colour stays where the diver saw it: orange horns are no orange body.
    func testAColourStaysOnItsPart() {
        XCTAssertEqual(colors("white nudibranch with orange horns"), ["body:white", "rhinophores:orange"])
        XCTAssertEqual(colors("blue sea slug with a yellow edge"), ["body:blue", "mantleEdge:yellow"])
        XCTAssertEqual(colors("pink nudibranch with purple gills"), ["body:pink", "gillPlume:purple"])
        XCTAssertEqual(colors("slug with purple rhinophores with white tips").filter { $0.contains("body") }, [])
        XCTAssertTrue(colors("nudibranch with orange tipped cerata").contains("cerata!:orange"))
        XCTAssertEqual(colors("green mantis shrimp with a red tail fan"), ["body:green", "tail:red"])
    }

    func testEverydayWordsForTheirParts() {
        for word in ["feathers on its back", "a feathery tuft on its back", "fluffy gills", "a plume"] { XCTAssertTrue(features("sea slug with \(word)").contains(.gillPlume), word) }
        for word in ["fingers on its back", "spikes on its back", "cerata", "lots of little tentacles"] { XCTAssertTrue(features("sea slug with \(word)").contains(.cerata), word) }
        for word in ["boxing gloves", "clubs", "hammers"] { XCTAssertTrue(features("mantis shrimp with \(word)").contains(.clubs), word) }
        for word in ["spears", "arms like a praying mantis"] { XCTAssertTrue(features("mantis shrimp with \(word)").contains(.spears), word) }
        XCTAssertTrue(features("sea slug with a frilly skirt").contains(.frill))
        // The same words for other animals keep their meaning.
        XCTAssertFalse(features("fish with spikes on its back").contains(.cerata))
        XCTAssertFalse(features("cowfish with horns").isDisjoint(with: [.horns]))
        XCTAssertFalse(colors("yellow fish with a black edge").contains { $0.hasPrefix("mantleEdge") })
        XCTAssertTrue(features("sea star with arms like fingers").isDisjoint(with: [.cerata]))
    }

    // MARK: Results

    func testBroadWordsNameTheGroupAndNoSpecies() async throws {
        let (_, trial, _) = try await Self.packs(), index = SpeciesProfileIndex(pack: trial), byID = Dictionary(uniqueKeysWithValues: index.profiles.map { ($0.id, $0) })
        for (text, group) in [("nudibranch", "sea slug"), ("sea slug", "sea slug"), ("colourful slug", "sea slug"), ("mantis shrimp", "mantis shrimp"), ("mantis shrimp looking out of a hole", "mantis shrimp"), ("mantis shrimp with bright eyes", "mantis shrimp")] {
            let found = try await search(text, trial), shown = found.trace.result.candidates
            XCTAssertLessThan(shown.first?.score ?? 0, ConfidenceReliabilityTests.good, text)
            XCTAssertTrue(shown.prefix(3).allSatisfy { byID[$0.profile.id]?.groups.contains(group) ?? false }, "\(text): \(shown.prefix(3).map(\.profile.commonName))")
            XCTAssertNotNil(found.guidance.question, text)
        }
    }

    /// Unseen isn't absent, and a question already answered isn't asked again.
    /// Five of them are banded and most live in burrows. One is also called "striped mantis shrimp", and that settles nothing.
    func testBandsAndABurrowSettleNoMantisShrimp() async throws {
        let (_, trial, _) = try await Self.packs()
        for text in ["striped mantis shrimp", "striped mantis shrimp in a burrow", "banded mantis shrimp in a hole in the sand"] {
            let found = try await search(text, trial)
            XCTAssertLessThan(found.trace.result.candidates.first?.score ?? 1, 0.65, "\(text) looks sure")
            XCTAssertGreaterThan(found.trace.result.candidates.filter { $0.profile.taxonomy?.family == "Lysiosquillidae" }.count, 1, text)
        }
        // Its own name still does.
        let named = try await search("zebra mantis shrimp", trial)
        XCTAssertEqual(named.trace.result.candidates.first?.profile.scientificName, "Lysiosquilla maculata")
        XCTAssertEqual(named.trace.result.assessment?.level, .strongCandidate)
    }

    func testNotSureCostsNothing() async throws {
        let (_, trial, _) = try await Self.packs(), before = try await search("blue nudibranch", trial).trace.result.candidates.map(\.profile.id)
        for topic in [RefinementTopic.hornColor, .backGrowth, .edgeColor, .slugShape, .smallSize] {
            let answers = SearchRefinement(guided: [GuidedAnswer(topic, .notSure, offered: topic.choices.map(\.key))]), after = try await search("blue nudibranch", trial, answers)
            XCTAssertEqual(after.trace.result.candidates.map(\.profile.id), before, topic.rawValue)
            XCTAssertNotEqual(after.guidance.question?.topic, topic)
        }
        let known = try await search("blue nudibranch with orange horns, a white edge and a feathery tuft on its back, 3 cm long", trial)
        XCTAssertTrue(Set(known.guidance.ranked.map(\.topic)).isDisjoint(with: [.hornColor, .edgeColor, .backGrowth, .smallSize, .size, .bodyColor]))
    }

    /// Descriptions of animals the catalogue has had all along keep their answers.
    func testOldAnswersStay() async throws {
        let (now, trial, _) = try await Self.packs()
        for text in ["orange fish with three white bands in an anemone", "blue fish with a yellow tail", "big spotted ray with a long tail", "lobster with long antennae", "cleaner shrimp with a red back and white stripe", "brown octopus", "hermit crab with blue legs", "blue starfish", "sea cucumber with orange bumps", "cuttlefish with a frilly edge"] {
            let before = try await search(text, now).trace.result.candidates.first, after = try await search(text, trial).trace.result.candidates.first
            XCTAssertEqual(before?.profile.scientificName, after?.profile.scientificName, text)
        }
    }

    func testHowLongASearchTakes() async throws {
        guard ProcessInfo.processInfo.environment["DIVEID_MACRO_SPEED"] != nil else { throw XCTSkip("set DIVEID_MACRO_SPEED") }
        let (now, trial, _) = try await Self.packs(), clock = ContinuousClock(), ms = IdentificationEngineEvaluationTests.milliseconds
        let texts = ["orange fish with white bands", "blue starfish with five long arms", "small brown fish with spots on the tail", "hermit crab with blue legs", "big grey shark", "white nudibranch with orange horns", "green mantis shrimp in a hole", "yellow and black striped fish in a school"]
        for (name, pack) in [("catalogue", now), ("trial", trial), ("catalogue", now), ("trial", trial)] {
            let build = clock.now; _ = SpeciesProfileIndex(pack: pack)
            let built = ms(build.duration(to: .now)), cold = clock.now
            _ = try await search(texts[0], pack)
            let first = ms(cold.duration(to: .now))
            var times: [Double] = []
            for _ in 0..<12 { for text in texts { let start = clock.now; _ = try await search(text, pack); times.append(ms(start.duration(to: .now))) } }
            times.sort()
            let filter = clock.now
            for _ in 0..<200 { for section in VisualDescription.Section.allCases { _ = VisualTraits.offered(section, for: ["slug"], without: []) } }
            print("SPEED \(name): \(pack.profiles.count) species, profiles \(Int(built)) ms, first search \(Int(first)) ms, search and question median \(String(format: "%.1f", times[times.count / 2])) ms, 95% \(String(format: "%.1f", times[times.count * 95 / 100])) ms, builder choices \(String(format: "%.3f", ms(filter.duration(to: .now)) / 200)) ms")
        }
    }

    // MARK: The scenarios

    /// Most nudibranchs a diver meets aren't in any catalogue this size. So each named scenario is also searched with
    /// its own species taken out: whatever comes first is then wrong, and must not look sure.
    static func withoutTheirSpecies(_ trial: OfflineIdentificationPack, _ cases: [Case]) async throws -> (numbers: [String: Any], sure: [String]) {
        let names = Set(trial.profiles.map(\.scientificName)), described = cases.filter { $0.kind != "name" && $0.answers == nil && !names.isDisjoint(with: $0.expected ?? []) }
        let folds = Dictionary(grouping: described) { item in item.expected![0].utf8.reduce(0) { ($0 &* 31 &+ Int($1)) % 9973 } % 6 }
        var sure: [String] = []
        for (_, part) in folds.sorted(by: { $0.key < $1.key }) {
            let out = Set(part.flatMap { $0.expected ?? [] }), left = trial.profiles.filter { !out.contains($0.scientificName) }
            let pack = OfflineIdentificationPack(metadata: trial.metadata, profiles: left, enrichment: trial.enrichment.covering(left))
            for o in try await ExpansionEvaluationTests.outcomes(pack, part) where o.score >= ConfidenceReliabilityTests.good { sure.append("\(o.item.id) “\(o.item.description)” → \(o.top) \(String(format: "%.2f", o.score))") }
        }
        return (["scenarios": described.count, "wrongAndSure": sure.count, "which": sure], sure)
    }

    func testAMissingSpeciesRarelyLooksLikeAnother() async throws {
        let (_, trial, _) = try await Self.packs(), (numbers, sure) = try await Self.withoutTheirSpecies(trial, try fixture().0.cases)
        print("MISSING \(numbers["scenarios"]!) scenarios without their species, \(sure.count) look sure:\n" + sure.joined(separator: "\n"))
        XCTAssertLessThanOrEqual(Double(sure.count), 0.15 * Double(numbers["scenarios"] as! Int))
    }

    func testTheScenarios() async throws {
        let (fixture, extras) = try fixture(), environment = ProcessInfo.processInfo.environment, good = ConfidenceReliabilityTests.good
        XCTAssertGreaterThanOrEqual(fixture.cases.count, 150)
        let (now, trial, _) = try await Self.packs(), index = SpeciesProfileIndex(pack: trial), groups = Dictionary(uniqueKeysWithValues: zip(trial.profiles, index.profiles).map { ($0.scientificName, $1.groups) })
        let after = try await ExpansionEvaluationTests.outcomes(trial, fixture.cases)
        func isWrongGroup(_ o: Outcome) -> Bool { extras[o.item.id]?.notGroup.map { groups[o.top]?.contains($0) == true && o.score >= good } ?? false }
        func isOutsideAndSure(_ o: Outcome) -> Bool { extras[o.item.id]?.isOutside == true && o.score >= good }
        if environment["DIVEID_MACRO_PRINT"] != nil {
            for o in after { print("X \(o.item.id) \(o.item.kind) [\(o.item.about)] “\(o.item.description)” want \((o.item.expected ?? [o.item.expectedGroup ?? "nothing sure"]).joined(separator: "/"))\(o.notStaged ? " (not staged)" : "") rank \(o.rank.map(String.init) ?? "-") \(String(format: "%.2f", o.score)) \(o.level) | \(o.leaders.joined(separator: ", "))\(o.topics.isEmpty ? "" : " | \(o.topics.joined(separator: " ")) → \(o.afterRank.map(String.init) ?? "-") \(String(format: "%.2f", o.afterScore))")") }
        }
        let totals = ExpansionEvaluationTests.totals(after)
        print("MACRO \(totals) wrongGroupAndSure \(after.filter(isWrongGroup).map(\.item.id)) outsideAndSure \(after.filter(isOutsideAndSure).map(\.item.id))")
        XCTAssertTrue(after.filter(isWrongGroup).isEmpty)
        if let path = environment["DIVEID_MACRO_REPORT"] {
            let before = try await ExpansionEvaluationTests.outcomes(now, fixture.cases)
            // Without the animal's name in the description, so only what it looked like is left to go by.
            let looks = after.filter { $0.item.kind != "name" && $0.item.expected != nil }
            let missing = try await Self.withoutTheirSpecies(trial, fixture.cases)
            let report: [String: Any] = ["schemaVersion": 1, "speciesTakenOut": missing.numbers, "suiteID": fixture.suiteID, "provenance": fixture.provenance, "catalogue": now.profiles.count, "withStaged": trial.profiles.count,
                "catalogueNow": ExpansionEvaluationTests.totals(before), "catalogueWithStaged": totals, "appearanceOnly": ExpansionEvaluationTests.totals(looks),
                "outside": after.filter { extras[$0.item.id]?.isOutside == true }.count, "outsideAndSure": after.filter(isOutsideAndSure).map(\.item.id), "wrongGroupAndSure": after.filter(isWrongGroup).map(\.item.id),
                "byGroup": Dictionary(grouping: after, by: \.item.about).mapValues(ExpansionEvaluationTests.totals), "byKind": Dictionary(grouping: after, by: \.item.kind).mapValues(ExpansionEvaluationTests.totals)]
            try (JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) + Data([10])).write(to: URL(fileURLWithPath: path))
        }
    }
}
