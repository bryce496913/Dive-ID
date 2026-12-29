import XCTest
@testable import DiveID

/// How descriptions are read, without any catalogue.
final class MarineObservationParserTests: XCTestCase {
    private func parse(_ text: String) -> ParsedDescription { MarineObservationParser().parse(text) }

    /// "yellow@tail", "!stripes", "3 white stripes/vertical@body" …: one short line per observation.
    private func facts(_ text: String) -> Set<String> { Set(parse(text).observations.map(Self.fact)) }
    private static func fact(_ item: DiverObservation) -> String {
        var text = ""
        switch item.kind {
        case .color(let color, let region, let edge): text = "\(color.words)@\(region)" + (edge ? " edge" : "")
        case .pattern(let kind, let colors, let region, let orientation, let count):
            if let count { text += count.lowerBound == count.upperBound ? "\(count.lowerBound) " : "\(count.lowerBound)-\(count.upperBound) " }
            if !colors.isEmpty { text += colors.map(\.words).joined(separator: "+") + " " }
            text += "\(kind)"
            if let orientation { text += "/\(orientation)" }
            if let region { text += "@\(region)" }
        case .shape(let shape): text = "\(shape)"
        case .feature(let feature): text = "\(feature)"
        case .group(let id): text = "group:" + id
        case .habitat(let habitat): text = "in:" + habitat
        case .behavior(let behavior): text = "does:" + behavior
        case .size(let range): text = "size:\(Int(range.lower.rounded()))-\(Int(range.upper.rounded()))"
        case .depth(let range): text = "depth:\(Int(range.lower.rounded()))-\(Int(range.upper.rounded()))"
        case .location: text = "location"
        }
        return (item.isPresent ? "" : "!") + text
    }
    private func assertReads(_ text: String, _ expected: [String], not absent: [String] = [], file: StaticString = #filePath, line: UInt = #line) {
        let found = facts(text)
        for item in expected { XCTAssertTrue(found.contains(item), "“\(text)” should give \(item); gave \(found.sorted())", file: file, line: line) }
        for item in absent { XCTAssertFalse(found.contains(item), "“\(text)” should not give \(item)", file: file, line: line) }
    }

    // MARK: Language

    func testCasePunctuationPluralsHyphensAndSpellingsReadTheSame() {
        let expected = facts("gray fish with yellow spots and a long nose")
        for variant in ["GREY FISH, WITH YELLOW SPOTS AND A LONG NOSE!!", "grey fish with yellow spot and a long-nose", "Gray fish — with yellow spots… and a long nose.", "grey fishes with yelow spots and a long nose"] {
            XCTAssertEqual(facts(variant), expected, variant)
        }
        assertReads("colourful stripey fish", ["stripes"])
        assertReads("a stripped fish", ["stripes"], not: ["group:stripped"])
    }

    func testSpellingCorrectionIsBoundedAndNeverTouchesShortOrKnownWords() {
        XCTAssertEqual(DescriptionNormalizer.corrected("yelow", isKnown: { _ in false }), "yellow")
        XCTAssertEqual(DescriptionNormalizer.corrected("butterflyfsh", isKnown: { _ in false }), "butterflyfish")
        for word in ["not", "sea", "tan", "eat", "tall", "bright", "reed", "brother", "table"] { XCTAssertNil(DescriptionNormalizer.corrected(word, isKnown: { _ in false }), word) }
        XCTAssertNil(DescriptionNormalizer.corrected("butterflyfsh", isKnown: { $0 == "butterflyfsh" }), "a word the catalogue uses is never corrected")
        XCTAssertTrue(parse("the computer crashed on the table").observations.filter { if case .habitat = $0.kind { return false }; return true }.isEmpty)
    }

    func testLegsClawsFeelersAndArmsKeepTheirColour() {
        assertReads("crab with blue claws", ["blue@claws", "claws"], not: ["blue@body"])
        assertReads("small crab with red legs and a white body", ["red@legs", "white@body", "legs"], not: ["red@body"])
        assertReads("shrimp with long white antennae", ["white@antennae", "antennae"], not: ["white@body"])
        assertReads("brown octopus with blue arms", ["brown@body", "blue@arms"])
        assertReads("a crab, its claws were bright blue", ["blue@claws"], not: ["blue@body"])
        assertReads("a crab with no claws", ["!claws"])
    }

    func testRepetitionAddsNothing() {
        XCTAssertEqual(parse("blue blue blue fish, really really blue").observations.count, parse("blue fish").observations.count)
        XCTAssertEqual(parse("spots spots spots and spots").observations.count, 1)
    }

    func testDiverExpressionsBecomeObservationsNotSpecies() {
        for (text, fact) in [("looked like a snake", "serpentine"), ("looked like a pancake", "flat"), ("it had a beak", "beak"), ("had a horn", "horns"), ("had whiskers", "barbels"), ("had wings", "wings"),
                             ("had little legs", "legs"), ("had a long nose", "longSnout"), ("had a big forehead", "humpHead"), ("had a hump on its head", "humpHead"), ("had a fan for a tail", "roundedTail"),
                             ("looked like a box", "boxy"), ("was shaped like a diamond", "flat"), ("was thin like a ribbon", "serpentine"), ("had a tail like a whip", "whipTail"), ("was covered in spikes", "longSpines"),
                             ("had a sail on its back", "tallDorsal"), ("had a long trailing fin", "streamer"), ("looked like a leaf", "leaflike"), ("looked like a piece of seaweed", "leaflike")] {
            assertReads(text, [fact])
        }
        XCTAssertTrue(parse("looked like a snake").observations.allSatisfy { if case .group = $0.kind { return false }; return true }, "snake-like is a shape, not an animal")
    }

    // MARK: Colours and where they are

    func testColourKeepsItsPlace() {
        assertReads("Blue fish with a yellow tail", ["blue@body", "yellow@tail"], not: ["yellow@body", "blue@tail"])
        assertReads("Yellow fish with a blue tail", ["yellow@body", "blue@tail"], not: ["blue@body", "yellow@tail"])
        assertReads("Blue and yellow striped fish", ["blue+yellow stripes"], not: ["yellow@tail"])
        assertReads("Blue fish with yellow spots", ["blue@body", "yellow spots"], not: ["yellow@body"])
        assertReads("Yellow fish with a black stripe through its eye", ["yellow@body", "black stripes@eye"], not: ["black@body"])
        assertReads("Blue fish with yellow fins", ["blue@body", "yellow@fins"])
        assertReads("Blue fish with no yellow tail", ["blue@body", "!yellow@tail"])
        assertReads("Mostly blue with a little yellow around the mouth", ["blue@body", "yellow@mouth"], not: ["yellow@body"])
        assertReads("its tail was bright yellow and its belly was white", ["yellow@tail", "white@belly"])
        assertReads("black tips on the fins", ["black@fins edge"])
        assertReads("orange tail base", ["orange@tailBase"])
        assertReads("a brown fish sitting on a yellow sponge", ["brown@body"], not: ["yellow@body"])
    }

    func testEveryBodyRegionIsRead() {
        for (words, region) in [("head", BodyRegion.head), ("face", .face), ("mouth", .mouth), ("back", .back), ("belly", .belly), ("upper body", .back), ("lower body", .belly), ("dorsal fin", .dorsalFin),
                                ("pectoral fins", .pectoralFin), ("tail", .tail), ("base of its tail", .tailBase), ("fins", .fins)] {
            assertReads("green fish with a white \(words)", ["white@\(region)", "green@body"])
        }
    }

    // MARK: Patterns and counts

    func testPatternCountColourPlaceAndDirection() {
        assertReads("three white bands", ["3 white stripes"])
        assertReads("two black spots near the tail", ["2 black spots@tail"])
        assertReads("a line through its eye", ["stripes@eye"])
        assertReads("lots of little white dots", ["6-60 white spots"])
        assertReads("five vertical black bars", ["5 black stripes/vertical"])
        assertReads("white horizontal stripes", ["white stripes/horizontal"])
        assertReads("diagonal black lines", ["black stripes/diagonal"])
        assertReads("a honeycomb pattern", ["net"])
        XCTAssertTrue(facts("blue rings all over it").contains { $0.contains("blue stripes/ring") })
        XCTAssertTrue(facts("one large dark spot").contains { $0.hasPrefix("1 dark spots") })
        XCTAssertTrue(facts("three or four white bars").contains { $0.hasPrefix("3-4 white stripes") })
    }

    // MARK: Negation, doubt and what wasn't seen

    func testNegationCoversOnlyWhatItDenies() {
        assertReads("it had no stripes", ["!stripes"], not: ["stripes"])
        assertReads("it wasn't a shark", ["!group:shark"], not: ["group:shark"])
        assertReads("no yellow on the tail", ["!yellow@tail"], not: ["yellow@tail"])
        assertReads("it didn't have spots but it had a beak", ["!spots", "beak"], not: ["!beak"])
        assertReads("no stripes, yellow tail", ["!stripes", "yellow@tail"], not: ["!yellow@tail"])
        assertReads("It wasn't a shark but had a flat body and wings.", ["!group:shark", "flat", "wings"], not: ["!flat", "!wings"])
        assertReads("it had fins but no visible scales", [], not: ["!fins"])
    }

    func testDoubtLowersCertaintyAndUnseenIsNotAbsence() {
        for text in ["maybe yellow", "I think it was yellow", "sort of yellow", "possibly yellow"] {
            XCTAssertLessThan(parse(text).observations.first?.certainty ?? 1, 1, text)
        }
        XCTAssertEqual(parse("yellow").observations.first?.certainty, 1)
        for text in ["I couldn't see the tail", "I didn't see the tail"] {
            XCTAssertTrue(parse(text).observations.isEmpty, text)
            XCTAssertEqual(parse(text).unobserved, ["tail"], text)
        }
        XCTAssertTrue(parse("I don't remember its colour").observations.isEmpty)
    }

    // MARK: Size and depth

    private func size(_ text: String) -> MeasuredRange? { parse(text).observations.lazy.compactMap { if case .size(let range) = $0.kind { return range }; return nil }.first }
    private func depth(_ text: String) -> MeasuredRange? { parse(text).observations.lazy.compactMap { if case .depth(let range) = $0.kind { return range }; return nil }.first }

    func testMeasurementsInMetricAndImperial() throws {
        for (text, centimetres) in [("about 30 cm", 30.0), ("roughly two feet long", 61), ("about a metre long", 100), ("12 inches long", 30.5), ("80 mm long", 8), ("1.5 m long", 150), ("around 30 centimetres", 30)] {
            let range = try XCTUnwrap(size(text), text)
            XCTAssertTrue(range.lower <= centimetres * 1.02 && range.upper >= centimetres * 0.98, "\(text): \(range)")
            XCTAssertEqual(range.basis, .measured, text)
        }
        let between = try XCTUnwrap(size("between 10 and 20 centimetres"))
        XCTAssertEqual(between.lower, 10, accuracy: 0.5); XCTAssertEqual(between.upper, 20, accuracy: 0.5)
    }

    func testComparisonsAreRangesNotMeasurements() throws {
        for text in ["the size of my hand", "smaller than my finger", "finger sized", "hand-sized"] {
            let range = try XCTUnwrap(size(text), text)
            XCTAssertEqual(range.basis, .comparison, text)
            XCTAssertGreaterThan(range.upper, range.lower * 1.3, text)
        }
    }

    func testDepthIsNotSize() throws {
        XCTAssertEqual(try XCTUnwrap(depth("at 15 metres")).middle, 15, accuracy: 0.5); XCTAssertNil(size("at 15 metres"))
        XCTAssertEqual(try XCTUnwrap(depth("around 40 feet deep")).middle, 12.2, accuracy: 0.5); XCTAssertNil(size("around 40 feet deep"))
        XCTAssertNotNil(size("30 cm fish at 20 m")); XCTAssertEqual(try XCTUnwrap(depth("30 cm fish at 20 m")).middle, 20, accuracy: 0.5)
    }

    // MARK: Places and behaviour

    func testHabitatAndBehaviour() {
        for (text, fact) in [("sticking out of a hole", "does:hiding"), ("sleeping under a rock", "does:resting"), ("buried in the sand", "does:burrowing"), ("swimming in a massive school", "does:schooling"), ("hovering above the reef", "does:hovering"),
                             ("crawling over coral", "does:crawling"), ("living in an anemone", "in:anemone"), ("walking along the bottom", "does:crawling"), ("hiding in the rocks", "does:hiding"), ("floating vertically", "does:vertical"), ("cleaning another fish", "does:cleaning")] {
            assertReads(text, [fact])
        }
        func certainty(_ text: String) -> Double { parse(text).observations.first { $0.kind == .habitat("anemone") }?.certainty ?? 0 }
        XCTAssertLessThan(certainty("fish near an anemone"), certainty("fish in an anemone"), "near is weaker than in")
        XCTAssertFalse(facts("following a turtle").contains("group:turtle"), "the other animal isn't the subject")
    }

    /// Everyday words divers use that weren't read before CC-007G.
    func testEverydayWordsForMarkingsAndHalves() {
        assertReads("silver fish with yellow strips down its side", ["yellow stripes/horizontal"])
        assertReads("two dark smudges near the tail", ["2 dark patches@tail"])
        assertReads("small fish with orange smears", ["orange patches"])
        assertReads("peppered with black specks", ["black spots"])
        assertReads("a stripe running from its nose to its tail", ["stripes/horizontal"])
        assertReads("flat fish on the sand with both its eyes facing up", ["eyesOneSide"])
        assertReads("purple in front and yellow behind", ["purple@front", "yellow@rear"], not: ["purple@body", "yellow@body"])
        assertReads("black in front, white at the back", ["black@front", "white@rear"])
        // The same words about something else.
        assertReads("black bar in front of the tail", [], not: ["black@front"])
        assertReads("a white fish in front of the reef with another behind", ["white@body"], not: ["white@front"])
        assertReads("yellow back and white belly", ["yellow@back", "white@belly"])
    }

    /// Every "Add Details" option must still be read as an observation by this parser.
    func testEveryAddDetailsPhraseIsRead() {
        for (dimension, options) in RefinementQuestions.options { for option in options { XCTAssertFalse(parse(option.phrase).observations.isEmpty, "\(dimension) \(option.key)") } }
        for band in SearchRefinement.SizeBand.allCases { XCTAssertNotNil(size(band.rawValue)) }
    }
}
