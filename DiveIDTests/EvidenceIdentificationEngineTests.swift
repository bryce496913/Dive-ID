import XCTest
@testable import DiveID

/// Profiles, ranking, contradictions, confidence, explanations and refinement, on small made-up
/// catalogues where the right answer follows from the records, and on the Global pack.
final class EvidenceIdentificationEngineTests: XCTestCase {
    private static func record(_ number: Int, _ name: String, colors: [String] = [], markings: [String] = [], shapes: [String] = [], features: [String] = [], category: String = "fish", size: Double? = nil,
                               depth: ClosedRange<Double>? = nil, habitats: [String] = [], behaviors: [String] = [], regions: [String] = ["global"], variants: [SpeciesAppearanceVariant] = []) -> LocalSpeciesProfile {
        LocalSpeciesProfile(id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!, commonName: name, scientificName: "Testus \(name.lowercased().filter(\.isLetter))", aliases: [], categories: [category], colors: colors, markings: markings,
                            bodyShapes: shapes, habitats: habitats, regions: regions, behaviors: behaviors, keywords: [], minimumSizeCentimeters: nil, maximumSizeCentimeters: size, minimumDepthMeters: depth?.lowerBound, maximumDepthMeters: depth?.upperBound,
                            summary: "", distinguishingFeatures: features, typicalHabitat: "", geographicRange: "", cautions: [], imageAssetName: nil, appearanceVariants: variants)
    }
    private static func pack(_ records: [LocalSpeciesProfile], version: Int = 1) -> OfflineIdentificationPack {
        OfflineIdentificationPack(metadata: OfflineIdentificationPackMetadata(id: .global, schemaVersion: 1, packVersion: version, displayName: "Test", shortDescription: "", geographicScope: "", regionAliases: ["global"], speciesCount: records.count,
                                                                             speciesResourceName: "Test", imageSubdirectory: "Images", includedWithApp: false, lastDataReviewDate: nil), profiles: records)
    }
    private let engine = EvidenceIdentificationEngine(store: SpeciesProfileIndexStore())

    private func order(_ text: String, _ records: [LocalSpeciesProfile]) async throws -> [String] {
        try ranked(text, records).map { records[$0.index].commonName }
    }
    private func evidence(_ text: String, _ record: LocalSpeciesProfile, among others: [LocalSpeciesProfile] = []) async throws -> SpeciesEvidence {
        try XCTUnwrap(ranked(text, [record] + others).first { $0.index == 0 })
    }
    /// The parser and ranker alone, whatever the engine would decide to answer.
    private func ranked(_ text: String, _ records: [LocalSpeciesProfile]) throws -> [SpeciesEvidence] {
        let index = SpeciesProfileIndex(pack: Self.pack(records))
        return try SpeciesEvidenceRanker().rank(MarineObservationParser(index: index).parse(text), index: index)
    }

    // MARK: Ranking

    func testColourInTheRightPlaceBeatsTheSameColoursSwapped() async throws {
        let blueYellowTail = Self.record(1, "Alpha", colors: ["blue", "yellow"], features: ["Yellow tail."]), yellowBlueTail = Self.record(2, "Beta", colors: ["blue", "yellow"], features: ["Blue tail."])
        let unknown = Self.record(3, "Gamma", colors: ["blue", "yellow"])
        let first = try await order("round blue fish with a yellow tail", [yellowBlueTail, unknown, blueYellowTail])
        XCTAssertEqual(first, ["Alpha", "Gamma", "Beta"], "right place, then unrecorded place, then the wrong place")
        let second = try await order("round yellow fish with a blue tail", [blueYellowTail, unknown, yellowBlueTail])
        XCTAssertEqual(second, ["Beta", "Gamma", "Alpha"])
    }

    func testARareTraitCountsForMoreThanACommonOne() async throws {
        let common = (10..<30).map { Self.record($0, "Common\($0)", colors: ["blue"]) }
        let both = Self.record(1, "Rare", colors: ["blue"], features: ["Long trailing dorsal filament."])
        let found = try await evidence("blue fish with a long trailing fin", both, among: common)
        let color = found.contributions.first { $0.kind == .color }?.value ?? 0, feature = found.contributions.first { $0.kind == .feature }?.value ?? 0
        XCTAssertGreaterThan(feature, color)
    }

    func testMissingDataIsNeitherForNorAgainst() async throws {
        let bare = Self.record(1, "Bare"), other = Self.record(2, "Other", colors: ["red"])
        let found = try await evidence("blue fish with a yellow tail and a round body, 30 cm long", bare, among: [other])
        XCTAssertTrue(found.contributions.allSatisfy { $0.value >= 0 }, "\(found.contributions)")
        XCTAssertFalse(found.unrecorded.isEmpty)
        let denied = try await evidence("striped fish with no yellow tail", bare, among: [other])
        XCTAssertTrue(denied.contributions.allSatisfy { $0.value >= 0 }, "silence isn't a contradiction")
    }

    func testSparseAndLongRecordsGetNoAdvantage() async throws {
        // Two records fit the description equally; one also lists much more.
        let short = Self.record(1, "Short", colors: ["blue"], features: ["Yellow tail."]), long = Self.record(2, "Long", colors: ["blue"], features: ["Yellow tail."], habitats: ["reef", "sand", "rubble"], behaviors: ["schooling", "hiding"])
        let a = try await evidence("blue fish with a yellow tail", short, among: [long]), b = try await evidence("blue fish with a yellow tail", long, among: [short])
        XCTAssertEqual(a.evidence, b.evidence, accuracy: 0.2)
    }

    func testRepeatedAndEquivalentWordsAreOneObservation() async throws {
        let fish = Self.record(1, "Fish", colors: ["blue"], markings: ["spots"])
        let once = try await evidence("blue spotted fish", fish), often = try await evidence("blue blue blue spotted fish with spots and dots, very spotty", fish)
        XCTAssertEqual(once.evidence, often.evidence, accuracy: 0.05)
    }

    // MARK: Contradictions

    func testContradictionsCountAgainstWithoutExcluding() async throws {
        let snake = Self.record(1, "Snake", colors: ["brown"], shapes: ["serpentine"]), disk = Self.record(2, "Disk", colors: ["brown"], shapes: ["disk"]), unknown = Self.record(3, "Unknown", colors: ["brown"])
        let ranking = try await order("brown snake-like fish", [disk, unknown, snake])
        XCTAssertEqual(ranking, ["Snake", "Unknown", "Disk"])
        let against = try await evidence("brown snake-like fish", disk, among: [snake, unknown])
        XCTAssertTrue(against.contributions.contains { $0.kind == .shape && $0.value < -0.3 })
        let striped = Self.record(4, "Striped", colors: ["brown"], markings: ["stripes"])
        let denied = try await evidence("brown fish with no stripes", striped, among: [unknown])
        XCTAssertTrue(denied.contributions.contains { $0.kind == .pattern && $0.value < 0 && $0.summary.hasPrefix("no ") })
    }

    func testAnExcludedKindOfAnimalDropsBelowOthers() async throws {
        let shark = Self.record(1, "Shark", colors: ["gray"], shapes: ["flat"], category: "shark"), ray = Self.record(2, "Ray", colors: ["gray"], shapes: ["flat"], category: "ray")
        let ranking = try await order("It wasn't a shark but had a flat grey body and wings", [shark, ray])
        XCTAssertEqual(ranking.first, "Ray")
    }

    func testACountOffByOneIsStillPlausible() async throws {
        let three = Self.record(1, "Three", colors: ["orange", "white"], features: ["Three white bars."]), other = Self.record(2, "Other", colors: ["orange"])
        let exact = try await evidence("orange fish with three white bars", three, among: [other]), near = try await evidence("orange fish with four white bars", three, among: [other]), far = try await evidence("orange fish with nine white bars", three, among: [other])
        XCTAssertGreaterThan(exact.evidence, near.evidence); XCTAssertGreaterThan(near.evidence, far.evidence); XCTAssertGreaterThan(near.evidence, 1)
    }

    func testSizeAndDepthAreTolerant() async throws {
        let fish = Self.record(1, "Fish", colors: ["blue"], size: 30, depth: 5...20), others = (2..<30).map { Self.record($0, "Other\($0)", colors: ["blue"], size: Double($0) * 8) }
        func value(_ text: String, _ kind: EvidenceContribution.Kind) async throws -> Double { try await evidence(text, fish, among: others).contributions.filter { $0.kind == kind }.reduce(0) { $0 + $1.value } }
        let fits = try await value("blue fish 25 cm long", .size), slightlyBig = try await value("blue fish 35 cm long", .size), huge = try await value("blue fish 3 metres long", .size)
        XCTAssertGreaterThan(fits, 0); XCTAssertGreaterThan(slightlyBig, -1); XCTAssertLessThan(huge, slightlyBig); XCTAssertGreaterThanOrEqual(huge, -3)
        let near = try await value("round blue fish at 22 m", .depth), far = try await value("round blue fish at 90 m", .depth)
        XCTAssertGreaterThanOrEqual(near, 0); XCTAssertLessThan(far, 0)
    }

    // MARK: Variants

    func testOneFormIsComparedNeverAMixture() async throws {
        let juvenile = SpeciesAppearanceVariant(id: "juvenile", lifeStage: .juvenile, colors: ["yellow"], markings: ["spots"], bodyShapes: [], minimumSizeCentimeters: nil, maximumSizeCentimeters: nil, description: "", distinguishingFeatures: [])
        let changing = Self.record(1, "Changing", colors: ["blue"], markings: ["stripes"], variants: [juvenile])
        let index = SpeciesProfileIndex(pack: Self.pack([changing]))
        XCTAssertEqual(index.profiles[0].appearances.count, 2)
        XCTAssertEqual(index.profiles[0].appearances[0].colors, ColorSet(.blue)); XCTAssertEqual(index.profiles[0].appearances[1].colors, ColorSet(.yellow))
        // Yellow with stripes is neither form: one of the two must not fit.
        let mixture = try await evidence("yellow striped fish", changing), real = try await evidence("yellow spotted fish", changing)
        XCTAssertGreaterThan(real.evidence, mixture.evidence)
        let young = try await engine.search(description: "small yellow juvenile with black spots", pack: Self.pack([changing, Self.record(2, "Other", colors: ["red"])]))
        XCTAssertEqual(young.candidates.first?.matchedAppearanceVariant?.lifeStage, .juvenile)
    }

    // MARK: Provenance

    func testTraitsKeepTheirSourceAndGroupKnowledgeIsMarked() {
        let index = SpeciesProfileIndex(pack: Self.pack([Self.record(1, "Yellowtail Tester", colors: ["blue"], features: ["White belly."], category: "ray")]))
        let look = index.profiles[0].appearances[0]
        XCTAssertTrue(look.regional.contains { $0.region == .tail && $0.source == .nameDerived })
        XCTAssertTrue(look.regional.contains { $0.region == .belly && $0.source == .recordText })
        XCTAssertFalse(index.profiles[0].features.contains(FeatureSet(.wings)), "what rays have isn't written into the species' own traits")
        XCTAssertTrue(index.profiles[0].groupFeatures.contains(FeatureSet(.wings)))
        XCTAssertLessThan(TraitSource.groupKnowledge.trust, TraitSource.nameDerived.trust); XCTAssertLessThan(TraitSource.nameDerived.trust, TraitSource.recordField.trust)
    }

    // MARK: Index

    func testTheIndexIsBuiltOncePerContentAndRebuiltWhenItChanges() async throws {
        let store = SpeciesProfileIndexStore(), engine = EvidenceIdentificationEngine(store: store)
        let first = Self.pack([Self.record(1, "Alpha", colors: ["blue"], features: ["Yellow tail."])])
        for _ in 0..<3 { _ = try await engine.search(description: "blue fish with a yellow tail", pack: first) }
        var builds = await store.builds; XCTAssertEqual(builds, 1)
        let changed = Self.pack([Self.record(1, "Alpha", colors: ["red"], features: ["Green tail."])], version: 2)
        let result = try await engine.search(description: "red fish with a green tail", pack: changed)
        builds = await store.builds; XCTAssertEqual(builds, 2); XCTAssertEqual(result.candidates.count, 1)
    }

    func testACancelledSearchStopsAndLeavesTheIndexUsable() async throws {
        let store = SpeciesProfileIndexStore(), engine = EvidenceIdentificationEngine(store: store), pack = try await Self.global()
        let task = Task { try await engine.search(description: "blue fish with a yellow tail", pack: pack) }
        task.cancel()
        do { _ = try await task.value; XCTFail("expected cancellation") } catch is CancellationError {}
        let result = try await engine.search(description: "blue fish with a yellow tail", pack: pack)
        XCTAssertFalse(result.candidates.isEmpty)
    }

    // MARK: Global catalogue

    private static func global() async throws -> OfflineIdentificationPack { try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global) }
    private func search(_ text: String) async throws -> DescriptionSearchResult { try await EvidenceIdentificationEngine().search(description: text, pack: Self.global()) }

    func testVagueDescriptionsAreNeverConfident() async throws {
        for text in ["fish", "blue", "small", "big fish", "something swimming", "blue fish", "it was big", "I saw a fish on the reef"] {
            let result = try await search(text)
            XCTAssertTrue(result.candidates.isEmpty, "\(text): \(result.candidates.first?.profile.commonName ?? "")")
            XCTAssertEqual(result.assessment?.level, .insufficientInformation, text)
        }
    }

    func testAnimalsTheCatalogueDoesNotHaveAreNotForced() async throws {
        for text in ["a green frog sitting on a leaf", "a dolphin jumping out of the water", "little colourful slug crawling on the reef", "red sneaker with white laces"] {
            let result = try await search(text)
            XCTAssertLessThan(result.candidates.first?.score ?? 0, 0.65, text)
        }
    }

    func testNamesStillFindTheirSpecies() async throws {
        for (text, name) in [("Zanclus cornutus", "Zanclus cornutus"), ("moorish idol", "Zanclus cornutus"), ("I think it was a green moray", "Gymnothorax funebris"), ("great barracuda", "Sphyraena barracuda"), ("whale shark", "Rhincodon typus")] {
            let result = try await search(text)
            XCTAssertEqual(result.candidates.first?.profile.scientificName, name, text)
        }
    }

    func testOneChangedClueChangesTheOrder() async throws {
        for (a, b) in [("Blue fish with a yellow tail", "Yellow fish with a blue tail"), ("Black fish with white vertical stripes", "Black fish with white horizontal stripes"), ("White fish with black spots", "White fish with no black spots, black stripes"),
                       ("Brown fish with a long narrow body", "Brown fish with a flat broad body"), ("Spotted fish swimming above the reef", "Spotted fish buried in the sand")] {
            let first = try await search(a), second = try await search(b)
            XCTAssertNotEqual(first.candidates.prefix(5).map(\.profile.id), second.candidates.prefix(5).map(\.profile.id), "\(a) / \(b)")
            XCTAssertNotEqual(first.assessment?.parsed.observations.map(\.kind), second.assessment?.parsed.observations.map(\.kind))
        }
    }

    func testANameAloneFindsOnlyThatSpecies() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        for name in ["Amphiprion ocellaris", "clown anemonefish"] {
            let found = try await engine.trace(description: name, pack: pack).result
            XCTAssertEqual(found.candidates.map(\.profile.scientificName), ["Amphiprion ocellaris"], name)
        }
        // With something described as well, the name leads and others can still be compared.
        let described = try await engine.trace(description: "Amphiprion ocellaris, orange with white bars, in an anemone", pack: pack).result
        XCTAssertEqual(described.candidates.first?.profile.scientificName, "Amphiprion ocellaris"); XCTAssertGreaterThan(described.candidates.count, 1)
    }

    func testWhereASpotIsDecides() async throws {
        let tail = Self.record(1, "Tail", colors: ["yellow", "black"], features: ["Black spot near the tail."]), eye = Self.record(2, "Eye", colors: ["yellow", "black"], features: ["Black spot near the eye."]), unplaced = Self.record(3, "Unplaced", colors: ["yellow", "black"], features: ["Black spot."])
        let first = try await order("Yellow fish with one black spot near the tail", [eye, unplaced, tail]), second = try await order("Yellow fish with one black spot near the eye", [tail, unplaced, eye])
        XCTAssertEqual(first, ["Tail", "Unplaced", "Eye"]); XCTAssertEqual(second, ["Eye", "Unplaced", "Tail"])
        // The explanation claims only what the record says.
        let found = try await evidence("Yellow fish with one black spot near the tail", unplaced, among: [tail, eye])
        let words = try XCTUnwrap(found.contributions.first { $0.kind == .pattern }?.summary)
        XCTAssertFalse(words.contains("tail"), words); XCTAssertTrue(found.unrecorded.contains("where its spots are"))
    }

    func testANearColourIsNamedAsTheRecordHasIt() async throws {
        let orange = Self.record(1, "Orange", colors: ["blue"], features: ["Orange tail."])
        let found = try await evidence("blue fish with a red tail", orange, among: [Self.record(2, "Other", colors: ["blue"])])
        let words = try XCTUnwrap(found.contributions.first { $0.kind == .regionalColor }?.summary)
        XCTAssertTrue(words.hasPrefix("orange tail"), words)
    }

    func testIrrelevantWordingDoesNotChangeTheReading() async throws {
        let plain = try await search("Blue fish with a yellow tail and black stripes")
        for text in ["blue fish with a yellow tail and black stripes!!!", "So yesterday we saw a blue fish with a yellow tail and black stripes", "Blue fish with a yelow tail and black strpes", "BLUE blue fish, yellow tail, black stripes"] {
            let result = try await search(text)
            XCTAssertEqual(Set(result.candidates.prefix(3).map(\.profile.id)).intersection(plain.candidates.prefix(5).map(\.profile.id)).count, 3, text)
        }
    }

    func testRegionHelpsButIncompleteRangesDoNotExclude() async throws {
        let pacific = Self.record(1, "Pacific", colors: ["blue"], features: ["Yellow tail."], regions: ["pacific"]), nowhere = Self.record(2, "Unknown", colors: ["blue"], features: ["Yellow tail."], regions: []), caribbean = Self.record(3, "Caribbean", colors: ["blue"], features: ["Yellow tail."], regions: ["caribbean"])
        let ranking = try await order("blue fish with a yellow tail in the Caribbean", [pacific, nowhere, caribbean])
        XCTAssertEqual(ranking, ["Caribbean", "Unknown", "Pacific"])
        let unlikely = try await evidence("blue fish with a yellow tail in the Caribbean", pacific, among: [nowhere, caribbean])
        XCTAssertGreaterThan(unlikely.evidence, -2, "a doubt, not an exclusion")
    }

    // MARK: Confidence, explanations

    func testResultsAreOrderedAndExplainedFromTheirOwnEvidence() async throws {
        let text = "Blue fish with a yellow tail and black stripes on the reef"
        let trace = try await EvidenceIdentificationEngine().trace(description: text, pack: Self.global())
        XCTAssertEqual(trace.candidateCount, 4798, "no species is dropped before ranking")
        XCTAssertEqual(trace.result.candidates.map(\.score), trace.result.candidates.map(\.score).sorted(by: >))
        for (candidate, item) in zip(trace.result.candidates, trace.ranked) {
            let evidence = try XCTUnwrap(candidate.evidence), own = Set(item.contributions.map(\.summary))
            XCTAssertTrue(Set(evidence.matched).union(evidence.conflicts).isSubset(of: own), "only what ranked it is shown")
            let sentence = IdentificationExplanationBuilder.sentence(evidence, variant: nil)
            XCTAssertNil(sentence.range(of: "[0-9]\\.[0-9]|%", options: .regularExpression), sentence)
        }
        let close = try await search("angelfish with stripes")
        XCTAssertEqual(close.assessment?.level, .broadGroupOnly)
        XCTAssertTrue(close.candidates.contains { $0.evidence?.uncertainty?.contains("angelfishes") == true }, "several species fit this")
    }

    func testConflictingDescriptionsLowerConfidence() async throws {
        let clear = try await search("long green moray eel with a snake-like body hiding in a hole"), confused = try await search("long green moray eel with a round flat body, yellow tail and blue spots, open ocean")
        XCTAssertLessThan(confused.candidates.first?.score ?? 0, clear.candidates.first?.score ?? 0)
    }

    // MARK: Refinement

    func testQuestionsSeparateTheLeadersAndAreNeverRepeated() async throws {
        let pack = Self.pack([Self.record(1, "Alpha", colors: ["blue"], shapes: ["disk"], features: ["Yellow tail."], category: "fish"), Self.record(2, "Beta", colors: ["blue"], shapes: ["disk"], features: ["White tail."], category: "fish"),
                              Self.record(3, "Gamma", colors: ["red"], shapes: ["serpentine"], features: ["Green tail."])])
        let store = SpeciesProfileIndexStore(), engine = EvidenceIdentificationEngine(store: store), service = IdentificationRefinementService()
        let description = "round blue fish on the reef", trace = try await engine.trace(description: description, pack: pack), index = try await store.index(for: pack)
        let question = try XCTUnwrap(service.questions(for: trace, index: index).first)
        XCTAssertEqual(question.topic, .tailColor); XCTAssertEqual(Set(question.options.map(\.key)), ["yellow", "white"])
        XCTAssertFalse(service.questions(for: trace, index: index, asked: [.tailColor]).contains { $0.topic == .tailColor })
        // "Not sure" adds nothing; an answer is read back as the observation it stands for.
        XCTAssertEqual(IdentificationRefinementService.description(description, adding: [(question, .notSure)]), description)
        let refined = IdentificationRefinementService.description(description, adding: [(question, .option("white"))])
        let after = try await engine.trace(description: refined, pack: pack)
        XCTAssertEqual(pack.profiles[after.ranked[0].index].commonName, "Beta")
        XCTAssertFalse(service.questions(for: after, index: index).contains { $0.topic == .tailColor }, "already answered")
        let unseen = try await engine.trace(description: description + ". I couldn't see the tail", pack: pack)
        XCTAssertFalse(service.questions(for: unseen, index: index).contains { $0.topic == .tailColor || $0.topic == .tailShape })
    }

    func testEveryQuestionPhraseIsReadAsAnAnswer() async throws {
        let pack = try await Self.global(), index = try await SpeciesProfileIndexStore.shared.index(for: pack), service = IdentificationRefinementService(considered: 10, minimumUsefulness: 0)
        var topics = Set<RefinementQuestion.Topic>()
        for text in ["angelfish with stripes", "brown eel", "small red fish hiding on the reef", "ray with a long tail", "spotted grouper", "puffer with spots", "yellow butterflyfish", "silver fish with a forked tail", "blue surgeonfish", "goatfish", "triggerfish", "shark"] {
            let trace = try await EvidenceIdentificationEngine().trace(description: text, pack: pack)
            for question in service.questions(for: trace, index: index, limit: 20) {
                topics.insert(question.topic)
                XCTAssertGreaterThan(question.options.count, 1)
                for option in question.options {
                    let parsed = MarineObservationParser().parse(option.phrase)
                    XCTAssertTrue(IdentificationRefinementService.answered(parsed).contains(question.topic), "\(question.topic): “\(option.phrase)”")
                }
            }
        }
        XCTAssertGreaterThan(topics.count, 8, "\(topics)")
    }

    // MARK: Fallback and independence

    func testThePreviousEngineIsStillThere() async throws {
        let pack = try await Self.global(), text = "blue fish with a yellow tail"
        let selected = try await ConfiguredDescriptionSearchEngine(selection: .productionBM25).search(description: text, pack: pack), previous = try await HybridDescriptionSearchEngine().search(description: text, pack: pack)
        XCTAssertEqual(selected.candidates.map(\.profile.id), previous.candidates.map(\.profile.id)); XCTAssertNil(selected.assessment)
        let current = try await ConfiguredDescriptionSearchEngine().search(description: text, pack: pack)
        XCTAssertNotNil(current.assessment)
    }

    /// The engine's sources never mention illustrations: ranking can't depend on one existing.
    func testIdentificationNeverReadsIllustrations() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "DiveID/Core/Identification")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).filter { $0.pathExtension == "swift" }
        XCTAssertGreaterThan(files.count, 8)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8).lowercased()
            for word in ["illustration", "bundledimage", "urlsession", "corelocation"] { XCTAssertFalse(text.contains(word), "\(file.lastPathComponent) mentions \(word)") }
        }
    }

    func testDiagnosticsReportTheWholeSearch() async throws {
        let report = try await IdentificationDiagnostics.explain("grey fish with a yellow tail, maybe stripes, no spots, I couldn't see its head", pack: Self.global())
        for part in ["Query:", "Normalized:", "Observations:", "certainty", "− pattern spots", "Not seen (ignored): head", "Retrieval: every species scored", "Outcome:", "evidence", "Could ask:"] { XCTAssertTrue(report.contains(part), "\(part) missing from\n\(report)") }
    }
}
