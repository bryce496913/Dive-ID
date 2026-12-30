import DiveID
import Foundation

/// Builds the photo reference index for one pack from its approved reference photos. They are
/// listed, with the species they show, in archive/legacy-species-images/legacy_image_manifest.json:
/// the species records no longer name any photo (CC-002A).
/// Refuses to build when an approved photo is missing or carries a licence the photo
/// policy (Tools/SpeciesPhotos/photo_policy.json) doesn't allow.
public struct PhotoIndexBuilder {
    public struct Failure: Error, Equatable, CustomStringConvertible {
        public let problems: [String]
        public var description: String { "Photo index not built:\n" + problems.map { "- " + $0 }.joined(separator: "\n") }
    }

    /// One reference photo's record in the JSON sidecar.
    public struct SidecarEntry: Codable, Equatable {
        public let speciesID: String
        public let fileName: String
        public let sha256: String
        public let licence: String
    }

    /// Written next to the index. The stale-index check (Tools/CI/test_photo_index.py)
    /// recomputes every digest from the files in the repository.
    public struct Sidecar: Codable, Equatable {
        public let formatVersion: Int
        public let requestRevision: Int
        public let catalogueContentVersion: String
        public let speciesFile: String
        public let speciesFileSHA256: String
        public let dimension: Int
        public let count: Int
        public let indexSHA256: String
        public let entries: [SidecarEntry]
    }

    /// Display names in the catalogue → policy codes (Tools/SpeciesPhotos/licences.py).
    static let licenceCodes = [
        "CC0 1.0": "cc0", "CC BY 4.0": "cc-by", "CC BY-NC 4.0": "cc-by-nc", "CC BY-SA 4.0": "cc-by-sa",
        "CC BY-NC-SA 4.0": "cc-by-nc-sa", "CC BY-ND 4.0": "cc-by-nd", "CC BY-NC-ND 4.0": "cc-by-nc-nd",
    ]

    public let packDirectory: URL
    /// The reference photo list and the folder its `archivedPath`s are relative to.
    public let referencesURL: URL
    public let referencesRoot: URL
    /// Photos held back because they may show another animal (Data/PhotoIndex/Quarantine.json). Left out of the index.
    public let quarantined: Set<String>
    public let packID: String
    public let allowedLicences: Set<String>
    /// The feature print of one image file. Vision in the tool; a fake in tests; a candidate
    /// model's embedding in the model comparison.
    public let featurePrint: (URL) throws -> [Float]
    /// Recorded in the index header: the Vision request revision, or a candidate model's code.
    public let requestRevision: Int

    public init(packDirectory: URL, packID: String, referencesURL: URL, referencesRoot: URL, policyURL: URL, quarantineURL: URL? = nil, requestRevision: Int = VisionFeaturePrint.requestRevision,
                featurePrint: @escaping (URL) throws -> [Float]) throws {
        self.requestRevision = requestRevision
        struct Policy: Decodable { let allowedLicences: [String] }
        self.packDirectory = packDirectory
        self.referencesURL = referencesURL
        self.referencesRoot = referencesRoot
        self.packID = packID
        struct Quarantine: Decodable { struct Photo: Decodable { let fileName: String }; let photos: [Photo] }
        quarantined = try quarantineURL.map { Set(try JSONDecoder().decode(Quarantine.self, from: Data(contentsOf: $0)).photos.map(\.fileName)) } ?? []
        allowedLicences = Set(try JSONDecoder().decode(Policy.self, from: Data(contentsOf: policyURL)).allowedLicences)
        self.featurePrint = featurePrint
    }

    /// The index and its sidecar. Nothing is written; the caller does that.
    public func build() throws -> (index: PhotoReferenceIndex, sidecar: Sidecar) {
        let manifest = try JSONSerialization.jsonObject(with: Data(contentsOf: packDirectory.appendingPathComponent("PackManifest.json"))) as? [String: Any]
        guard let speciesName = manifest?["speciesResourceName"] as? String else {
            throw Failure(problems: ["PackManifest.json: speciesResourceName is required"])
        }
        let speciesFile = speciesName + ".json"
        let speciesData = try Data(contentsOf: packDirectory.appendingPathComponent(speciesFile))
        guard let records = try JSONSerialization.jsonObject(with: speciesData) as? [[String: Any]] else {
            throw Failure(problems: ["\(speciesFile): expected an array of records"])
        }
        let catalogue = Set(records.compactMap { ($0["id"] as? String).flatMap(UUID.init(uuidString:)) })
        let list = try JSONSerialization.jsonObject(with: Data(contentsOf: referencesURL)) as? [String: Any]
        guard let references = list?["images"] as? [[String: Any]] else {
            throw Failure(problems: ["\(referencesURL.lastPathComponent): expected an images list"])
        }

        // A name that fits no photo is a typing error, and the photo it was meant for would slip in.
        let names = Set(references.compactMap { ($0["archivedPath"] as? String).map { URL(fileURLWithPath: $0).lastPathComponent } })
        var problems = quarantined.subtracting(names).sorted().map { "quarantined photo \($0) is not a reference photo" }
        var photos: [(entry: PhotoReferenceIndex.Entry, url: URL, licence: String)] = []
        for reference in references {
            let id = reference["speciesID"] as? String ?? "?"
            guard let speciesID = UUID(uuidString: id), let path = reference["archivedPath"] as? String, !path.isEmpty else {
                problems.append("species \(id): a reference photo needs a species UUID and an archivedPath")
                continue
            }
            let url = referencesRoot.appendingPathComponent(path)
            let fileName = url.lastPathComponent
            if quarantined.contains(fileName) { continue }
            guard catalogue.contains(speciesID) else {
                problems.append("species \(id), \(fileName): not in \(speciesFile)")
                continue
            }
            let licenceName = reference["licence"] as? String ?? ""
            guard let code = Self.licenceCodes[licenceName], allowedLicences.contains(code) else {
                problems.append("species \(id), \(fileName): licence \(licenceName.isEmpty ? "(none)" : licenceName) is not allowed by photo_policy.json")
                continue
            }
            guard FileManager.default.fileExists(atPath: url.path) else {
                problems.append("species \(id): approved photo \(path) is missing")
                continue
            }
            photos.append((PhotoReferenceIndex.Entry(speciesID: speciesID, fileName: fileName), url, licenceName))
        }
        guard problems.isEmpty else { throw Failure(problems: problems) }
        guard !photos.isEmpty else { throw Failure(problems: ["\(referencesURL.lastPathComponent): no approved photos to index"]) }
        photos.sort { ($0.entry.speciesID.uuidString, $0.entry.fileName) < ($1.entry.speciesID.uuidString, $1.entry.fileName) }

        var vectors: [[Float]] = []
        var sidecarEntries: [SidecarEntry] = []
        for photo in photos {
            let data = try Data(contentsOf: photo.url)
            do { vectors.append(try featurePrint(photo.url)) }
            catch { throw Failure(problems: ["\(photo.entry.fileName): no feature print (\(error))"]) }
            sidecarEntries.append(SidecarEntry(speciesID: photo.entry.speciesID.uuidString, fileName: photo.entry.fileName,
                                               sha256: Self.sha256(data), licence: photo.licence))
        }
        guard let dimension = vectors.first?.count, vectors.allSatisfy({ $0.count == dimension }) else {
            throw Failure(problems: ["feature prints have different lengths"])
        }
        let index = try PhotoReferenceIndex(
            requestRevision: requestRevision,
            catalogueContentVersion: PhotoReferenceIndex.catalogueContentVersion(packID: packID, speciesData: speciesData),
            dimension: dimension, entries: photos.map(\.entry), vectors: vectors)
        let sidecar = Sidecar(formatVersion: Int(PhotoReferenceIndex.formatVersion), requestRevision: index.requestRevision,
                              catalogueContentVersion: index.catalogueContentVersion, speciesFile: speciesFile,
                              speciesFileSHA256: Self.sha256(speciesData), dimension: dimension, count: photos.count,
                              indexSHA256: Self.sha256(index.encoded()), entries: sidecarEntries)
        return (index, sidecar)
    }

    /// Writes the index (bundled with the app) and its sidecar (kept out of the app bundle).
    public static func write(_ index: PhotoReferenceIndex, _ sidecar: Sidecar, index indexURL: URL, sidecar sidecarURL: URL) throws {
        try index.encoded().write(to: indexURL, options: .atomic)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try (encoder.encode(sidecar) + Data("\n".utf8)).write(to: sidecarURL, options: .atomic)
    }

    static func sha256(_ data: Data) -> String { PhotoReferenceIndex.sha256Hex(data) }
}
