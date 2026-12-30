import XCTest
@testable import DiveID
@testable import PhotoIndexBuilder

/// The build-time index tool, with a fake feature printer (these run on Linux too).
final class PhotoIndexBuilderTests: XCTestCase {
    private var directory: URL!
    private let policy = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../../SpeciesPhotos/photo_policy.json").standardized
    private let ray = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    private let eel = UUID(uuidString: "00000000-0000-0000-0000-0000000000B2")!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("Images"), withIntermediateDirectories: true)
        try Data(#"{"speciesResourceName": "Creatures"}"#.utf8)
            .write(to: directory.appendingPathComponent("PackManifest.json"))
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: directory) }

    private func writePack(_ records: [(UUID, String?, String)], photos: [String]) throws {
        let json = records.map { id, _, _ in #"{"id": "\#(id.uuidString)", "bundledImage": null}"# }
        let references = records.compactMap { id, file, licence in
            file.map { #"{"speciesID": "\#(id.uuidString)", "archivedPath": "Images/\#($0)", "licence": "\#(licence)"}"# }
        }
        try Data((#"{"images": ["# + references.joined(separator: ",") + "]}").utf8).write(to: directory.appendingPathComponent("references.json"))
        try Data(("[" + json.joined(separator: ",") + "]").utf8).write(to: directory.appendingPathComponent("Creatures.json"))
        for photo in photos { try Data(photo.utf8).write(to: directory.appendingPathComponent("Images/\(photo)")) }
    }

    /// A fake print from the file's bytes: deterministic and different per file.
    private func builder(quarantine: URL? = nil) throws -> PhotoIndexBuilder {
        try PhotoIndexBuilder(packDirectory: directory, packID: "global", referencesURL: directory.appendingPathComponent("references.json"),
                              referencesRoot: directory, policyURL: policy, quarantineURL: quarantine) { url in
            let bytes = Array(try Data(contentsOf: url))
            return (0..<8).map { Float(bytes[$0 % bytes.count]) + Float($0) }
        }
    }

    func testBuildsAnIndexAndSidecarThatRoundTrip() throws {
        try writePack([(ray, "ray.jpg", "CC BY-NC 4.0"), (eel, "eel.jpg", "CC0 1.0"), (UUID(), nil, "")], photos: ["ray.jpg", "eel.jpg"])
        let (index, sidecar) = try builder().build()
        XCTAssertEqual(index.entries.map(\.speciesID), [ray, eel], "sorted by species ID; species without a photo are skipped")
        XCTAssertEqual(index.requestRevision, VisionFeaturePrint.requestRevision)
        let speciesData = try Data(contentsOf: directory.appendingPathComponent("Creatures.json"))
        XCTAssertEqual(index.catalogueContentVersion, PhotoReferenceIndex.catalogueContentVersion(packID: "global", speciesData: speciesData))
        XCTAssertEqual(sidecar.count, 2)
        XCTAssertEqual(sidecar.entries.map(\.licence), ["CC BY-NC 4.0", "CC0 1.0"])
        XCTAssertEqual(sidecar.entries[0].sha256, PhotoReferenceIndex.sha256Hex(Data("ray.jpg".utf8)))
        XCTAssertEqual(sidecar.indexSHA256, PhotoReferenceIndex.sha256Hex(index.encoded()))

        try PhotoIndexBuilder.write(index, sidecar, index: directory.appendingPathComponent("PhotoIndex.bin"),
                                    sidecar: directory.appendingPathComponent("PhotoIndex.json"))
        let decoded = try PhotoReferenceIndex.decode(Data(contentsOf: directory.appendingPathComponent("PhotoIndex.bin")))
        XCTAssertEqual(decoded, index)
        let sidecarData = try Data(contentsOf: directory.appendingPathComponent("PhotoIndex.json"))
        XCTAssertEqual(try JSONDecoder().decode(PhotoIndexBuilder.Sidecar.self, from: sidecarData), sidecar)
    }

    /// A held-back photo is never printed or indexed; taking its name off the list brings it back.
    func testAQuarantinedPhotoStaysOutUntilItIsReleased() throws {
        try writePack([(ray, "ray.jpg", "CC BY 4.0"), (eel, "eel.jpg", "CC BY 4.0")], photos: ["ray.jpg", "eel.jpg"])
        let list = directory.appendingPathComponent("Quarantine.json")
        func hold(_ names: String) throws { try Data(#"{"photos": [\#(names)]}"#.utf8).write(to: list) }
        try hold(#"{"fileName": "ray.jpg"}"#)
        let (index, sidecar) = try builder(quarantine: list).build()
        XCTAssertEqual(index.entries.map(\.speciesID), [eel])
        XCTAssertEqual(sidecar.entries.map(\.fileName), ["eel.jpg"])
        XCTAssertFalse(index.nearestSpecies(to: Array(repeating: 1, count: index.dimension), limit: 10).contains { $0.speciesID == ray })
        try hold("")
        XCTAssertEqual(try builder(quarantine: list).build().index.entries.map(\.speciesID), [ray, eel])
        try hold(#"{"fileName": "rey.jpg"}"#)
        XCTAssertThrowsError(try builder(quarantine: list).build()) { XCTAssertTrue("\($0)".contains("rey.jpg is not a reference photo"), "\($0)") }
    }

    func testFailsWhenAnApprovedPhotoIsMissing() throws {
        try writePack([(ray, "ray.jpg", "CC BY 4.0"), (eel, "eel.jpg", "CC BY 4.0")], photos: ["ray.jpg"])
        XCTAssertThrowsError(try builder().build()) { error in
            let problems = (error as? PhotoIndexBuilder.Failure)?.problems ?? []
            XCTAssertEqual(problems.count, 1)
            XCTAssertTrue(problems[0].contains("eel.jpg is missing"), "\(problems)")
        }
    }

    func testFailsOnAReferenceWhoseSpeciesLeftTheCatalogue() throws {
        try writePack([(ray, "ray.jpg", "CC BY 4.0")], photos: ["ray.jpg"])
        try Data(#"[{"id": "\#(eel.uuidString)"}]"#.utf8).write(to: directory.appendingPathComponent("Creatures.json"))
        XCTAssertThrowsError(try builder().build()) { XCTAssertTrue("\($0)".contains("not in Creatures.json"), "\($0)") }
    }

    func testFailsOnALicenceThePolicyDoesNotAllow() throws {
        for licence in ["CC BY-SA 4.0", "CC BY-ND 4.0", "All rights reserved", ""] {
            try writePack([(ray, "ray.jpg", licence)], photos: ["ray.jpg"])
            XCTAssertThrowsError(try builder().build(), licence) { error in
                XCTAssertTrue("\(error)".contains("not allowed by photo_policy.json"), "\(error)")
            }
        }
    }

    func testDecodeRejectsDamagedOrForeignFiles() throws {
        let index = try PhotoReferenceIndex(requestRevision: 2, catalogueContentVersion: "global-0", dimension: 2,
                                            entries: [.init(speciesID: ray, fileName: "a.jpg")], vectors: [[1, 0]])
        var data = index.encoded()
        XCTAssertEqual(try PhotoReferenceIndex.decode(data), index)
        XCTAssertThrowsError(try PhotoReferenceIndex.decode(data.dropLast(3)))
        XCTAssertThrowsError(try PhotoReferenceIndex.decode(Data("not an index".utf8)))
        data[4] = 9  // format version
        XCTAssertThrowsError(try PhotoReferenceIndex.decode(data)) { XCTAssertEqual($0 as? PhotoIndexError, .unsupportedFormat(9)) }
    }

    func testSearchTakesTheBestReferencePerSpeciesThenRanksSpecies() throws {
        let index = try PhotoReferenceIndex(
            requestRevision: 2, catalogueContentVersion: "global-0", dimension: 3,
            entries: [.init(speciesID: ray, fileName: "ray-1.jpg"), .init(speciesID: ray, fileName: "ray-2.jpg"), .init(speciesID: eel, fileName: "eel.jpg")],
            vectors: [[0, 1, 0], [1, 0.1, 0], [0.8, 0.6, 0]])
        let matches = index.nearestSpecies(to: [1, 0, 0], limit: 10)
        XCTAssertEqual(matches.map(\.speciesID), [ray, eel], "one result per species")
        XCTAssertEqual(matches[0].fileName, "ray-2.jpg", "the species' best reference")
        XCTAssertEqual(matches[0].cosine, Float(1 / (1 + 0.01).squareRoot()), accuracy: 1e-5)
        XCTAssertEqual(matches[1].cosine, 0.8, accuracy: 1e-5)
        XCTAssertEqual(index.nearestSpecies(to: [1, 0, 0], limit: 1).map(\.speciesID), [ray])
        XCTAssertTrue(index.nearestSpecies(to: [1, 0], limit: 5).isEmpty, "wrong dimension")
    }
}
