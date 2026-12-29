import XCTest
@testable import DiveID

/// What a good match may rest on (`ConfidenceRules`), on small made-up catalogues, and what the
/// facts nobody could check may do.
final class ConfidenceRulesTests: XCTestCase {
    typealias Form = SpeciesEnrichment.Form
    private static func id(_ number: Int) -> UUID { UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))! }
    private static func record(_ number: Int, _ name: String, aliases: [String] = [], colors: [String] = [], markings: [String] = [], features: [String] = [], category: String = "fish") -> LocalSpeciesProfile {
        LocalSpeciesProfile(id: id(number), commonName: name, scientificName: "Testus species\(number)", aliases: aliases, categories: [category], colors: colors, markings: markings, bodyShapes: [], habitats: [], regions: ["global"],
                            behaviors: [], keywords: [], minimumSizeCentimeters: nil, maximumSizeCentimeters: nil, minimumDepthMeters: nil, maximumDepthMeters: nil, summary: "", distinguishingFeatures: features, typicalHabitat: "",
                            geographicRange: "", cautions: [], imageAssetName: nil, appearanceVariants: [])
    }
    private static func pack(_ records: [LocalSpeciesProfile], _ forms: [Int: [Form]] = [:]) -> OfflineIdentificationPack {
        OfflineIdentificationPack(metadata: OfflineIdentificationPackMetadata(id: .global, schemaVersion: 1, packVersion: 1, displayName: "Test", shortDescription: "", geographicScope: "", regionAliases: ["global"], speciesCount: records.count,
                                                                             speciesResourceName: "Test", imageSubdirectory: "Images", includedWithApp: false, lastDataReviewDate: nil), profiles: records,
                                  enrichment: forms.isEmpty ? .none : SpeciesEnrichment(version: "\(forms.count)", forms: Dictionary(uniqueKeysWithValues: forms.map { (id($0), $1) })))
    }
    private func ranked(_ text: String, _ pack: OfflineIdentificationPack) throws -> (query: ParsedDescription, index: SpeciesProfileIndex, found: [SpeciesEvidence]) {
        let index = SpeciesProfileIndex(pack: pack), query = MarineObservationParser(index: index).parse(text)
        return (query, index, try SpeciesEvidenceRanker().rank(query, index: index))
    }
    private func lead(_ text: String, _ pack: OfflineIdentificationPack, _ rules: ConfidenceRules = .standard) throws -> LeaderStanding {
        let (query, index, found) = try ranked(text, pack)
        return try XCTUnwrap(rules.standing(try XCTUnwrap(found.first), among: found, query, SpeciesEvidenceRanker(), index))
    }

    // MARK: The lead

    func testTwoSpeciesThatFitAlikeLeaveNoLead() throws {
        let pack = Self.pack([Self.record(1, "Alpha", colors: ["blue"], features: ["Yellow tail."]), Self.record(2, "Beta", colors: ["blue"], features: ["Yellow tail."]), Self.record(3, "Gamma", colors: ["red"])])
        XCTAssertLessThan(try lead("blue fish with a yellow tail", pack).lead, ConfidenceRules.standard.lead)
        let apart = Self.pack([Self.record(1, "Alpha", colors: ["blue"], features: ["Yellow tail."]), Self.record(2, "Beta", colors: ["blue"], features: ["Black tail."]), Self.record(3, "Gamma", colors: ["red"])])
        XCTAssertGreaterThan(try lead("blue fish with a yellow tail", apart).lead, 1, "a real difference keeps its lead")
    }

    func testASmallLeadKeepsAMatchBelowGoodAndLeavesALargeOneAlone() {
        var item = SpeciesEvidence(index: 0)
        item.contributions = [EvidenceContribution(kind: .regionalColor, summary: "yellow tail", value: 4, source: .recordText), EvidenceContribution(kind: .pattern, summary: "white bars", value: 4, source: .recordField), EvidenceContribution(kind: .shape, summary: "tall", value: 2, source: .recordField)]
        func value(_ lead: Double) -> Double { IdentificationConfidenceEvaluator.confidence(item, best: item.total, runnerUp: 1, level: .sufficient, decisiveNames: 0, standing: LeaderStanding(lead: lead, rival: 1)) }
        XCTAssertGreaterThanOrEqual(value(2), 0.65)
        XCTAssertLessThan(value(0.1), 0.65)
        XCTAssertEqual(value(2), IdentificationConfidenceEvaluator.confidence(item, best: item.total, runnerUp: 1, level: .sufficient, decisiveNames: 0, rules: .cc007E), accuracy: 1e-9, "a clear lead costs nothing")
    }

    /// "Black sea urchin" in a description is what was seen, not a name.
    func testWordsThatHappenToBeANameAreNoLead() throws {
        let urchins = Self.pack([Self.record(1, "Rock urchin", aliases: ["Black sea urchin"], colors: ["black"], category: "sea urchin"), Self.record(2, "Reef urchin", colors: ["black"], category: "sea urchin")])
        XCTAssertLessThan(try lead("black sea urchin on a rock", urchins).lead, ConfidenceRules.standard.lead)
        var old = ConfidenceRules.standard; old.ignoresNames = false
        XCTAssertGreaterThan(try lead("black sea urchin on a rock", urchins, old).lead, try lead("black sea urchin on a rock", urchins).lead)
    }

    /// A trait only the name gives doesn't beat a species whose record is silent on it.
    func testATraitFromANameIsNoLeadOverASilentRecord() throws {
        let named = Self.record(1, "Yellowtail testfish", colors: ["blue"]), silent = Self.record(2, "Beta", colors: ["blue"]), other = Self.record(3, "Gamma", colors: ["blue"], features: ["Black tail."])
        var old = ConfidenceRules.standard; old.ignoresNames = false
        let text = "blue fish with a yellow tail", now = try lead(text, Self.pack([named, silent])).lead
        XCTAssertLessThan(now, try lead(text, Self.pack([named, silent]), old).lead - 0.5)
        XCTAssertGreaterThan(try lead(text, Self.pack([named, other])).lead, now + 0.5, "a record that says otherwise is still a difference")
    }

    /// "Brown ray" is one ray's name, and what anyone would call the others.
    func testANameThatFitsManyOthersIsADescription() async throws {
        let ray = { (number: Int, name: String, color: String) in Self.record(number, name, colors: [color], category: "ray") }
        func trace(_ text: String, _ pack: OfflineIdentificationPack) async throws -> EvidenceIdentificationEngine.Trace { try await EvidenceIdentificationEngine(store: SpeciesProfileIndexStore()).guidedTrace(description: text, refinement: nil, pack: pack).trace }
        let many = try await trace("brown ray", Self.pack([ray(1, "Brown ray", "brown"), ray(2, "Alpha ray", "brown"), ray(3, "Beta ray", "brown"), ray(4, "Gamma ray", "brown"), ray(5, "Delta ray", "red")]))
        XCTAssertFalse(many.isNamed); XCTAssertEqual(many.result.candidates.first?.profile.commonName, "Brown ray", "still first"); XCTAssertLessThan(many.result.candidates[0].score, 0.65); XCTAssertGreaterThan(many.result.candidates.count, 1)
        let brown = try await EvidenceIdentificationEngine().guidedTrace(description: "brown ray", refinement: nil, pack: TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global))
        XCTAssertNotNil(brown.guidance.question, "and it asks")
        let few = try await trace("brown ray", Self.pack([ray(1, "Brown ray", "brown"), ray(2, "Alpha ray", "brown"), ray(3, "Beta ray", "red"), ray(4, "Gamma ray", "red"), ray(5, "Delta ray", "red")]))
        XCTAssertTrue(few.isNamed, "only one other could be called that"); XCTAssertEqual(few.result.candidates.first?.score ?? 0, 0.95, accuracy: 1e-9)
    }

    /// Every such name in the catalogue, typed alone, still finds its species first.
    func testEverySharedNameStillComesFirst() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        let index = SpeciesProfileIndex(pack: pack)
        XCTAssertGreaterThan(index.plainNames.count, 40); XCTAssertNotNil(index.plainNames["brown ray"]); XCTAssertNil(index.plainNames["whale shark"]); XCTAssertNil(index.plainNames["red sea parrotfish"])
        var late: [String] = []
        for (name, owners) in index.plainNames.sorted(by: { $0.key < $1.key }) {
            let found = try await EvidenceIdentificationEngine().guidedTrace(description: name, refinement: nil, pack: pack).trace.result.candidates
            let first = try XCTUnwrap(found.first, name)
            if !owners.contains(try XCTUnwrap(index.positions[first.profile.id])) { late.append("\(name): \(first.profile.commonName)") }
            XCTAssertLessThan(first.score, 0.65, name)
        }
        XCTAssertEqual(late, [])
        print("SHARED NAMES", index.plainNames.count)
    }

    func testNamingASpeciesIsUntouched() async throws {
        let pack = Self.pack([Self.record(1, "Alphafish", colors: ["blue"]), Self.record(2, "Betafish", colors: ["blue"])])
        let trace = try await EvidenceIdentificationEngine(store: SpeciesProfileIndexStore()).guidedTrace(description: "Alphafish", refinement: nil, pack: pack).trace
        XCTAssertNil(trace.standing); XCTAssertEqual(trace.result.candidates.first?.score ?? 0, 0.95, accuracy: 1e-9)
    }

    func testRulesNeverChangeTheOrder() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        for text in ["brown stingray with a pointed snout and a whip tail", "blue fish with yellow tail", "black sea urchin with an orange ring", "red and white striped fish with long spines"] {
            let now = try await EvidenceIdentificationEngine().guidedTrace(description: text, refinement: nil, pack: pack).trace, before = try await EvidenceIdentificationEngine(confidence: .cc007E).guidedTrace(description: text, refinement: nil, pack: pack).trace
            XCTAssertEqual(now.result.candidates.map(\.profile.id), before.result.candidates.map(\.profile.id), text)
            for (new, old) in zip(now.result.candidates, before.result.candidates) { XCTAssertLessThanOrEqual(new.score, old.score + 1e-9, text) }
        }
    }

    // MARK: Facts nobody could check

    func testAnUnconfirmedFactRanksButIsNoReasonForAGoodMatch() throws {
        let marked = Form(colors: ["tail:yellow", "body:blue"], patterns: ["stripes:white:side:vertical:2-3"], unconfirmed: ["tail:yellow", "stripes:white:side:vertical:2-3", "body:blue"])
        let plain = Form(colors: marked.colors, patterns: marked.patterns)
        let records = [Self.record(1, "Alpha", features: ["Long spines."]), Self.record(2, "Beta", colors: ["red"])], text = "blue fish with a yellow tail, two white vertical bars and long spines"
        let doubtful = try ranked(text, Self.pack(records, [1: [marked]])).found, sure = try ranked(text, Self.pack(records, [1: [plain]])).found
        XCTAssertEqual(doubtful.map(\.index), sure.map(\.index)); XCTAssertEqual(doubtful[0].evidence, sure[0].evidence, accuracy: 1e-9, "the order doesn't change")
        XCTAssertTrue(doubtful[0].contributions.filter { [.color, .regionalColor, .pattern].contains($0.kind) && $0.value > 0 }.allSatisfy { $0.source == .unconfirmed }, "\(doubtful[0].contributions)")
        func confidence(_ item: SpeciesEvidence, _ rules: ConfidenceRules = .standard) -> Double { IdentificationConfidenceEvaluator.confidence(item, best: item.total, runnerUp: 0, level: .sufficient, decisiveNames: 0, rules: rules) }
        XCTAssertGreaterThanOrEqual(confidence(sure[0]), 0.65); XCTAssertLessThan(confidence(doubtful[0]), 0.65)
        XCTAssertGreaterThanOrEqual(confidence(doubtful[0], .cc007E), 0.65)
    }

    func testAFactConfirmedElsewhereIsNotDoubted() throws {
        let form = Form(colors: ["body:blue", "tail:yellow"], unconfirmed: ["body:blue"])
        let found = try ranked("blue fish with a yellow tail", Self.pack([Self.record(1, "Alpha", colors: ["blue"]), Self.record(2, "Beta", colors: ["red"])], [1: [form]])).found
        XCTAssertFalse(found[0].contributions.contains { $0.source == .unconfirmed }, "the record says blue too")
    }

    /// Doubt about a rival's record never helps the leader.
    func testARivalIsNotHeldToAnUnconfirmedContradiction() throws {
        let alpha = Self.record(1, "Alpha", colors: ["blue"]), beta = Self.record(2, "Beta", colors: ["blue"])
        let doubted = Self.pack([alpha, beta], [1: [Form(colors: ["tail:yellow"])], 2: [Form(colors: ["tail:black"], unconfirmed: ["tail:black"])]]), known = Self.pack([alpha, beta], [1: [Form(colors: ["tail:yellow"])], 2: [Form(colors: ["tail:black"])]])
        XCTAssertLessThan(try lead("blue fish with a yellow tail", doubted).lead, try lead("blue fish with a yellow tail", known).lead)
    }

    func testTheFileMarksWhatIsUnconfirmedAndOlderFilesHaveNone() throws {
        let text = #"{"schemaVersion":1,"species":{"\#(Self.id(1).uuidString.lowercased())":[{"form":"main","c":["body:blue","tail:yellow"],"u":["tail:yellow"]}]}}"#
        XCTAssertEqual(try XCTUnwrap(SpeciesEnrichment(data: Data(text.utf8))).forms[Self.id(1)]?.first?.unconfirmed, ["tail:yellow"])
        XCTAssertEqual(try XCTUnwrap(SpeciesEnrichment(data: Data(text.replacingOccurrences(of: ",\"u\":[\"tail:yellow\"]", with: "").utf8))).forms[Self.id(1)]?.first?.unconfirmed, [])
    }

    func testTheAppMarksOnlyWhatItHas() async throws {
        let forms = try await TestResources.catalogRepository().loadPack(id: .global).enrichment.forms.values.joined()
        let marked = forms.filter { !$0.unconfirmed.isEmpty }
        XCTAssertFalse(marked.isEmpty)
        for form in marked { XCTAssertTrue(form.unconfirmed.isSubset(of: form.colors + form.patterns + form.features), "\(form.unconfirmed)") }
    }

    // MARK: One observation said twice

    func testTheSameThingInOtherWordsCountsOnce() throws {
        let pack = Self.pack([Self.record(1, "Alpha", colors: ["blue"], markings: ["stripes"], features: ["Yellow tail."]), Self.record(2, "Beta", colors: ["red"])])
        let once = try ranked("blue fish with a yellow tail", pack).found[0].evidence
        for again in ["blue fish with a yellow tail and a yellow caudal fin", "blue fish with a yellow tail, the tail was yellow", "blue blue fish with a yellow tail"] {
            XCTAssertEqual(try ranked(again, pack).found[0].evidence, once, accuracy: 0.05, again)
        }
    }

    func testAnswerThatRepeatsTheDescriptionAddsNothing() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        let words = try await EvidenceIdentificationEngine().guidedTrace(description: "ray with a diamond shaped disc", refinement: nil, pack: pack).trace.result
        let both = try await EvidenceIdentificationEngine().guidedTrace(description: "ray with a diamond shaped disc", refinement: SearchRefinement(guided: [GuidedAnswer(.discShape, .option("diamondDisc"), offered: ["roundDisc", "diamondDisc"])]), pack: pack).trace.result
        XCTAssertEqual(both.candidates.first?.score ?? 0, words.candidates.first?.score ?? 0, accuracy: 0.02)
        XCTAssertLessThan(both.candidates.first?.score ?? 0, 0.65, "a kind of animal, not a species")
    }

    // MARK: Not seen, not there, not known

    func testNotSeenAndNotKnownFavourNobody() throws {
        let plain = Self.record(1, "Alpha", colors: ["blue"]), striped = Self.record(2, "Beta", colors: ["blue"], markings: ["stripes"])
        let pack = Self.pack([plain, striped]), base = try ranked("blue fish", pack).found.map(\.evidence)
        for text in ["blue fish, couldn't see the tail", "blue fish, don't remember any markings", "blue fish, not sure about the fins"] {
            XCTAssertEqual(try ranked(text, pack).found.map(\.evidence), base, text)
        }
        let without = try ranked("blue fish without stripes", pack).found
        XCTAssertEqual(without.first?.index, 0); XCTAssertLessThan(without.last?.evidence ?? 0, base.last ?? 0, "said not to be there counts against")
        XCTAssertLessThanOrEqual(try lead("blue fish without stripes", Self.pack([plain, Self.record(3, "Gamma", colors: ["blue"])])).lead, 0.01, "two silent records stay level")
    }
}
