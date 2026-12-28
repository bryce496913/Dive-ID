import XCTest
@testable import DiveID

/// Evidence kept beside the records (`SpeciesEnrichment`): reading its file, joining it to a
/// record without counting anything twice, and searching with it, without it and with a bad file.
final class SpeciesEnrichmentTests: XCTestCase {
    typealias Form = SpeciesEnrichment.Form

    private static func id(_ number: Int) -> UUID { UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))! }
    private static func record(_ number: Int, _ name: String, colors: [String] = [], markings: [String] = [], features: [String] = [], variants: [SpeciesAppearanceVariant] = []) -> LocalSpeciesProfile {
        LocalSpeciesProfile(id: id(number), commonName: name, scientificName: "Testus \(name.lowercased())", aliases: [], categories: ["fish"], colors: colors, markings: markings, bodyShapes: [], habitats: [], regions: ["global"],
                            behaviors: [], keywords: [], minimumSizeCentimeters: nil, maximumSizeCentimeters: nil, minimumDepthMeters: nil, maximumDepthMeters: nil, summary: "", distinguishingFeatures: features, typicalHabitat: "",
                            geographicRange: "", cautions: [], imageAssetName: nil, appearanceVariants: variants)
    }
    private static func pack(_ records: [LocalSpeciesProfile], _ forms: [Int: [Form]] = [:], version: String = "1") -> OfflineIdentificationPack {
        OfflineIdentificationPack(metadata: OfflineIdentificationPackMetadata(id: .global, schemaVersion: 1, packVersion: 1, displayName: "Test", shortDescription: "", geographicScope: "", regionAliases: ["global"], speciesCount: records.count,
                                                                             speciesResourceName: "Test", imageSubdirectory: "Images", includedWithApp: false, lastDataReviewDate: nil), profiles: records,
                                  enrichment: forms.isEmpty ? .none : SpeciesEnrichment(version: version, forms: Dictionary(uniqueKeysWithValues: forms.map { (id($0), $1) })))
    }
    private func ranked(_ text: String, _ pack: OfflineIdentificationPack) throws -> [(name: String, found: SpeciesEvidence)] {
        let index = SpeciesProfileIndex(pack: pack)
        return try SpeciesEvidenceRanker().rank(MarineObservationParser(index: index).parse(text), index: index).map { (pack.profiles[$0.index].commonName, $0) }
    }
    private func profile(_ record: LocalSpeciesProfile, _ forms: [Form]) throws -> SpeciesIdentificationProfile {
        try XCTUnwrap(SpeciesProfileIndex(pack: Self.pack([record], [1: forms])).profiles.first)
    }

    // MARK: The file

    func testTheFileIsReadAndItsVersionFollowsItsContent() throws {
        let text = #"{"schemaVersion":1,"species":{"\#(Self.id(1).uuidString.lowercased())":[{"form":"main","c":["body:blue","tail!:white"],"p":["stripes:black:side:vertical:2-3"]}]}}"#
        let read = try XCTUnwrap(SpeciesEnrichment(data: Data(text.utf8)))
        XCTAssertEqual(read.forms[Self.id(1)]?.first?.colors, ["body:blue", "tail!:white"])
        XCTAssertNotEqual(read.version, SpeciesEnrichment(data: Data(text.replacingOccurrences(of: "blue", with: "red").utf8))?.version)
        XCTAssertNil(SpeciesEnrichment(data: Data(text.replacingOccurrences(of: "\"schemaVersion\":1", with: "\"schemaVersion\":99").utf8)), "a newer format isn't guessed at")
        XCTAssertNil(SpeciesEnrichment(data: Data("not JSON".utf8)))
    }

    func testTheNotationKeepsPlaceEdgeDirectionAndCount() throws {
        let edge = try XCTUnwrap(SpeciesEnrichment.color("tail!:white"))
        XCTAssertTrue(edge.isEdge); XCTAssertEqual(edge.region, .tail)
        XCTAssertNil(try XCTUnwrap(SpeciesEnrichment.color("listed:red")).region)
        let bars = try XCTUnwrap(SpeciesEnrichment.pattern("stripes:black:side:vertical:2-3"))
        XCTAssertEqual(bars.region, .side); XCTAssertEqual(bars.orientation, .vertical); XCTAssertEqual(bars.count, 2...3)
        XCTAssertNil(try XCTUnwrap(SpeciesEnrichment.pattern("stripes:black")).orientation, "a direction no source states stays unknown")
    }

    func testAWordThisVersionDoesNotKnowCostsOnlyItsOwnStatement() throws {
        XCTAssertNil(SpeciesEnrichment.color("wheel:red")); XCTAssertNil(SpeciesEnrichment.color("tail:mauve")); XCTAssertNil(SpeciesEnrichment.pattern("glitter:red"))
        let made = try profile(Self.record(1, "Alpha"), [Form(colors: ["wheel:red", "body:blue"], patterns: ["glitter"]), Form(form: "larva", colors: ["body:red"])])
        XCTAssertEqual(made.appearances.count, 1)
        XCTAssertEqual(made.appearances[0].bodyColors, ColorSet(.blue))
    }

    /// Every word in the bundled file is one the app knows; otherwise evidence is lost in silence.
    func testEveryStatementInTheAppIsUnderstood() async throws {
        let enrichment = try await TestResources.catalogRepository().loadPack(id: .global).enrichment
        XCTAssertGreaterThan(enrichment.forms.count, 3_000)
        var unknown: Set<String> = []
        for form in enrichment.forms.values.joined() {
            if form.form != "main", SpeciesLifeStage(rawValue: form.form) == nil { unknown.insert(form.form) }
            unknown.formUnion((form.colors + form.superseded).filter { SpeciesEnrichment.color($0) == nil })
            unknown.formUnion(form.patterns.filter { SpeciesEnrichment.pattern($0) == nil })
            unknown.formUnion(form.features.filter { SpeciesEnrichment.features[$0] == nil }); unknown.formUnion(form.shapes.filter { SpeciesEnrichment.shapes[$0] == nil })
        }
        XCTAssertEqual(unknown, [])
    }

    func testPartsOfCrabsAndOctopusesAreRead() throws {
        for (word, region) in [("claws", BodyRegion.claws), ("legs", .legs), ("antennae", .antennae), ("arms", .arms), ("mantleEdge", .mantleEdge)] {
            XCTAssertEqual(try XCTUnwrap(SpeciesEnrichment.color("\(word):blue")).region, region)
        }
        let tips = try XCTUnwrap(SpeciesEnrichment.color("claws!:black"))
        XCTAssertTrue(tips.isEdge)
    }

    /// The record is silent, so the evidence's tail shape counts, for and against.
    func testATailShapeFromTheEvidenceCounts() throws {
        let records = [Self.record(1, "Alpha"), Self.record(2, "Beta"), Self.record(3, "Gamma")]
        let found = try ranked("a rounded tail", Self.pack(records, [1: [Form(features: ["roundedTail"])], 2: [Form(features: ["forkedTail"])]]))
        XCTAssertEqual(found.first?.name, "Alpha")
        XCTAssertTrue(try profile(records[0], [Form(features: ["forkedTail"])]).knowsTailShape)
        XCTAssertFalse(try profile(records[0], [Form(features: ["bigEyes"])]).knowsTailShape, "silence is not a shape")
    }

    func testAClawColourFindsTheRightCrabAndSilenceIsNoContradiction() throws {
        let records = [Self.record(1, "Alpha"), Self.record(2, "Beta"), Self.record(3, "Gamma")]
        let found = try ranked("blue claws", Self.pack(records, [1: [Form(colors: ["claws:blue"])], 2: [Form(colors: ["claws:red"])]]))
        XCTAssertEqual(found.map(\.name), ["Alpha", "Gamma", "Beta"], "not recorded lies between a match and a contradiction")
    }

    // MARK: Beside the record

    func testATraitInBothTheRecordAndTheEvidenceCountsOnce() throws {
        let recorded = Self.record(1, "Recorded", colors: ["blue"], features: ["Yellow tail."]), others = (10..<20).map { Self.record($0, "Other\($0)", colors: ["red"], features: ["Red tail."]) }
        let text = "fish with a yellow tail"
        let alone = try XCTUnwrap(ranked(text, Self.pack([recorded] + others)).first { $0.name == "Recorded" })
        let both = try XCTUnwrap(ranked(text, Self.pack([recorded] + others, [1: [Form(colors: ["tail:yellow"])]])).first { $0.name == "Recorded" })
        XCTAssertEqual(alone.found.evidence, both.found.evidence, accuracy: 0.05)
    }

    func testAFullerProfileIsNoBetterForWhatWasNotDescribed() throws {
        let short = Self.record(1, "Short"), long = Self.record(2, "Long")
        let found = try ranked("fish with a yellow tail", Self.pack([short, long], [1: [Form(colors: ["tail:yellow"])], 2: [Form(colors: ["tail:yellow", "head:blue", "dorsalFin!:white"], patterns: ["spots:black:side"], features: ["horns"])]]))
        XCTAssertEqual(found[0].found.evidence, found[1].found.evidence, accuracy: 0.05)
    }

    func testAKnownBodyColourBeatsOneListedSomewhere() throws {
        let records = [Self.record(1, "Listed", colors: ["blue", "white", "yellow"]), Self.record(2, "Yellow", colors: ["blue", "white", "yellow"]), Self.record(3, "Blue", colors: ["blue", "white", "yellow"])]
        let found = try ranked("yellow fish", Self.pack(records, [2: [Form(colors: ["body:yellow"])], 3: [Form(colors: ["body:blue", "tail:yellow"])]]))
        XCTAssertEqual(found.map(\.name), ["Yellow", "Listed", "Blue"])
    }

    func testAStatementItsSourceContradictsIsNotUsed() throws {
        // "Black tail." was made from "black spot on the tail".
        let record = Self.record(1, "Alpha", features: ["Black tail."])
        XCTAssertTrue(try profile(record, []).appearances[0].regional.contains { $0.region == .tail && $0.colors.contains(ColorSet(.black)) })
        let corrected = try profile(record, [Form(patterns: ["spots:black:tail"], superseded: ["tail:black"])]).appearances[0]
        XCTAssertFalse(corrected.regional.contains { $0.region == .tail })
        XCTAssertTrue(corrected.patterns.contains { $0.region == .tail && $0.kind == .spots })
    }

    // MARK: Forms

    func testAJuvenileIsItsOwnLookAndTheParentSpeciesIsReturned() throws {
        let records = [Self.record(1, "Changer", colors: ["blue"]), Self.record(2, "Plain", colors: ["yellow"])]
        let pack = Self.pack(records, [1: [Form(colors: ["body:blue"]), Form(form: "juvenile", colors: ["body:yellow"], patterns: ["spots:black:side"])]])
        let young = try XCTUnwrap(ranked("juvenile fish, yellow with black spots on its side", pack).first)
        XCTAssertEqual(young.name, "Changer")
        // Never a mixture: no form is blue with black spots.
        let index = SpeciesProfileIndex(pack: pack)
        XCTAssertEqual(index.profiles[0].appearances[young.found.appearance].lifeStage, .juvenile)
        XCTAssertFalse(index.profiles[0].appearances.contains { $0.colors.contains(ColorSet(.blue)) && !$0.patterns.isEmpty })
    }

    func testASpeciesDescribedOnlyByItsFormsIsNotHeldBack() throws {
        let records = [Self.record(1, "Phases"), Self.record(2, "Usual")]
        let found = try ranked("green fish", Self.pack(records, [1: [Form(form: "initialPhase", colors: ["body:brown"]), Form(form: "terminalPhase", colors: ["body:green"])], 2: [Form(colors: ["body:green"])]]))
        XCTAssertEqual(found[0].found.evidence, found[1].found.evidence, accuracy: 0.05)
    }

    // MARK: Packs

    func testNewEvidenceRebuildsTheIndex() {
        let records = [Self.record(1, "Alpha")], form = [1: [Form(colors: ["body:blue"])]]
        XCTAssertEqual(Self.pack(records, form).contentFingerprint, Self.pack(records, form).contentFingerprint)
        XCTAssertNotEqual(Self.pack(records, form).contentFingerprint, Self.pack(records, form, version: "2").contentFingerprint)
        XCTAssertNotEqual(Self.pack(records).contentFingerprint, Self.pack(records, form).contentFingerprint)
    }

    func testARegionReadsTheSameEvidenceForItsOwnSpecies() async throws {
        let repository = TestResources.catalogRepository(access: .experimentalDevelopment)
        let global = try await repository.loadPack(id: .global), region = try await repository.loadPack(id: .tropicalAtlantic)
        XCTAssertFalse(region.enrichment.forms.isEmpty)
        XCTAssertLessThan(region.enrichment.forms.count, global.enrichment.forms.count)
        let own = Set(region.profiles.map(\.id))
        for (species, forms) in region.enrichment.forms { XCTAssertTrue(own.contains(species)); XCTAssertEqual(forms, global.enrichment.forms[species]) }
    }

    func testTheRecordsAreEnoughWithoutTheFile() async throws {
        let global = try await TestResources.catalogRepository().loadPack(id: .global)
        let alone = OfflineIdentificationPack(metadata: global.metadata, profiles: global.profiles)
        XCTAssertTrue(alone.enrichment.forms.isEmpty)
        let result = try await EvidenceIdentificationEngine(store: SpeciesProfileIndexStore()).search(description: "lionfish with fan fins and red stripes", pack: alone)
        XCTAssertFalse(result.candidates.isEmpty)
    }

    /// The evidence describes the animal. It never changes a record, so a species page shows only what was reviewed.
    func testRecordsAreUntouched() async throws {
        let global = try await TestResources.catalogRepository().loadPack(id: .global)
        let url = try XCTUnwrap(TestResources.productionBundle.url(forResource: "Creatures", withExtension: "json", subdirectory: "IdentificationPacks/Global"))
        let raw = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [[String: Any]] ?? []
        let colors = Dictionary(uniqueKeysWithValues: raw.compactMap { row in (row["id"] as? String).flatMap(UUID.init(uuidString:)).map { ($0, row["colors"] as? [String] ?? []) } })
        for profile in global.profiles { XCTAssertEqual(profile.colors, colors[profile.id]) }
    }
}
