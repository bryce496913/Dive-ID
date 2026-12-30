import Foundation
import XCTest
@testable import DiveID

/// Sea stars, sea anemones and hermit crabs (CC-007I): what is read, and what is asked.
final class NewAnimalGroupTests: XCTestCase {
    private func parse(_ text: String) -> [DiverObservation.Kind] { MarineObservationParser().parse(text).observations.map(\.kind) }
    private func features(_ text: String) -> Set<AnatomyFeature> { Set(MarineObservationParser().parse(text).observations.compactMap { if case .feature(let value) = $0.kind, $0.isPresent { return value }; return nil }) }

    /// One letter from "horn shark", and another family altogether.
    func testAHoundsharkIsNotAMisspeltHornShark() {
        XCTAssertFalse(MarineObservationParser().parse("grey houndshark on the sand").observations.contains { "\($0.kind)".contains("horn shark") })
        XCTAssertTrue(MarineObservationParser().parse("small horn shark on the sand").observations.contains { "\($0.kind)".contains("horn shark") })
    }

    func testEveryFeatureHasItsOwnPlace() {
        // More than 64 features no longer fit one word of bits.
        XCTAssertGreaterThan(AnatomyFeature.allCases.count, 64)
        var all: FeatureSet = []
        for feature in AnatomyFeature.allCases {
            XCTAssertFalse(all.contains(FeatureSet(feature)), "\(feature)")
            all.formUnion(FeatureSet(feature))
            XCTAssertTrue(all.contains(FeatureSet(feature)), "\(feature)")
        }
        XCTAssertTrue(all.subtracting(all).isEmpty); XCTAssertEqual(all.intersection(FeatureSet(.hairy)), FeatureSet(.hairy))
    }

    func testDiversWordsForTheNewAnimals() {
        for (text, group) in ["blue starfish": "starfish", "a sea star": "starfish", "big anemone": "sea anemone", "hermit crab": "hermit crab"] { XCTAssertTrue(parse(text).contains(.group(group)), text) }
        XCTAssertTrue(features("starfish with five long arms").isSuperset(of: [.fiveArms, .longArms]))
        XCTAssertTrue(features("starfish with eleven arms").contains(.manyArms))
        XCTAssertTrue(features("anemone with bubble tips and clownfish in it").isSuperset(of: [.bubbleTips, .hostsFish]))
        XCTAssertTrue(features("hermit crab with one big claw and hairy legs").isSuperset(of: [.oneBigClaw, .hairy]))
    }

    /// An animal beside an anemone is still that animal.
    func testAnAnemoneBesideAFishIsAPlace() {
        for text in ["orange fish in an anemone", "clownfish hiding in an anemone", "small shrimp living in an anemone"] { XCTAssertFalse(parse(text).contains(.group("sea anemone")), text) }
    }

    /// The anemone a hermit crab wears isn't the animal described.
    func testANameOfWhatItCarriesIsNotItsOwn() async throws {
        let pack = try await ExpansionEvaluationTests.packs().expanded
        func first(_ text: String) async throws -> DescriptionSearchCandidate? { try await EvidenceIdentificationEngine().guidedTrace(description: text, refinement: nil, pack: pack).trace.result.candidates.first }
        let hermit = try await first("hermit crab wrapped in a cloak anemone")
        XCTAssertEqual(hermit?.profile.categories, ["crustacean"])
        // Two animals share this name, so neither is a good match by it (CC-007I.1).
        let ray = try await first("round stingray")
        XCTAssertLessThan(try XCTUnwrap(ray).score, 0.65, "a good match")
    }

    /// "Crab" is said of a crab with its own shell. A hermit crab is still found by it, less readily.
    func testAPlainCrabIsNotAHermitCrabFirst() async throws {
        let pack = try await TestResources.catalogRepository(resourceResolutionMode: .bundleOnly, access: .experimentalDevelopment).loadPack(id: .global)
        func first(_ text: String) async throws -> DescriptionSearchCandidate { 
            let found = try await EvidenceIdentificationEngine().guidedTrace(description: text, refinement: nil, pack: pack).trace.result.candidates
            return try XCTUnwrap(found.first, text)
        }
        let index = SpeciesProfileIndex(pack: pack)
        func isHermit(_ item: DescriptionSearchCandidate) throws -> Bool { index.profiles[try XCTUnwrap(index.positions[item.profile.id])].groups.contains("hermit crab") }
        for text in ["crab with a green shell and big claws", "wide crab with a smooth brown shell", "crab with blue swimming legs"] { let found = try await first(text); XCTAssertFalse(try isHermit(found), "\(text): \(found.profile.commonName)") }
        for text in ["crab hiding in a snail shell", "hermit crab with a brown shell"] { let found = try await first(text); XCTAssertTrue(try isHermit(found), "\(text): \(found.profile.commonName)") }
    }

    func testQuestionsWaitForAnimalsOfTheirKind() async throws {
        let (now, expanded, _) = try await ExpansionEvaluationTests.packs()
        for text in ["starfish", "sea anemone", "hermit crab", "animal with arms", "crab with big claws"] {
            let asked = try await EvidenceIdentificationEngine().guidedTrace(description: text, refinement: nil, pack: now).guidance.question?.topic
            XCTAssertNil(asked?.isAbout, "\(text): \(asked?.rawValue ?? "")")
        }
        // And with them, never about a fish's parts.
        let allowed: [String: Set<RefinementTopic>] = [
            "starfish": [.armCount, .armShape, .surface, .bodyColor, .markings, .size, .place, .spotColor, .limbColor, .stripeColor, .depth, .activity, .company],
            "sea anemone": [.tentacles, .tentacleTips, .guests, .bodyColor, .markings, .size, .place, .limbColor, .stripeColor, .depth, .activity, .company],
            "hermit crab": [.clawSize, .hairy, .bodyColor, .limbColor, .limbBands, .headColor, .markings, .spotColor, .stripeColor, .size, .place, .depth, .activity, .company, .spines]]
        for (text, topics) in allowed {
            var refinement: SearchRefinement? = nil, seen: [RefinementTopic] = []
            var session: GuidedIdentificationSession? = nil
            for _ in 0..<GuidedIdentificationSession.questionLimit {
                let (trace, guidance) = try await EvidenceIdentificationEngine().guidedTrace(description: text, refinement: refinement, pack: expanded)
                let matches = trace.result.candidates.map { LocalMarineLifeIdentificationService.match(for: $0, pack: expanded, observationDescription: text) }
                let results = GuidedIdentificationSession.Results(matches: matches, assessment: trace.result.assessment, guidance: guidance)
                if session == nil { session = GuidedIdentificationSession(refinement: nil, results: results) } else { XCTAssertTrue(session!.update(results, for: refinement)) }
                guard let question = session!.question else { break }
                XCTAssertTrue(topics.contains(question.topic), "\(text): asked \(question.topic)"); XCTAssertFalse(seen.contains(question.topic)); seen.append(question.topic)
                _ = session!.answer(.notSure, to: question.topic)
                refinement = session!.refinement
            }
            XCTAssertFalse(seen.isEmpty, "\(text) has nothing to ask")
            // A hermit crab's colours tell the most; its claws and hairs come up once those are known.
            if text != "hermit crab" { XCTAssertFalse(Set(seen).isDisjoint(with: Set(RefinementTopic.allCases.filter { $0.isAbout != nil })), "\(text): \(seen)") }
        }
    }
}
