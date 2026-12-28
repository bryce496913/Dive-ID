import XCTest
@testable import DiveID

/// Which part a colour is on, how much of the animal it covers, and what that counts for.
/// Reading is tested on phrases, scoring on small made-up catalogues, and the whole on the Global pack.
final class ColorEvidenceTests: XCTestCase {
    typealias Form = SpeciesEnrichment.Form

    // MARK: Reading

    /// "tail:yellow", "fins!:black" for an edge, "body:yellow*whole", "stripes:black+white".
    private func colors(_ text: String) -> Set<String> {
        Set(MarineObservationParser().parse(text).observations.compactMap { item in
            let doubt = (item.isPresent ? "" : "-") + (item.certainty < 1 ? "?" : "")
            switch item.kind {
            case .color(let color, let region, let isEdge): return doubt + "\(region)\(isEdge ? "!" : ""):\(color.words)" + (item.extent == .unspecified ? "" : "*\(item.extent)")
            case .pattern(let kind, let colors, let region, _, _): return doubt + "\(kind):" + colors.map(\.words).joined(separator: "+") + (region.map { "@\($0)" } ?? "")
            default: return nil
            }
        })
    }
    private func assertReads(_ text: String, _ expected: Set<String>, line: UInt = #line) { XCTAssertEqual(colors(text), expected, "“\(text)”", line: line) }

    func testHowMuchOfTheAnimalAColourCovers() {
        for text in ["Completely yellow fish", "all yellow fish", "The whole fish was yellow", "yellow all over", "a yellow fish all over", "entirely yellow", "yellow fish, all yellow"] { assertReads(text, ["body:yellow*whole"]) }
        for text in ["Mostly yellow fish", "almost entirely yellow", "mainly yellow", "a plain yellow fish", "predominantly yellow"] { assertReads(text, ["body:yellow*most"]) }
        for text in ["yellow fish", "bright yellow fish", "a yellow body"] { assertReads(text, ["body:yellow"]) }
        // It covers the body, never a part: "all its fins" are fins.
        assertReads("all its fins are yellow", ["fins:yellow"])
        assertReads("silver with mostly yellow fins", ["body:silver", "fins:yellow"])
        assertReads("not completely black", ["?body:black"])
        assertReads("not black", ["-body:black"])
    }

    func testBodyTailAndFinsKeepTheirOwnColour() {
        assertReads("Blue fish with a yellow tail", ["body:blue", "tail:yellow"])
        assertReads("Yellow fish with a blue tail", ["body:yellow", "tail:blue"])
        assertReads("Black fish with yellow fins", ["body:black", "fins:yellow"])
        assertReads("Dark fish with a white tail", ["body:dark", "tail:white"])
        assertReads("It was entirely blue apart from a yellow tail", ["body:blue*whole", "tail:yellow"])
        assertReads("blue all over including the tail", ["body:blue*whole", "tail:blue"])
        assertReads("front half yellow and back half dark blue with a yellow tail", ["front:yellow", "rear:dark blue", "tail:yellow"])
        assertReads("blenny with a white front and red back half", ["front:white", "rear:red"])
        assertReads("black spot on the side of the head", ["spots:black@head"])
    }

    func testAnEdgeIsNotTheWholePart() {
        assertReads("Yellow only on the tips of its fins", ["fins!:yellow"])
        assertReads("The tips of the dorsal and tail fins were black", ["dorsalFin!:black", "tail!:black"])
        assertReads("a crescent tail that has a yellow edge", ["tail!:yellow"])
        assertReads("its tail was edged in white", ["tail!:white"])
        assertReads("grey shark with a black edge along the back of its tail", ["body:gray", "tail!:black"])
        assertReads("brown crab with black claw tips", ["body:brown", "claws!:black"])
        assertReads("black tips on all its fins", ["fins!:black"])
        // At a fin's base it is a band along the body, not the fin's rim.
        assertReads("black fish with pale blue borders at the fin bases", ["body:black", "stripes:pale blue@fins"])
    }

    func testColoursOfMarkingsAreNotTheBodys() {
        assertReads("White fish with yellow stripes", ["body:white", "stripes:yellow"])
        assertReads("Yellow and black striped fish", ["stripes:yellow+black"])
        assertReads("Brown fish with pale spots", ["body:brown", "spots:pale"])
        assertReads("orange fish with white bands edged in black", ["body:orange", "stripes:white"])
        assertReads("Yellow around its eyes", ["eye:yellow"])
        // The direction said after the colours is of the same bands.
        assertReads("black and white banded eel, zebra stripes", ["stripes:black+white"])
    }

    func testDoubtAndAlternativesStayDoubtful() {
        assertReads("Silver with a slightly yellow back", ["body:silver", "?back:yellow"])
        assertReads("Blue or maybe green", ["body:blue", "?body:green"])
        assertReads("Yellowish green", ["body:yellowish green"])
    }

    /// Observations stored before extents existed.
    func testStoredObservationsWithoutAnExtentStillOpen() throws {
        let item = DiverObservation(kind: .color(ColorDescription(.yellow), region: .body, edge: false), phrase: "yellow", extent: .whole)
        let data = try JSONEncoder().encode(item)
        XCTAssertEqual(try JSONDecoder().decode(DiverObservation.self, from: data), item)
        var stored = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        stored["extent"] = nil
        XCTAssertEqual(try JSONDecoder().decode(DiverObservation.self, from: JSONSerialization.data(withJSONObject: stored)).extent, .unspecified)
    }

    // MARK: Scoring

    private static func id(_ number: Int) -> UUID { UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))! }
    private static func record(_ number: Int, _ name: String, colors: [String] = [], occurrence: RegionalOccurrenceStatus = .unknown, category: String = "fish") -> LocalSpeciesProfile {
        LocalSpeciesProfile(id: id(number), commonName: name, scientificName: "Testus \(name.lowercased())", aliases: [], categories: [category], colors: colors, markings: [], bodyShapes: [], habitats: [], regions: ["global"],
                            behaviors: [], keywords: [], minimumSizeCentimeters: nil, maximumSizeCentimeters: nil, minimumDepthMeters: nil, maximumDepthMeters: nil, summary: "", distinguishingFeatures: [], typicalHabitat: "",
                            geographicRange: "", cautions: [], imageAssetName: nil, regionalOccurrence: occurrence)
    }
    /// The made-up species among forty others, so that no trait is rare or common by accident.
    private func totals(_ text: String, _ species: [(record: LocalSpeciesProfile, forms: [Form])], languages: [Int: Int] = [:]) throws -> [String: SpeciesEvidence] {
        let names = ["blue", "red", "green", "gray", "brown", "white", "black", "silver"]
        let others = (100..<140).map { Self.record($0, "Other\($0)", colors: [names[$0 % names.count]]) }
        let records = species.map(\.record) + others
        let pack = OfflineIdentificationPack(metadata: OfflineIdentificationPackMetadata(id: .global, schemaVersion: 1, packVersion: 1, displayName: "Test", shortDescription: "", geographicScope: "", regionAliases: ["global"], speciesCount: records.count,
                                                                                        speciesResourceName: "Test", imageSubdirectory: "Images", includedWithApp: false, lastDataReviewDate: nil), profiles: records,
                                             enrichment: SpeciesEnrichment(version: "1", forms: Dictionary(uniqueKeysWithValues: species.map { ($0.record.id, $0.forms) }), languages: Dictionary(uniqueKeysWithValues: languages.map { (Self.id($0), $1) })))
        let index = SpeciesProfileIndex(pack: pack)
        return Dictionary(uniqueKeysWithValues: try SpeciesEvidenceRanker().rank(MarineObservationParser(index: index).parse(text), index: index).map { (records[$0.index].commonName, $0) })
    }

    private static let allYellow = (record: record(1, "Whole", colors: ["yellow"]), forms: [Form(colors: ["body:yellow", "tail:yellow", "fins:yellow"])])
    private static let blueTail = (record: record(2, "Bluetail", colors: ["yellow", "blue"]), forms: [Form(colors: ["body:yellow", "tail:blue"])])
    private static let yellowTail = (record: record(3, "Yellowtail", colors: ["yellow", "blue"]), forms: [Form(colors: ["body:blue", "tail:yellow"])])
    private static let yellowSpot = (record: record(4, "Yellowspot", colors: ["yellow", "blue"]), forms: [Form(colors: ["body:blue"], patterns: ["spots:yellow:back"])])
    private static let bodyOnly = (record: record(5, "Bodyonly", colors: ["yellow"]), forms: [Form(colors: ["body:yellow"])])

    func testAYellowFishIsYellowOnItsBody() throws {
        let found = try totals("yellow fish", [Self.allYellow, Self.blueTail, Self.yellowTail, Self.yellowSpot])
        for part in ["Yellowtail", "Yellowspot"] {
            XCTAssertGreaterThan(found["Whole"]!.evidence, found[part]!.evidence + 0.5, "yellow on a \(part) isn't a yellow body")
            XCTAssertGreaterThan(found["Bluetail"]!.evidence, found[part]!.evidence + 0.3)
        }
    }

    func testCompletelyYellowTellsAYellowTailFromABlueOne() throws {
        func gap(_ text: String) throws -> Double { let found = try totals(text, [Self.allYellow, Self.blueTail]); return found["Whole"]!.evidence - found["Bluetail"]!.evidence }
        XCTAssertGreaterThan(try gap("completely yellow fish"), try gap("mostly yellow fish"))
        XCTAssertGreaterThan(try gap("mostly yellow fish"), try gap("yellow fish"))
        XCTAssertGreaterThan(try gap("completely yellow fish"), 1)
        // Said outright, the tail is compared as a tail, and not a second time as part of "yellow".
        let said = try totals("completely yellow fish with a yellow tail", [Self.allYellow])["Whole"]!
        XCTAssertEqual(said.contributions.filter { $0.summary.contains("tail") }.count, 1, "\(said.contributions.map(\.summary))")
    }

    func testAnUnrecordedTailNeitherGainsNorLoses() throws {
        let found = try totals("completely yellow fish", [Self.allYellow, Self.bodyOnly, Self.blueTail])
        XCTAssertGreaterThan(found["Whole"]!.evidence, found["Bodyonly"]!.evidence)
        XCTAssertGreaterThan(found["Bodyonly"]!.evidence, found["Bluetail"]!.evidence)
        // Where a tail was described, nothing is added for the colour of the body alone.
        let plain = try totals("yellow fish with stripes", [Self.allYellow, Self.bodyOnly])
        XCTAssertEqual(plain["Whole"]!.evidence, plain["Bodyonly"]!.evidence, accuracy: 0.001)
    }

    func testRepeatingAColourAddsNothing() throws {
        let once = try totals("completely yellow fish", [Self.allYellow])["Whole"]!, twice = try totals("completely yellow fish, all yellow, yellow all over", [Self.allYellow])["Whole"]!
        XCTAssertEqual(once.evidence, twice.evidence, accuracy: 0.001)
    }

    func testFinTipsFitARecordThatNamesTheFinsOneByOne() throws {
        let tips = (record: Self.record(1, "Tips", colors: ["gray"], category: "shark"), forms: [Form(colors: ["body:gray", "dorsalFin!:black", "tail!:black"])])
        let white = (record: Self.record(2, "White", colors: ["gray"], category: "shark"), forms: [Form(colors: ["body:gray", "fins!:white"])])
        let silent = (record: Self.record(3, "Silent", colors: ["gray"], category: "shark"), forms: [Form(colors: ["body:gray"])])
        let found = try totals("grey shark with black tips on its fins", [tips, white, silent])
        XCTAssertGreaterThan(found["Tips"]!.evidence, found["Silent"]!.evidence + 0.8)
        XCTAssertGreaterThan(found["Silent"]!.evidence, found["White"]!.evidence)
    }

    /// Another form is compared only where it fits clearly better than the usual look, and it never
    /// makes a species look surer than one whose usual look fits.
    func testAnotherFormIsComparedOnlyWhereItFitsClearlyBetter() throws {
        let juvenile = (record: Self.record(1, "Juvenile", colors: ["blue"]), forms: [Form(colors: ["body:blue"]), Form(form: "juvenile", colors: ["body:yellow"])])
        let found = try totals("yellow fish", [juvenile, Self.bodyOnly])
        XCTAssertEqual(found["Juvenile"]!.appearance, 1)
        XCTAssertLessThanOrEqual(found["Juvenile"]!.evidence, found["Bodyonly"]!.evidence + 0.001)
        let alike = (record: Self.record(2, "Alike", colors: ["yellow"]), forms: [Form(colors: ["body:yellow"]), Form(form: "juvenile", colors: ["body:yellow", "tail:yellow"])])
        XCTAssertEqual(try totals("yellow fish", [alike])["Alike"]!.appearance, 0, "a slightly better fit isn't enough")
        let young = try totals("yellow juvenile fish", [juvenile, Self.bodyOnly])
        XCTAssertGreaterThan(young["Juvenile"]!.total, young["Bodyonly"]!.total)
    }

    func testBeingWidelyKnownOrdersEqualsAndIsNeverEvidence() throws {
        let twin = (record: Self.record(6, "Twin", colors: ["yellow"]), forms: Self.bodyOnly.forms)
        let found = try totals("yellow fish", [Self.bodyOnly, twin], languages: [5: 5, 6: 1])
        XCTAssertGreaterThan(found["Bodyonly"]!.total, found["Twin"]!.total)
        XCTAssertEqual(found["Bodyonly"]!.evidence, found["Twin"]!.evidence, accuracy: 0.001)
        XCTAssertLessThan(found["Bodyonly"]!.total - found["Twin"]!.total, 1.21, "less than one good clue")
    }

    /// "Yellow with a yellow tail": the fins still count as they would without the tail.
    func testNamingTheTailInTheSameColourKeepsWhatTheFinsSay() throws {
        let blueFins = (record: Self.record(6, "Bluefins", colors: ["yellow", "blue"]), forms: [Form(colors: ["body:yellow", "tail:yellow", "fins:blue"])])
        let found = try totals("yellow fish with a yellow tail", [Self.allYellow, blueFins])
        XCTAssertGreaterThan(found["Whole"]!.evidence, found["Bluefins"]!.evidence + 0.3)
    }

    /// The spot-tail shark is also called "Grey shark". Someone who writes that describes a shark.
    func testALesserNameThatOnlyDescribesDoesNotName() throws {
        func shark(_ number: Int, _ name: String, _ aliases: [String]) -> LocalSpeciesProfile {
            LocalSpeciesProfile(id: Self.id(number), commonName: name, scientificName: "Testus s\(number)", aliases: aliases, categories: ["shark"], colors: ["gray"], markings: [], bodyShapes: [], habitats: [], regions: ["global"], behaviors: [], keywords: [],
                                minimumSizeCentimeters: nil, maximumSizeCentimeters: nil, minimumDepthMeters: nil, maximumDepthMeters: nil, summary: "", distinguishingFeatures: [], typicalHabitat: "", geographicRange: "", cautions: [], imageAssetName: nil)
        }
        let found = try totals("grey shark", [(shark(1, "Spot-tail shark", ["Grey shark", "School shark"]), []), (shark(2, "Reef shark", []), [])])
        XCTAssertFalse(found["Spot-tail shark"]!.namesSpecies)
        XCTAssertTrue(try totals("school shark", [(shark(1, "Spot-tail shark", ["Grey shark", "School shark"]), [])])["Spot-tail shark"]!.namesSpecies, "an alias that isn't a description still names")
        XCTAssertTrue(try totals("blue shark", [(shark(1, "Blue shark", ["Blue Shark"]), [])])["Blue shark"]!.namesSpecies, "and so does the name itself")
    }

    // MARK: The questions

    func testFinTipsAreAskedAboutOnTheirOwn() {
        XCTAssertTrue(RefinementTopic.described(in: MarineObservationParser().parse("shark with black fin tips")).contains(.finTips))
        XCTAssertFalse(RefinementTopic.described(in: MarineObservationParser().parse("shark with black fin tips")).contains(.finColor))
        XCTAssertTrue(RefinementTopic.finTips.choice("none")!.observations.isEmpty, "a record that doesn't mention tips says nothing about them")
        for choice in RefinementTopic.finTips.choices where choice.key != "none" {
            guard case .color(_, .fins, true) = choice.observations[0].kind else { return XCTFail(choice.key) }
        }
    }

    /// An answer that fits only a juvenile is compared like any other, not kept whole as if the record were silent.
    func testAnAnswerThatFitsAJuvenileGainsNoMoreThanOneThatFitsTheAdult() async throws {
        let adult = Self.allYellow, juvenile = (record: Self.record(2, "Juvenile", colors: ["blue"]), forms: [Form(colors: ["body:blue"]), Form(form: "juvenile", colors: ["body:yellow", "tail:yellow"])])
        let others = (10..<20).map { (record: Self.record($0, "Yellow\($0)", colors: ["yellow"]), forms: [Form(colors: ["body:yellow", "tail:yellow"])]) }
        let species = [adult, juvenile] + others
        let pack = OfflineIdentificationPack(metadata: OfflineIdentificationPackMetadata(id: .global, schemaVersion: 1, packVersion: 1, displayName: "Juveniles", shortDescription: "", geographicScope: "", regionAliases: ["global"], speciesCount: species.count,
                                                                                        speciesResourceName: "Test", imageSubdirectory: "Images", includedWithApp: false, lastDataReviewDate: nil), profiles: species.map(\.record),
                                             enrichment: SpeciesEnrichment(version: "juveniles", forms: Dictionary(uniqueKeysWithValues: species.map { ($0.record.id, $0.forms) })))
        var refinement = SearchRefinement()
        refinement.guided = [GuidedAnswer(.tailColor, .option("yellow"))]
        let trace = try await EvidenceIdentificationEngine(store: SpeciesProfileIndexStore()).guidedTrace(description: "yellow fish", refinement: refinement, pack: pack).trace
        let total = Dictionary(uniqueKeysWithValues: trace.compared.map { (species[$0.index].record.commonName, $0.total) })
        XCTAssertGreaterThan(total["Whole"]!, total["Juvenile"]!)
    }
}
