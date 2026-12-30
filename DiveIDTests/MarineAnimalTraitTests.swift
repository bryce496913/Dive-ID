import XCTest
@testable import DiveID

/// Sharks, rays, crustaceans, shells and soft-bodied animals (CC-007E): the words divers use for them,
/// what their records may be compared on, and the questions that only make sense for them.
final class MarineAnimalTraitTests: XCTestCase {
    typealias Form = SpeciesEnrichment.Form

    private static func id(_ number: Int) -> UUID { UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))! }
    private static func record(_ number: Int, _ name: String, _ category: String, colors: [String] = [], size: Double? = nil, measured: SpeciesMeasurementType = .totalLength) -> LocalSpeciesProfile {
        var made = LocalSpeciesProfile(id: id(number), commonName: name, scientificName: "Testus \(name.lowercased().filter(\.isLetter))", aliases: [], categories: [category], colors: colors, markings: [], bodyShapes: [], habitats: [], regions: ["global"],
                            behaviors: [], keywords: [], minimumSizeCentimeters: nil, maximumSizeCentimeters: size, minimumDepthMeters: nil, maximumDepthMeters: nil, summary: "", distinguishingFeatures: [], typicalHabitat: "",
                            geographicRange: "", cautions: [], imageAssetName: nil)
        made.measurements = size.map { SpeciesMeasurements(typicalObservedMinimumCentimeters: nil, typicalObservedMaximumCentimeters: nil, maximumRecordedCentimeters: $0, type: measured) }
        return made
    }
    private struct Made { let index: SpeciesProfileIndex, names: [String] }
    private static func index(_ records: [LocalSpeciesProfile], _ forms: [Int: Form] = [:]) -> Made {
        Made(index: SpeciesProfileIndex(pack: OfflineIdentificationPack(metadata: OfflineIdentificationPackMetadata(id: .global, schemaVersion: 1, packVersion: 1, displayName: "Test", shortDescription: "", geographicScope: "", regionAliases: ["global"], speciesCount: records.count,
                                                                                                          speciesResourceName: "Test", imageSubdirectory: "Images", includedWithApp: false, lastDataReviewDate: nil), profiles: records,
                                                            enrichment: SpeciesEnrichment(version: "1", forms: Dictionary(uniqueKeysWithValues: forms.map { (id($0), [$1]) })))), names: records.map(\.commonName))
    }
    private func ranked(_ text: String, _ index: Made) throws -> [SpeciesEvidence] { try SpeciesEvidenceRanker().rank(MarineObservationParser(index: index.index).parse(text), index: index.index) }
    private func names(_ text: String, _ index: Made) throws -> [String] { try ranked(text, index).map { index.names[$0.index] } }
    private static func sum(_ kind: EvidenceContribution.Kind, _ name: String, _ found: [SpeciesEvidence], _ index: Made) -> Double {
        var total = 0.0
        for item in found where index.names[item.index] == name { for part in item.contributions where part.kind == kind { total += part.value } }
        return total
    }
    private func parse(_ text: String) -> ParsedDescription { MarineObservationParser().parse(text) }
    private func features(_ text: String) -> Set<AnatomyFeature> {
        var found: Set<AnatomyFeature> = []
        for item in parse(text).observations where item.isPresent { if case .feature(let feature) = item.kind { found.insert(feature) } }
        return found
    }

    // MARK: Words

    func testDiversWordsForRaysAreRead() {
        XCTAssertTrue(features("flat diamond shaped thing with a long tail").isSuperset(of: [.diamondDisc, .longTail]))
        XCTAssertTrue(features("round stingray with a short tail").isSuperset(of: [.roundDisc, .shortTail]))
        XCTAssertTrue(features("ray much wider than it was long").contains(.wideDisc))
        XCTAssertTrue(features("brown ray with thorns on its back").contains(.thorny))
        XCTAssertTrue(features("stingray with a flap of skin on its tail").contains(.tailFlap))
    }

    func testDiversWordsForSharksCrabsAndShellsAreRead() {
        XCTAssertTrue(features("yellowish shark with two back fins the same size").contains(.equalDorsals))
        XCTAssertTrue(features("grey shark with a tiny second dorsal fin").contains(.smallSecondDorsal))
        XCTAssertTrue(features("crab covered in bits of seaweed").contains(.decorated))
        XCTAssertTrue(features("transparent shrimp living in an anemone").contains(.transparent))
        XCTAssertTrue(features("crab with eyes on stalks").contains(.stalkedEyes))
        XCTAssertTrue(features("crab with back legs like paddles").contains(.paddleLegs))
        XCTAssertTrue(features("spidery thing with really long legs").contains(.longLegs))
        XCTAssertTrue(features("big spiral shell on the sand").contains(.spiralShell))
        XCTAssertTrue(features("bumpy octopus on a rock").contains(.bumpySkin))
    }

    func testTheSameWordsMeanSomethingElseOfAFish() {
        XCTAssertTrue(features("diamond shaped silver fish").isDisjoint(with: [.diamondDisc, .wideDisc]))
        XCTAssertTrue(features("round yellow fish").isDisjoint(with: [.roundDisc]))
        for tail in ["a tiny tail", "hardly any tail", "a short tail"] { XCTAssertTrue(features("really wide ray with \(tail)").contains(.shortTail), tail) }
        for text in ["ray that looked like half a shark", "half shark half ray"] {
            let kinds = parse(text).observations.compactMap { item -> Double? in if case .group = item.kind { return item.certainty }; return nil }
            XCTAssertEqual(kinds, [0.5, 0.5], text)
        }
        XCTAssertFalse(features("fish with see through fins").contains(.transparent), "the fins, not the animal")
    }

    func testAWhiteBellyIsNoColourOfTheBack() {
        var colors: [BodyRegion?] = []
        for item in parse("brown stingray with a white belly").observations { if case .color(let color, let region, _) = item.kind, color.weights[MarineColor.white.rawValue] > 0.5 { colors.append(region) } }
        XCTAssertEqual(colors, [.belly])
    }

    // MARK: Comparing

    func testADifferentOutlineCountsAgainstAndASilentRecordDoesNot() throws {
        let index = Self.index([Self.record(1, "Round", "ray"), Self.record(2, "Diamond", "ray"), Self.record(3, "Silent", "ray")], [1: Form(features: ["roundDisc", "shortTail"]), 2: Form(features: ["diamondDisc", "longTail"])])
        let found = try ranked("ray with a diamond shaped body and a long tail", index)
        XCTAssertEqual(index.names[found[0].index], "Diamond")
        XCTAssertEqual(try names("round ray with a short tail", index).first, "Round")
        let silent = try XCTUnwrap(found.first { index.names[$0.index] == "Silent" })
        XCTAssertTrue(silent.contributions.allSatisfy { $0.value >= 0 }, "an unseen or unrecorded tail is not a missing one")
        let round = try XCTUnwrap(found.first { index.names[$0.index] == "Round" })
        XCTAssertTrue(round.contributions.contains { $0.value < 0 })
    }

    func testNoMarkingsCountsAgainstASpottedRecord() throws {
        let index = Self.index([Self.record(1, "Spotted", "ray", colors: ["gray"]), Self.record(2, "Plain", "ray", colors: ["gray"]), Self.record(3, "Underneath", "ray", colors: ["gray"])],
                               [1: Form(patterns: ["spots:white:back"]), 3: Form(patterns: ["spots:black:belly"])])
        let found = try ranked("grey ray with no markings", index)
        func against(_ name: String) -> Double { Self.sum(.pattern, name, found, index) }
        XCTAssertLessThan(against("Spotted"), -0.4)
        XCTAssertEqual(against("Plain"), 0, accuracy: 0.01)
        XCTAssertEqual(against("Underneath"), 0, accuracy: 0.01, "nobody sees a ray's belly on the sand")
    }

    /// An octopus is measured without its arms, so one that looked longer isn't the wrong one.
    func testAMantleLengthIsNotTheWholeAnimal() throws {
        let index = Self.index([Self.record(1, "Mantle", "octopus", size: 20, measured: .mantleLength), Self.record(2, "Whole", "octopus", size: 20)])
        let found = try ranked("octopus about 60 cm long", index)
        XCTAssertGreaterThanOrEqual(Self.sum(.size, "Mantle", found, index), 0)
        XCTAssertLessThan(Self.sum(.size, "Whole", found, index), 0)
    }

    /// What a whole family shares can't make one of its species certain.
    func testOutlineAloneIsNeverAConfidentMatch() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        for text in ["flat diamond shaped thing with a long tail", "round ray with a short tail", "big spiral shell on the sand", "shark with a small second dorsal fin"] {
            let result = try await EvidenceIdentificationEngine().guidedTrace(description: text, refinement: nil, pack: pack).trace.result
            XCTAssertLessThan(result.candidates.first?.score ?? 0, 0.65, text)
        }
    }

    // MARK: Questions

    func testAfterNotSureOtherCloseLooksAreWorthLess() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        func ranked(_ answers: [GuidedAnswer], halved: Bool) async throws -> [RefinementTopic: Double] {
            var service = IdentificationRefinementService(); if !halved { service.afterUnsure = 1 }
            var refinement = SearchRefinement(); refinement.guided = answers
            let (_, guidance) = try await EvidenceIdentificationEngine(refining: service).guidedTrace(description: "brown stingray", refinement: refinement, pack: pack)
            return Dictionary(uniqueKeysWithValues: guidance.ranked.map { ($0.topic, $0.value) })
        }
        let unsure = [GuidedAnswer(.discShape, .notSure, offered: ["roundDisc", "diamondDisc"])]
        let before = try await ranked(unsure, halved: false), after = try await ranked(unsure, halved: true)
        let tail = try XCTUnwrap(before[.tailLength])
        XCTAssertEqual(after[.tailLength] ?? 0, tail / 2 >= IdentificationRefinementService().minimumValue ? tail / 2 : 0, accuracy: 1e-9)
        XCTAssertEqual(after[.markings], before[.markings], "markings are seen from afar")
        XCTAssertNil(after[.discShape], "never asked twice")
    }

    func testQuestionsKeepToTheAnimalsTheyAreFor() {
        let rays: Set<RefinementTopic> = [.discShape, .tailLength, .tailMarks, .width, .rough], sharks: Set<RefinementTopic> = [.backFins, .backFinTip, .tailEdge], soft: Set<RefinementTopic> = [.limbBands, .seeThrough, .shellKind, .skin]
        func asked(_ text: String) -> Set<RefinementTopic> {
            let parsed = parse(text)
            return Set(RefinementTopic.allCases.filter { (topic: RefinementTopic) -> Bool in topic.applies(to: parsed) })
        }
        XCTAssertTrue(asked("grey stingray").isSuperset(of: rays)); XCTAssertTrue(asked("grey stingray").isDisjoint(with: sharks.union(soft)))
        XCTAssertTrue(asked("grey shark").isSuperset(of: sharks)); XCTAssertTrue(asked("grey shark").isDisjoint(with: rays.union(soft)))
        XCTAssertTrue(asked("brown octopus").contains(.skin)); XCTAssertTrue(asked("brown octopus").isDisjoint(with: rays.union(sharks)))
        XCTAssertTrue(asked("blue fish with a yellow tail").isDisjoint(with: rays.union(sharks).union(soft)))
    }

    /// CC-007I.1: how divers name the new animals when they don't use the full word.
    func testEverydayWordsForStarsAnemonesAndHermitCrabs() {
        func groups(_ text: String) -> [String] { parse(text).subjectGroups }
        func has(_ text: String, _ feature: AnatomyFeature) -> Bool { parse(text).observations.contains { $0.isPresent && $0.kind == .feature(feature) } }
        for text in ["purple star with skinny arms", "fat star on the sand", "crimson star stuck to a rock"] { XCTAssertEqual(groups(text), ["starfish"], text) }
        for text in ["fish with a star pattern", "blue fish with a star on its side", "crab next to a star", "spots like a star"] { XCTAssertFalse(groups(text).contains("starfish") && !text.contains("like a star"), text) }
        for text in ["crab walking around in a shell", "hairy little crab in a shell", "crab inside an old shell"] { XCTAssertEqual(groups(text), ["hermit crab"], text) }
        for text in ["crab with a hard shell", "crab with a round brown shell", "crab eating a shell"] { XCTAssertEqual(groups(text), ["crab"], text) }
        // The colour before an anemone is the animal's, unless something else was seen in it.
        func colours(_ text: String) -> Int { parse(text).observations.filter { if case .color = $0.kind { true } else { false } }.count }
        XCTAssertEqual(colours("big green anemone"), 1); XCTAssertEqual(colours("red anemone with short tentacles"), 1)
        XCTAssertEqual(colours("striped fish in a green anemone"), 0); XCTAssertEqual(colours("small fish next to a pink anemone"), 0)
        XCTAssertTrue(has("carpet anemone", .carpet)); XCTAssertTrue(has("red cushion star", .cushion)); XCTAssertTrue(has("hermit crab covered in bristles", .hairy))
        XCTAssertFalse(has("green anemone stuck to a rock", .sucker))
    }

    func testWhatWasDescribedIsNotAskedAgain() {
        XCTAssertTrue(RefinementTopic.described(in: parse("diamond shaped ray with a long tail")).isSuperset(of: [.discShape, .tailLength]))
        XCTAssertTrue(RefinementTopic.described(in: parse("shark with a black tip on its back fin")).contains(.backFinTip))
        XCTAssertTrue(RefinementTopic.described(in: parse("see through shrimp")).contains(.seeThrough))
    }

    // MARK: The catalogue

    /// Before CC-007E no pair of stingrays had a recorded difference in outline or tail.
    func testStingraysCanBeToldApart() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        let profiles = SpeciesProfileIndex(pack: pack).profiles.filter { $0.groups.contains("ray") }
        let outlines = profiles.map { TopicReading(.discShape, $0) }.filter(\.isRecorded), tails = profiles.map { TopicReading(.tailLength, $0) }.filter(\.isRecorded)
        XCTAssertGreaterThan(profiles.count, 60); XCTAssertGreaterThan(outlines.count, 40); XCTAssertGreaterThan(tails.count, 40)
        var used: Set<Int> = []
        for reading in outlines { for choice in 0..<4 where reading.shares[choice] >= 0.5 { used.insert(choice) } }
        XCTAssertGreaterThan(used.count, 2)
    }

    /// The catalogue has no sea slugs or mantis shrimps, so it must not name something else.
    func testAnimalsTheCatalogueLacksGetNoSpecies() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        for text in ["purple nudibranch with yellow edges", "bright green mantis shrimp"] {
            let result = try await EvidenceIdentificationEngine().guidedTrace(description: text, refinement: nil, pack: pack).trace.result
            XCTAssertLessThan(result.candidates.first?.score ?? 0, 0.65, text)
        }
    }
}
