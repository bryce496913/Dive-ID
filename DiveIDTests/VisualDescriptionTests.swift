import XCTest
@testable import DiveID

/// The visual builder's choices: what each means to the engine, how they join a written note and
/// follow-up answers, and what is stored. `VisualIdentificationEvaluationTests` runs whole visits.
@MainActor
final class VisualDescriptionTests: XCTestCase {
    private let engine = EvidenceIdentificationEngine()
    private static var pack: OfflineIdentificationPack?
    private func global() async throws -> OfflineIdentificationPack {
        if let pack = Self.pack { return pack }
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        Self.pack = pack
        return pack
    }
    private func search(_ visual: VisualDescription, note: String = "", guided: [GuidedAnswer] = []) async throws -> (trace: EvidenceIdentificationEngine.Trace, guidance: RefinementGuidance) {
        var refinement = SearchRefinement(visual: visual); refinement.guided = guided
        return try await engine.guidedTrace(description: note, refinement: refinement, pack: global())
    }
    private func written(_ text: String) async throws -> EvidenceIdentificationEngine.Trace { try await engine.guidedTrace(description: text, refinement: nil, pack: global()).trace }
    private func read(_ text: String, _ visual: VisualDescription) -> ParsedDescription {
        RefinementReader.read(MarineObservationParser().parse(text), SearchRefinement(visual: visual), parser: MarineObservationParser()).parsed
    }
    private func parse(_ text: String) -> [DiverObservation.Kind] { MarineObservationParser().parse(text).observations.map(\.kind) }
    private func visual(_ change: (inout VisualDescription) -> Void) -> VisualDescription { var value = VisualDescription(); change(&value); return value }

    // MARK: The choices offered

    func testEveryChoiceIsPlainAndHasAMeaning() {
        for section in VisualDescription.Section.allCases where section != .colors {
            let options = VisualTraits.options(section)
            XCTAssertEqual(Set(options.map(\.key)).count, options.count, "\(section)")
            XCTAssertEqual(Set(options.map(\.label)).count, options.count, "\(section)")
            for option in options {
                XCTAssertLessThanOrEqual(option.label.count, 30, option.label)
                for term in ["dorsal", "caudal", "pectoral", "barbel", "compressed", "lateral", "peduncle", "truncate"] { XCTAssertFalse(option.label.lowercased().contains(term), option.label) }
                if section != .markings { XCTAssertFalse(option.observations.isEmpty, option.label) }
                if let kinds = option.kinds { XCTAssertTrue(kinds.allSatisfy { key in VisualTraits.animals.contains { $0.key == key } }, option.label) }
                var chosen = VisualDescription(); chosen.toggle(option.key, in: section)
                XCTAssertTrue(chosen.hasChoice(section)); XCTAssertEqual(chosen.choices.count, 1)
                if section != .markings || !VisualTraits.needsColor(option.key) { XCTAssertTrue(chosen.hasEvidence, option.label) }
                chosen.toggle(option.key, in: section)
                XCTAssertTrue(chosen.isEmpty, "\(option.label) can be taken back")
            }
        }
        XCTAssertNil(VisualTraits.option("tail-straight", in: .features), "the records' word for it can't be trusted")
        // Tails are as reliable as the follow-up question about them, and no more.
        for key in VisualTraits.tailKeys { XCTAssertEqual(VisualTraits.option(key, in: .features)?.observations.first?.certainty, RefinementTopic.tailShape.choices.first?.observations.first?.certainty) }
    }

    func testEveryAnimalInTheCatalogueHasATile() async throws {
        let catalogue = Set(try await global().profiles.flatMap(\.categories))
        let named = Set(VisualTraits.animals.map(\.key))
        for (category, key) in ["fish": "fish", "eel": "eel", "shark": "shark", "ray": "ray", "seahorse": "seahorse", "turtle": "turtle", "crustacean": "crustacean", "octopus": "octopus", "squid": "squid", "mollusk": "mollusk", "jellyfish": "jellyfish", "sea urchin": "urchin", "sea cucumber": "cucumber", "worm": "worm"] {
            XCTAssertTrue(catalogue.contains(category), category); XCTAssertTrue(named.contains(key), key)
        }
    }

    /// A build offers an animal, and what only it can have, exactly when its catalogue has one.
    func testAnAnimalIsOfferedOnlyWhereTheCatalogueHasIt() async throws {
        let pack = try await global(), groups = ["star": "starfish", "anemone": "sea anemone", "hermit": "hermit crab", "slug": "sea slug", "mantis": "mantis shrimp"]
        XCTAssertEqual(VisualTraits.uncertainAnimals, Set(groups.keys))
        // Set 2 (CC-007J) is staged, so nudibranchs and mantis shrimps may still be missing here; the others are in.
        let all = SpeciesProfileIndex(pack: pack)
        XCTAssertEqual(VisualTraits.absentAnimals(from: pack.profiles), Set(groups.filter { all.groupSizes[$0.value] == nil }.keys))
        XCTAssertTrue(VisualTraits.absentAnimals(from: pack.profiles).isDisjoint(with: ["star", "anemone", "hermit"]))
        let approved = pack.profiles.filter { $0.review?.status == .verified }, index = SpeciesProfileIndex(pack: OfflineIdentificationPack(metadata: pack.metadata, profiles: approved))
        XCTAssertEqual(VisualTraits.absentAnimals(from: approved), Set(groups.filter { index.groupSizes[$0.value] == nil }.keys), "as the search sees it")
        for absent in [VisualTraits.uncertainAnimals, ["star"], ["anemone", "hermit"], []] as [Set<String>] {
            for section in VisualDescription.Section.allCases where section != .colors {
                let all = VisualTraits.options(section), needy = Set(all.filter { section == .animal ? absent.contains($0.key) : $0.kinds?.isSubset(of: absent) ?? false }.map(\.key))
                XCTAssertEqual(Set(VisualTraits.offered(section, for: [], without: absent, showsAll: true).map(\.key)), Set(all.map(\.key)).subtracting(needy), "\(section)")
                for animals in [["other"], ["crustacean"], ["fish"]] { XCTAssertTrue(Set(VisualTraits.offered(section, for: animals, without: absent).map(\.key)).isDisjoint(with: needy), "\(section)") }
            }
        }
        XCTAssertFalse(VisualTraits.offered(.features, for: ["star"], without: []).isEmpty)
    }

    func testANewAnimalIsAskedOnlyWhatItHas() {
        func features(_ animal: String) -> Set<String> { Set(VisualTraits.options(.features).filter { $0.suits([animal]) }.map(\.key)) }
        XCTAssertEqual(features("star"), ["fiveArms", "manyArms", "longArms", "shortArms", "cushion", "smoothSkin", "bumpy", "longSpines"])
        XCTAssertEqual(features("anemone"), ["longTentacles", "shortTentacles", "carpet", "feathery", "bubbleTips", "hostsFish", "hostsShrimp"])
        XCTAssertEqual(features("hermit"), ["oneBigClaw", "hairy", "carriesAnemone"], "never its borrowed shell")
        func parts(_ animal: String) -> [String] { VisualTraits.parts.filter { $0.suits([animal]) }.map(\.key) }
        XCTAssertEqual(parts("star"), ["body", "arms", "middle"]); XCTAssertEqual(parts("anemone"), ["body", "arms", "middle", "stalk"]); XCTAssertEqual(parts("hermit"), ["body", "head", "legs"])
        XCTAssertEqual(parts("fish"), ["body", "tail", "fins", "head"]); XCTAssertEqual(parts("urchin"), ["body", "head"], "as before")
        XCTAssertEqual(VisualTraits.places.filter { $0.suits(["star"]) }.map(\.key), ["arms", "middle"])
        // One number of arms, one shape of arms, one kind of tentacles.
        let star = visual { value in for key in ["fiveArms", "manyArms", "longArms", "cushion", "bumpy", "smoothSkin"] { value.toggle(key, in: .features) } }
        XCTAssertEqual(Set(star.features), ["manyArms", "cushion", "smoothSkin"])
        XCTAssertEqual(visual { $0.toggle("carpet", in: .features); $0.toggle("longTentacles", in: .features) }.features, ["longTentacles"])
    }

    func testAPictureOfASeaStarSaysWhatItsWordsSay() {
        let picture = visual { $0.toggle("star", in: .animal); $0.toggleColor("blue", part: "body"); $0.toggle("fiveArms", in: .features); $0.toggle("longArms", in: .features) }
        XCTAssertEqual(Set(picture.observations.map(\.kind)), Set(parse("blue starfish with five long arms")))
        XCTAssertTrue(picture.answered.isSuperset(of: [.animal, .armCount, .armShape, .bodyColor]))
        XCTAssertEqual(visual { $0.toggle("crustacean", in: .animal); $0.toggle("hermit", in: .animal) }.observations.map(\.kind), [.group("crustacean")])
    }

    func testColoursMeanWhatTheirWordsMean() {
        XCTAssertGreaterThanOrEqual(VisualTraits.colors.count, 17)
        // "Dark grey" is the one choice that says more than its words do: a record may call it grey or black.
        let dark = VisualTraits.color("darkGray")!.color
        XCTAssertEqual(dark.fit(ColorSet(.gray)), 1); XCTAssertEqual(dark.fit(ColorSet(.black)), 1)
        for color in VisualTraits.colors where color.key != "darkGray" {
            guard case .color(let written, _, _)? = parse("\(color.label.lowercased()) fish").first(where: { if case .color = $0 { return true }; return false }) else { XCTFail(color.label); continue }
            XCTAssertEqual(written, color.color, color.label)
        }
        for one in VisualTraits.colors { for other in VisualTraits.colors where one.key != other.key { XCTAssertNotEqual(one.color, other.color, "\(one.key) and \(other.key) would be two names for one choice") } }
    }

    // MARK: Relationships

    /// The five the brief names: the same colours in other places are other observations.
    func testColourRelationshipsStayApart() {
        let cases: [(VisualDescription, String)] = [
            (visual { $0.toggleColor("blue", part: "body"); $0.toggleColor("yellow", part: "tail") }, "blue body and yellow tail"),
            (visual { $0.toggleColor("yellow", part: "body"); $0.toggleColor("blue", part: "tail") }, "yellow body and blue tail"),
            (visual { $0.toggleColor("blue", part: "body"); $0.toggle("spots", in: .markings); $0.toggleMarkingColor("yellow", pattern: "spots") }, "blue body with yellow spots"),
            (visual { $0.toggleColor("blue", part: "body"); $0.toggle("stripes", in: .markings); $0.toggleMarkingColor("yellow", pattern: "stripes") }, "blue body with yellow stripes"),
            (visual { $0.toggleColor("blue", part: "body"); $0.toggleColor("yellow", part: "fins") }, "blue body and yellow fins"),
            (visual { $0.toggleColor("blue", part: "body"); $0.toggleColor("yellow", part: "body") }, "blue and yellow body"),
        ]
        XCTAssertEqual(Set(cases.map { Set($0.0.observations.map(\.kind)) }).count, cases.count, "no two are the same evidence")
        for (value, text) in cases { XCTAssertEqual(Set(value.observations.map(\.kind)), Set(parse(text)), text) }
    }

    func testTwoColoursAreBothUnlessTheDiverIsNotSure() throws {
        var value = visual { $0.toggleColor("blue", part: "body"); $0.toggleColor("green", part: "body") }
        XCTAssertEqual(value.observations.count, 2)
        XCTAssertEqual(value.choices.map(\.text), ["Body: Blue and green"])
        value.setEither(true, part: "body")
        XCTAssertEqual(value.observations.count, 1, "one colour that could be either")
        XCTAssertEqual(value.choices.map(\.text), ["Body: Blue or green"])
        guard case .color(let either, .body, false)? = value.observations.first?.kind else { return XCTFail() }
        for color in [MarineColor.blue, .green] { XCTAssertEqual(either.fit(ColorSet(color)), 1, "a record with either fits") }
        XCTAssertLessThan(either.fit(ColorSet(.red)), 0.5)
        value.toggleColor("green", part: "body")
        XCTAssertEqual(value.colors["body"], .init(colors: ["blue"]), "one colour is no longer a choice between two")
    }

    func testColourLimitAndRemoval() {
        var value = VisualDescription()
        for key in ["red", "blue", "green"] { XCTAssertTrue(value.toggleColor(key, part: "body")) }
        XCTAssertFalse(value.toggleColor("white", part: "body"), "a fourth is refused, not swapped")
        XCTAssertEqual(value.colors["body"]?.colors, ["red", "blue", "green"])
        value.remove(.color(part: "body")); XCTAssertTrue(value.isEmpty)
    }

    // MARK: The same evidence as words

    func testChoicesAndWordsGiveTheSameEvidenceAndMatches() async throws {
        let pairs: [(String, VisualDescription)] = [
            ("Blue fish with a yellow tail", visual { $0.toggle("fish", in: .animal); $0.toggleColor("blue", part: "body"); $0.toggleColor("yellow", part: "tail") }),
            ("Yellow fish with black vertical stripes", visual { $0.toggle("fish", in: .animal); $0.toggleColor("yellow", part: "body"); $0.toggle("bars", in: .markings); $0.toggleMarkingColor("black", pattern: "bars") }),
            ("Grey shark with white spots, 5 m long", visual { $0.toggle("shark", in: .animal); $0.toggleColor("gray", part: "body"); $0.toggle("spots", in: .markings); $0.toggleMarkingColor("white", pattern: "spots"); $0.setLength(.init(value: 5, unit: .metres)) }),
            ("Brown octopus the size of my arm", visual { $0.toggle("octopus", in: .animal); $0.toggleColor("brown", part: "body"); $0.toggle("arm", in: .size) }),
            ("Fish smaller than my finger, at 60 ft", visual { $0.toggle("fish", in: .animal); $0.toggle("tiny", in: .size); $0.setDepth(.init(value: 60, unit: .feet)) }),
        ]
        for (text, value) in pairs {
            let words = try await written(text), chosen = try await search(value).trace
            func evidence(_ parsed: ParsedDescription) -> Set<String> { Set(parsed.observations.map { "\($0.kind)|\($0.isPresent)|\($0.certainty)" }) }
            XCTAssertEqual(evidence(chosen.parsed), evidence(words.parsed), text)
            XCTAssertEqual(chosen.result.assessment?.level, words.result.assessment?.level, text)
        }
    }

    func testNothingIsPassedOffAsWritten() async throws {
        let (trace, guidance) = try await search(visual { $0.toggle("shark", in: .animal); $0.toggle("spots", in: .markings) })
        XCTAssertTrue(trace.parsed.wordingQuery.isEmpty, "choices aren't turned into a sentence")
        XCTAssertTrue(guidance.described.observations.isEmpty, "and aren't listed as the diver's words")
    }

    // MARK: Empty, unsure and plain

    func testEmptyUnsureAndPlainAreNotEvidence() async throws {
        XCTAssertTrue(VisualDescription().isEmpty); XCTAssertFalse(VisualDescription().hasEvidence)
        let nothing = try await search(VisualDescription()).trace
        XCTAssertEqual(nothing.result.assessment?.level, .insufficientInformation); XCTAssertTrue(nothing.result.candidates.isEmpty)

        var value = visual { $0.toggle("fish", in: .animal); $0.toggleColor("orange", part: "body"); $0.toggle("reef", in: .habitat) }
        let before = try await search(value).trace.result.candidates.map(\.profile.id)
        value.togglePlain()
        for section in [VisualDescription.Section.shape, .features, .size, .behavior, .depth] { value.toggleUnsure(section) }
        XCTAssertFalse(value.isEmpty)
        let (after, guidance) = try await search(value)
        XCTAssertEqual(after.result.candidates.map(\.profile.id), before, "no absence and no doubt is held against a species")
        for topic in [RefinementTopic.markings, .shape, .size, .activity, .company, .depth, .tailShape, .spines, .animal, .bodyColor] { XCTAssertFalse(guidance.ranked.contains { $0.topic == topic }, "\(topic) was settled in the builder") }
    }

    func testUnsureAndChoicesReplaceEachOther() {
        var value = visual { $0.toggle("sand", in: .habitat); $0.toggleUnsure(.habitat) }
        XCTAssertEqual(value.habitats, []); XCTAssertEqual(value.unsure, [.habitat])
        value.toggle("reef", in: .habitat); XCTAssertEqual(value.unsure, []); XCTAssertEqual(value.habitats, ["reef"])
        value.toggle("spots", in: .markings); value.togglePlain()
        XCTAssertEqual(value.markings, []); XCTAssertTrue(value.isPlain)
        value.toggle("net", in: .markings); XCTAssertFalse(value.isPlain)
    }

    func testOneTailOneCompanyAndOneSize() {
        var value = visual { $0.toggle("tail-forked", in: .features); $0.toggle("tail-rounded", in: .features); $0.toggle("alone", in: .behavior); $0.toggle("group", in: .behavior); $0.toggle("hovering", in: .behavior) }
        XCTAssertEqual(value.features, ["tail-rounded"]); XCTAssertEqual(value.behaviors, ["group", "hovering"])
        value.toggle("hand", in: .size); value.setLength(.init(value: 20, unit: .centimetres))
        XCTAssertNil(value.size); XCTAssertTrue(value.choices.map(\.text).contains("About 20 cm long"))
        value.toggle("finger", in: .size); XCTAssertNil(value.length)
        value.toggle("deep", in: .depth); value.setDepth(.init(value: 12, unit: .metres)); XCTAssertNil(value.depthBand)
    }

    func testClearingASectionLeavesTheRest() {
        var value = visual { $0.toggle("fish", in: .animal); $0.toggleColor("blue", part: "body"); $0.toggle("spots", in: .markings); $0.toggle("reef", in: .habitat) }
        value.clear(.markings); XCTAssertEqual(value.choices.map(\.section), [.animal, .colors, .habitat])
        value.remove(.option(.habitat, "reef")); XCTAssertEqual(value.choices.map(\.section), [.animal, .colors])
        for section in VisualDescription.Section.allCases { value.clear(section) }
        XCTAssertTrue(value.isEmpty)
    }

    // MARK: Animals

    func testSeveralAnimalsSayOnlyWhatTheyShare() {
        func groups(_ keys: String...) -> [DiverObservation.Kind] { VisualTraits.animalObservations(keys).map(\.kind) }
        XCTAssertEqual(groups("fish", "eel"), [.group("fish")], "“fish” never rules out an eel")
        XCTAssertEqual(groups("shark", "ray"), [.group(MarineGroups.sharkOrRay)])
        XCTAssertEqual(groups("octopus", "squid"), [.group(MarineGroups.notFish)])
        XCTAssertEqual(groups("fish", "octopus"), [], "nothing in common")
        XCTAssertEqual(groups("eel"), [.shape(.serpentine)])
    }

    func testChoicesThatDontSuitTheAnimalAreKeptAsideAndComeBack() {
        var value = visual { $0.toggle("fish", in: .animal); $0.toggle("tall", in: .shape); $0.toggle("humpHead", in: .features); $0.toggleColor("blue", part: "body"); $0.toggleColor("yellow", part: "tail") }
        let full = value.observations
        XCTAssertEqual(full.count, 5)
        value.toggle("fish", in: .animal); value.toggle("crustacean", in: .animal)
        XCTAssertEqual(value.choices.filter(\.isSetAside).map(\.text), ["Tall and thin, like a plate", "Tail: Yellow", "Hump on the forehead"])
        XCTAssertEqual(value.observations.count, 2, "crustacean and a blue body")
        XCTAssertFalse(value.summaryLines.contains { $0.contains("Tail") }, "a saved sighting lists what was used")
        value.toggle("crustacean", in: .animal); value.toggle("fish", in: .animal)
        XCTAssertEqual(value.observations, full, "nothing was lost")
    }

    func testOffersFollowTheAnimal() {
        func labels(_ section: VisualDescription.Section, _ animals: [String]) -> Set<String> { Set(VisualTraits.offered(section, for: animals, without: []).map(\.key)) }
        XCTAssertEqual(labels(.shape, ["crustacean"]), ["crab", "lobster", "shrimp"])
        XCTAssertEqual(labels(.shape, ["ray"]), ["flat", "guitar", "roundDisc", "diamondDisc", "wideDisc"])
        XCTAssertEqual(labels(.shape, ["turtle"]), [], "a turtle has no choice of shapes")
        XCTAssertTrue(labels(.features, ["crustacean"]).isSuperset(of: ["claws", "antennae"]))
        XCTAssertTrue(labels(.features, ["crustacean"]).isDisjoint(with: VisualTraits.tailKeys))
        XCTAssertFalse(labels(.features, ["ray"]).contains("tail-forked"))
        XCTAssertTrue(labels(.shape, []).contains("tall")); XCTAssertTrue(VisualTraits.hidesMore(.features, for: [], without: []))
        XCTAssertEqual(VisualTraits.offered(.shape, for: [], without: [], showsAll: true).count, VisualTraits.shapes.count)
        for animal in VisualTraits.animals where animal.key != "other" { XCTAssertFalse(VisualTraits.offered(.features, for: [animal.key], without: []).isEmpty && ["fish", "shark", "ray", "eel", "crustacean", "turtle"].contains(animal.key)) }
    }

    func testANarrowerShapeSaysTheAnimalOnce() {
        let value = visual { $0.toggle("crustacean", in: .animal); $0.toggle("crab", in: .shape) }
        XCTAssertEqual(value.observations.map(\.kind), [.group("crab")])
        XCTAssertEqual(visual { $0.toggle("eel", in: .animal); $0.toggle("snake", in: .shape) }.observations.count, 1)
    }

    // MARK: Markings

    /// The same colours by words, by choices and by both: the same evidence, order and confidence,
    /// each part named once in the explanation, and no question about a part that was given.
    func testColourRelationshipsAreTheSameByEveryMethod() async throws {
        func fish(_ change: (inout VisualDescription) -> Void) -> VisualDescription { visual { $0.toggle("fish", in: .animal); change(&$0) } }
        let pairs: [(String, VisualDescription, RefinementTopic)] = [
            ("Yellow fish", fish { $0.toggleColor("yellow", part: "body") }, .bodyColor),
            ("Yellow fish with a blue tail", fish { $0.toggleColor("yellow", part: "body"); $0.toggleColor("blue", part: "tail") }, .tailColor),
            ("Blue fish with a yellow tail", fish { $0.toggleColor("blue", part: "body"); $0.toggleColor("yellow", part: "tail") }, .tailColor),
            ("Black fish with yellow fins", fish { $0.toggleColor("black", part: "body"); $0.toggleColor("yellow", part: "fins") }, .finColor),
            ("White fish with a yellow head", fish { $0.toggleColor("white", part: "body"); $0.toggleColor("yellow", part: "head") }, .headColor),
            ("White fish with yellow vertical bars", fish { $0.toggleColor("white", part: "body"); $0.toggle("bars", in: .markings); $0.toggleMarkingColor("yellow", pattern: "bars") }, .stripeColor),
            ("Blue fish with yellow spots", fish { $0.toggleColor("blue", part: "body"); $0.toggle("spots", in: .markings); $0.toggleMarkingColor("yellow", pattern: "spots") }, .spotColor),
            ("Yellow fish with one black spot at the base of its tail", fish { $0.toggleColor("yellow", part: "body"); $0.toggle("spots", in: .markings); $0.toggleMarkingColor("black", pattern: "spots"); $0.update("spots") { $0.place = "tailBase"; $0.count = "one" } }, .spotPlace),
        ]
        for (text, value, topic) in pairs {
            let words = try await written(text), choices = try await search(value), both = try await search(value, note: text)
            func evidence(_ trace: EvidenceIdentificationEngine.Trace) -> Set<String> { Set(trace.parsed.observations.map { "\($0.kind)|\($0.isPresent)|\($0.certainty)|\($0.extent)" }) }
            XCTAssertEqual(evidence(both.trace), evidence(words), text)
            XCTAssertEqual(both.trace.result.candidates.map(\.profile.id), words.result.candidates.map(\.profile.id), text)
            XCTAssertEqual(both.trace.result.candidates.first?.score, words.result.candidates.first?.score, text)
            XCTAssertEqual(evidence(choices.trace), evidence(words), text)
            // Written words can also hint at a name ("yellow tail" is part of several); a tapped colour never does.
            func seen(_ trace: EvidenceIdentificationEngine.Trace) -> [Int: Double] {
                Dictionary(uniqueKeysWithValues: trace.compared.map { item in (item.index, (item.contributions.filter { $0.kind != .name }.reduce(0) { $0 + $1.value } * 1000).rounded()) })
            }
            XCTAssertEqual(seen(choices.trace), seen(words), text)
            for match in both.trace.ranked.prefix(5) {
                let said = match.contributions.map(\.summary)
                XCTAssertEqual(Set(said).count, said.count, "\(text): something is counted twice: \(said)")
            }
            XCTAssertNotEqual(choices.guidance.question?.topic, topic, text); XCTAssertNotEqual(both.guidance.question?.topic, topic, text)
        }
    }

    func testMarkingDetails() {
        var value = visual { $0.toggle("spots", in: .markings) }
        value.toggleMarkingColor("black", pattern: "spots"); value.update("spots") { $0.place = "tailBase"; $0.count = "one" }
        XCTAssertEqual(value.choices.map(\.text), ["Black spots (one), near the tail"])
        guard case .pattern(.spots, let colors, .tailBase?, nil, let count?)? = value.observations.first?.kind else { return XCTFail() }
        XCTAssertEqual(colors.count, 1); XCTAssertTrue(count.contains(1)); XCTAssertFalse(count.contains(4))
        // Edges and masks are a colour on a part.
        var edge = visual { $0.toggle("finEdge", in: .markings) }
        XCTAssertTrue(edge.observations.isEmpty); XCTAssertTrue(VisualTraits.needsColor("finEdge"))
        edge.toggleMarkingColor("white", pattern: "finEdge")
        guard case .color(_, .fins, true)? = edge.observations.first?.kind else { return XCTFail() }
        for (key, orientation) in [("bars", PatternOrientation.vertical), ("lines", .horizontal), ("diagonal", .diagonal), ("rings", .ring)] {
            guard case .pattern(.stripes, _, _, let found, _)? = visual({ $0.toggle(key, in: .markings) }).observations.first?.kind else { XCTFail(key); continue }
            XCTAssertEqual(found, orientation)
        }
    }

    // MARK: With a written note

    func testANoteAndChoicesThatAgreeCountOnce() async throws {
        let value = visual { $0.toggle("shark", in: .animal); $0.toggle("spots", in: .markings); $0.toggleMarkingColor("white", pattern: "spots") }
        let both = read("Shark with white spots", value)
        XCTAssertEqual(both.observations.count, 2); XCTAssertTrue(both.conflicts.isEmpty)
        let alone = try await written("Shark with white spots"), together = try await search(value, note: "Shark with white spots").trace
        XCTAssertEqual(together.result.candidates.map(\.profile.id), alone.result.candidates.map(\.profile.id))
        XCTAssertEqual(together.result.candidates.first?.score, alone.result.candidates.first?.score, "saying it twice makes nothing surer")
    }

    func testANoteAndChoicesAddUp() {
        let parsed = read("Small fish under a ledge", visual { $0.toggleColor("blue", part: "body"); $0.toggleColor("yellow", part: "body"); $0.toggleColor("yellow", part: "tail") })
        XCTAssertTrue(parsed.conflicts.isEmpty, "\(parsed.conflicts)")
        XCTAssertEqual(parsed.observations.filter { if case .color = $0.kind { return true }; return false }.count, 3)
    }

    func testAChoiceIsUsedOverANoteThatContradictsIt() {
        let parsed = read("A red shark", visual { $0.toggle("octopus", in: .animal) })
        XCTAssertEqual(parsed.observations.compactMap { if case .group(let id) = $0.kind { return id }; return nil }, ["octopus"])
        XCTAssertEqual(parsed.conflicts.count, 1); XCTAssertEqual(parsed.conflicts.first?.isSettled, false)
        // "Crab" and "crab, lobster or shrimp" agree, whichever was written.
        XCTAssertEqual(read("a crab", visual { $0.toggle("crustacean", in: .animal) }).observations.map(\.kind), [.group("crab")])
        XCTAssertEqual(read("a fish", visual { $0.toggle("eel", in: .animal) }).conflicts, [])
    }

    // MARK: With follow-up questions

    /// A cave counts as hiding and a mask as a head colour, but the diver has said where it was
    /// and what markings it had.
    func testAChoiceAnswersItsOwnSectionsQuestionWhateverItCountsAs() {
        for option in VisualTraits.habitats { var value = VisualDescription(); value.toggle(option.key, in: .habitat); XCTAssertTrue(value.answered.contains(.place), option.key) }
        for option in VisualTraits.markings { var value = VisualDescription(); value.toggle(option.key, in: .markings); XCTAssertTrue(value.answered.contains(.markings), option.key) }
        for option in VisualTraits.shapes { var value = VisualDescription(); value.toggle(option.key, in: .shape); XCTAssertTrue(value.answered.contains(.shape), option.key) }
        for option in VisualTraits.animals { var value = VisualDescription(); value.toggle(option.key, in: .animal); XCTAssertTrue(value.answered.contains(.animal), option.key) }
        for option in VisualTraits.behaviors { var value = VisualDescription(); value.toggle(option.key, in: .behavior); XCTAssertTrue(value.answered.contains(VisualTraits.companyKeys.contains(option.key) ? .company : .activity), option.key) }
        var value = VisualDescription()
        value.toggle("fish", in: .animal); value.toggle("tall", in: .shape); value.toggle("fish", in: .animal); value.toggle("crustacean", in: .animal)
        XCTAssertFalse(value.answered.contains(.shape), "set aside, so it may be asked")
    }

    func testQuestionsAlreadyAnsweredAreNotAsked() async throws {
        let value = visual { $0.toggle("fish", in: .animal); $0.toggle("tall", in: .shape); $0.toggleColor("yellow", part: "body"); $0.toggle("spots", in: .markings); $0.toggle("hand", in: .size); $0.toggle("reef", in: .habitat) }
        XCTAssertTrue(value.answered.isSuperset(of: [.animal, .shape, .bodyColor, .markings, .size, .place]))
        let guidance = try await search(value).guidance
        XCTAssertTrue(value.answered.isDisjoint(with: guidance.ranked.map(\.topic)))
        XCTAssertNotNil(guidance.question)
    }

    func testAFollowUpAnswerCorrectsAChoiceAndIsReported() async throws {
        let value = visual { $0.toggle("fish", in: .animal); $0.toggleColor("blue", part: "body") }
        let (trace, _) = try await search(value, guided: [.init(.tailColor, .option("yellow"), offered: ["yellow", "black"])])
        XCTAssertEqual(Set(trace.parsed.observations.map(\.kind)), Set(visual { $0.toggle("fish", in: .animal); $0.toggleColor("blue", part: "body"); $0.toggleColor("yellow", part: "tail") }.observations.map(\.kind)), "an answer means what the choice means")
    }

    func testChangingAChoiceNamesTheAnswersItReplaces() {
        let old = visual { $0.toggle("fish", in: .animal) }
        var new = old; new.toggleColor("yellow", part: "tail")
        XCTAssertEqual(new.changedTopics(from: old), [.tailColor])
        XCTAssertEqual(old.changedTopics(from: new), [], "taking a choice back leaves an answer")
        new.toggleUnsure(.size); XCTAssertTrue(new.changedTopics(from: old).contains(.size))
    }

    // MARK: Storage

    func testOnlyChoicesAreStoredAndOldFilesStillOpen() throws {
        let value = visual {
            $0.toggle("fish", in: .animal); $0.toggle("tall", in: .shape); $0.toggleColor("blue", part: "body"); $0.toggleColor("green", part: "body"); $0.setEither(true, part: "body")
            $0.toggle("spots", in: .markings); $0.toggleMarkingColor("black", pattern: "spots"); $0.setLength(.init(value: 8, unit: .inches)); $0.setDepth(.init(value: 12, unit: .metres)); $0.toggleUnsure(.behavior)
        }
        let refinement = SearchRefinement(visual: value), data = try JSONEncoder().encode(refinement)
        XCTAssertEqual(try JSONDecoder().decode(SearchRefinement.self, from: data), refinement)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("tall and thin"), "keys, not wording")
        let before = SearchRefinement(answers: [.markings: .values(["spots"])])
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(before), as: UTF8.self).contains("visual"), "files without choices are written as before")
        XCTAssertNil(try JSONDecoder().decode(SearchRefinement.self, from: JSONEncoder().encode(before)).visual)
        // A key from a later version is shown as it is and never read as evidence.
        let later = try JSONDecoder().decode(VisualDescription.self, from: Data(#"{"animals":["kraken"],"features":["glow"],"unsure":["weather"],"colors":{"wing":{"colors":["ultraviolet"],"isEither":false}}}"#.utf8))
        XCTAssertFalse(later.hasEvidence); XCTAssertEqual(later.choices.map(\.text), ["kraken", "glow"])
    }

    func testVisualChoicesCountAsRefinementWithoutBeingAnAnswer() {
        let refinement = SearchRefinement(visual: visual { $0.toggle("ray", in: .animal) })
        XCTAssertFalse(refinement.isEmpty); XCTAssertTrue(refinement.hasEvidence); XCTAssertTrue(refinement.summaryLines.isEmpty)
        XCTAssertEqual(refinement.visual?.summaryLines, ["Animal: Ray"])
        XCTAssertTrue(SearchRefinement(visual: VisualDescription()).isEmpty)
    }
}
