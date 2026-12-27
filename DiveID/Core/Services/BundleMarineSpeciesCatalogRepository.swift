import Foundation

actor BundleMarineSpeciesCatalogRepository: MarineSpeciesCatalogRepository {
    enum CatalogueAccess: Sendable { case publication, experimentalDevelopment }
#if SWIFT_PACKAGE
    /// The explicit SwiftPM resource bundle. Portable tests must not use
    /// `Bundle.main`, which is the `swift-test` runner on macOS and Linux.
    nonisolated static var swiftPackageResourceBundle: Bundle { .module }
#endif

    enum ResourceResolutionMode: Sendable {
        case bundleOnly
        case bundleThenDevelopmentSource
    }

    private let bundle: Bundle
    private let registry: RegionCatalogRegistry
    private let resourceResolutionMode: ResourceResolutionMode
    private let developmentSourceRoot: URL
    private let access: CatalogueAccess
    private var cachedPacks: [OfflineIdentificationPackID: OfflineIdentificationPack] = [:]
    private var cachedRawPacks: [OfflineIdentificationPackID: OfflineIdentificationPack] = [:]
    init(
        bundle: Bundle = .main,
        registry: RegionCatalogRegistry = .bundled,
        resourceResolutionMode: ResourceResolutionMode = .bundleOnly,
        developmentSourceRoot: URL = URL(fileURLWithPath: "DiveID/Resources", isDirectory: true),
        access: CatalogueAccess = BuildChannel.current.catalogueAccess
    ) {
        self.bundle = bundle
        self.registry = registry
        self.resourceResolutionMode = resourceResolutionMode
        self.developmentSourceRoot = developmentSourceRoot
        self.access = access
    }

    /// Lists packs from their manifests without decoding or validating every species
    /// file. Each manifest must decode, match its pack ID, carry complete and consistent
    /// review accounting and point at a species resource that exists; otherwise this
    /// throws, as before. Release lists a pack only when its manifest counts approved
    /// records and reports that count. Full validation, including that the records
    /// match the manifest's counts, runs once when a pack is first opened (`loadPack`),
    /// which fails closed exactly as before. A pack already opened is listed from its
    /// validated records. Release never lists a pack whose definition is not
    /// `availableInRelease`, and no build lists a retired region.
    func availablePacks() async throws -> [OfflineIdentificationPackMetadata] {
        var available: [OfflineIdentificationPackMetadata] = []
        for definition in registry.definitions where definition.isListed {
            if case .publication = access, !definition.availableInRelease { continue }
            if let raw = cachedRawPacks[definition.id] {
                let metadata = try accountingMetadata(for: raw)
                guard case .publication = access else { available.append(metadata); continue }
                if raw.profiles.contains(where: Self.isPublicationEligible) {
                    available.append(try publicationPack(from: raw, accounting: metadata).metadata)
                }
                continue
            }
            let metadata = try listedMetadata(definition)
            guard case .publication = access else { available.append(metadata); continue }
            if let eligible = metadata.publicationEligibleRecordCount, eligible > 0 {
                var exposed = metadata
                exposed.speciesCount = eligible
                available.append(exposed)
            }
        }
        return available
    }

    /// The manifest-level checks of a pack, without reading its species records.
    private func listedMetadata(_ definition: RegionCatalogDefinition) throws -> OfflineIdentificationPackMetadata {
        let metadata = try loadManifest(definition)
        guard metadata.id == definition.id else {
            throw failure(definition.id, .unsupportedPack, .unsupportedPack, manifestResource(definition), .validation)
        }
        guard let included = metadata.includedRecordCount, let reviewed = metadata.humanReviewedRecordCount,
              let eligible = metadata.publicationEligibleRecordCount,
              included >= 0, eligible >= 0, reviewed >= eligible, reviewed <= included, eligible <= included,
              metadata.speciesCount == included
        else {
            throw failure(definition.id, .reviewAccountingInvalid, .reviewAccountingInvalid,
                          "IdentificationPacks/\(definition.id.rawValue)/PackManifest.json", .validation)
        }
        let root = "IdentificationPacks/" + definition.resourceDirectory
        guard resourceURL(path: root + "/" + metadata.speciesResourceName, ext: "json") != nil else {
            throw failure(definition.id, .speciesResourceMissing, .resourceMissing, root + "/" + metadata.speciesResourceName + ".json", .speciesResource)
        }
        return metadata
    }

    func loadPack(id: OfflineIdentificationPackID) async throws -> OfflineIdentificationPack {
        if let cached = cachedPacks[id] { return cached }
#if DEBUG || DIVEID_INTERNAL
        let interval = SearchSignposts.begin(.catalogueLoad, id.rawValue)
        defer { SearchSignposts.end(interval) }
#endif
        if case .publication = access, let definition = registry.definition(for: id),
           !definition.availableInRelease || !definition.isListed {
            throw failure(id, .publicationUnavailable, .publicationUnavailable, nil, .validation)
        }
        let raw = try loadRawPack(id: id)
        let accounting = try accountingMetadata(for: raw)
        let pack: OfflineIdentificationPack
        if case .publication = access {
            let eligible = raw.profiles.filter(Self.isPublicationEligible)
            guard !eligible.isEmpty else {
                throw failure(id, .publicationUnavailable, .publicationUnavailable, nil, .validation)
            }
            pack = try publicationPack(from: raw, accounting: accounting)
        } else {
            pack = raw
        }
        cachedPacks[id] = pack
        return pack
    }

    private func loadRawPack(id: OfflineIdentificationPackID) throws -> OfflineIdentificationPack {
        if let cached = cachedRawPacks[id] { return cached }
        guard let definition = registry.definition(for: id) else {
            throw failure(id, .unsupportedPack, .unsupportedPack, nil, .manifest)
        }
        let metadata = try loadManifest(definition)
        guard metadata.id == id else {
            throw failure(id, .unsupportedPack, .unsupportedPack, manifestResource(definition), .validation)
        }
        let root = "IdentificationPacks/" + definition.resourceDirectory
        let speciesResource = root + "/" + metadata.speciesResourceName + ".json"
        guard let url = resourceURL(path: root + "/" + metadata.speciesResourceName, ext: "json") else {
            throw failure(id, .speciesResourceMissing, .resourceMissing, speciesResource, .speciesResource)
        }
        let data: Data
        do { data = try Data(contentsOf: url) }
        catch { throw failure(id, .speciesResourceMissing, .unreadableData, speciesResource, .speciesResource) }
        if let sourceID = definition.derivedFrom {
            let pack = try derivedPack(metadata: metadata, membershipData: data, membershipResource: speciesResource, sourceID: sourceID)
            cachedRawPacks[id] = pack
            return pack
        }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let profiles: [LocalSpeciesProfile]
        do { profiles = try decoder.decode([LocalSpeciesProfile].self, from: data) }
        catch { throw failure(id, .decodeFailed, .invalidData, speciesResource, .decoding) }
        do {
            try Self.validate(
                pack: OfflineIdentificationPack(metadata: metadata, profiles: profiles),
                bundle: bundle,
                resourceDirectory: definition.resourceDirectory,
                resourceResolver: resourceURL(path:ext:)
            )
        } catch let error as LocalCatalogError {
            let context = validationContext(error: error, profiles: profiles, metadata: metadata, directory: definition.resourceDirectory)
            throw failure(id, context.code, error, context.resource ?? speciesResource, context.phase)
        }
        let sorted = profiles.sorted { $0.commonName.localizedStandardCompare($1.commonName) == .orderedAscending }
        let pack = OfflineIdentificationPack(metadata: metadata, profiles: sorted,
                                             persistentContentKey: "development-" + StableDigest.fnv1a64Hex(data),
                                             photoReferenceVersion: PhotoReferenceIndex.catalogueContentVersion(packID: id.rawValue, speciesData: data),
                                             enrichment: loadEnrichment(root))
        cachedRawPacks[id] = pack
        return pack
    }

    /// A region drawn from another pack: the source pack's validated records whose IDs the
    /// membership lists, in the source pack's order. Every listed ID must resolve, once.
    /// The records are not revalidated as a pack of their own, because a similar-species
    /// reference may name a record outside the region; it is shown as text only.
    private func derivedPack(metadata: OfflineIdentificationPackMetadata, membershipData: Data, membershipResource: String,
                             sourceID: OfflineIdentificationPackID) throws -> OfflineIdentificationPack {
        let id = metadata.id
        let membership: RegionMembership
        do { membership = try JSONDecoder().decode(RegionMembership.self, from: membershipData) }
        catch { throw failure(id, .decodeFailed, .invalidData, membershipResource, .decoding) }
        guard membership.sourcePackID == sourceID, sourceID != id else {
            throw failure(id, .unsupportedPack, .unsupportedPack, membershipResource, .validation)
        }
        let source = try loadRawPack(id: sourceID)
        let members = Set(membership.speciesIDs)
        let profiles = source.profiles.filter { members.contains($0.id) }
        guard members.count == membership.speciesIDs.count, profiles.count == members.count,
              metadata.speciesCount == profiles.count else {
            throw failure(id, .countMismatch, .countMismatch(expected: metadata.speciesCount, actual: profiles.count), membershipResource, .validation)
        }
        guard metadata.schemaVersion == 1, metadata.packVersion > 0,
              !metadata.displayName.isEmpty, !metadata.geographicScope.isEmpty else {
            throw failure(id, .validationFailed, .invalidData, membershipResource, .validation)
        }
        let content = source.persistentContentKey.map { "\($0)-\(id.rawValue)-" + StableDigest.fnv1a64Hex(membershipData) }
        return OfflineIdentificationPack(metadata: metadata, profiles: profiles, persistentContentKey: content,
                                         photoReferenceVersion: source.photoReferenceVersion, enrichment: source.enrichment.covering(profiles))
    }

    /// Optional: a missing or unreadable file leaves the search with the records alone.
    private func loadEnrichment(_ root: String) -> SpeciesEnrichment {
        guard let url = resourceURL(path: root + "/Enrichment", ext: "json"), let data = try? Data(contentsOf: url) else { return .none }
        return SpeciesEnrichment(data: data) ?? .none
    }

    private static func isPublicationEligible(_ profile: LocalSpeciesProfile) -> Bool {
        profile.review?.status == .verified && !profile.categories.isEmpty
    }

    /// Records are authoritative; manifest counts are an independently generated
    /// assertion which must be complete and agree with those records.
    private func accountingMetadata(for pack: OfflineIdentificationPack) throws -> OfflineIdentificationPackMetadata {
        let included = pack.profiles.count
        let reviewed = pack.profiles.filter { profile in
            guard let status = profile.review?.status else { return false }
            return status == .sourceChecked || status == .verified
        }.count
        let eligible = pack.profiles.filter(Self.isPublicationEligible).count
        guard pack.metadata.includedRecordCount == included,
              pack.metadata.humanReviewedRecordCount == reviewed,
              pack.metadata.publicationEligibleRecordCount == eligible
        else {
            throw failure(pack.metadata.id, .reviewAccountingInvalid, .reviewAccountingInvalid,
                          "IdentificationPacks/\(pack.metadata.id.rawValue)/PackManifest.json", .validation)
        }
        var metadata = pack.metadata
        metadata.includedRecordCount = included
        metadata.humanReviewedRecordCount = reviewed
        metadata.publicationEligibleRecordCount = eligible
        return metadata
    }

    /// Source accounting is checked before filtering. The resulting publication
    /// pack then independently asserts that its exposed count is the approved count.
    private func publicationPack(from pack: OfflineIdentificationPack, accounting: OfflineIdentificationPackMetadata) throws -> OfflineIdentificationPack {
        let eligible = pack.profiles.filter(Self.isPublicationEligible)
        guard eligible.count == accounting.publicationEligibleRecordCount else {
            throw failure(pack.metadata.id, .reviewAccountingInvalid, .reviewAccountingInvalid,
                          "IdentificationPacks/\(pack.metadata.id.rawValue)/PackManifest.json", .validation)
        }
        var metadata = accounting
        metadata.speciesCount = eligible.count
        // The same resource filtered by review status, so the same digest under its own name.
        let exposed = OfflineIdentificationPack(metadata: metadata, profiles: eligible,
                                                persistentContentKey: pack.persistentContentKey.map { "publication-" + $0.replacingOccurrences(of: "development-", with: "") },
                                                photoReferenceVersion: pack.photoReferenceVersion, enrichment: pack.enrichment.covering(eligible))
        guard exposed.profiles.count == exposed.metadata.speciesCount else {
            throw failure(pack.metadata.id, .reviewAccountingInvalid, .reviewAccountingInvalid,
                          "IdentificationPacks/\(pack.metadata.id.rawValue)/PackManifest.json", .validation)
        }
        return exposed
    }

    private func loadManifest(_ definition: RegionCatalogDefinition) throws -> OfflineIdentificationPackMetadata {
        let root = "IdentificationPacks/" + definition.resourceDirectory
        let resource = manifestResource(definition)
        guard let url = resourceURL(path: root + "/" + definition.manifestResourceName, ext: "json") else {
            throw failure(definition.id, .manifestMissing, .resourceMissing, resource, .manifest)
        }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let data: Data
        do { data = try Data(contentsOf: url) }
        catch { throw failure(definition.id, .manifestMissing, .unreadableData, resource, .manifest) }
        do { return try decoder.decode(OfflineIdentificationPackMetadata.self, from: data) }
        catch { throw failure(definition.id, .decodeFailed, .invalidData, resource, .decoding) }
    }

    private func resourceURL(path: String, ext: String) -> URL? {
        let resource = URL(fileURLWithPath: path).lastPathComponent
        let directory = (path as NSString).deletingLastPathComponent
        if let bundled = bundle.url(forResource: resource, withExtension: ext, subdirectory: directory) { return bundled }
        guard resourceResolutionMode == .bundleThenDevelopmentSource else { return nil }
        return developmentSourceRoot.appendingPathComponent(path).appendingPathExtension(ext).standardizedFileURL.existing
    }

    private func manifestResource(_ definition: RegionCatalogDefinition) -> String {
        "IdentificationPacks/\(definition.resourceDirectory)/\(definition.manifestResourceName).json"
    }

    private func failure(_ packID: OfflineIdentificationPackID, _ code: CatalogueDiagnosticCode, _ error: LocalCatalogError?, _ resource: String?, _ phase: CatalogueLoadPhase) -> CatalogueLoadFailure {
#if DEBUG
        print("DiveID catalogue: \(code.rawValue), phase=\(phase.rawValue), resource=\(resource ?? "none"), cause=\(String(describing: error))")
#endif
        return CatalogueLoadFailure(packID: packID, code: code, catalogError: error, resource: resource, phase: phase)
    }

    private func validationContext(error: LocalCatalogError, profiles: [LocalSpeciesProfile], metadata: OfflineIdentificationPackMetadata, directory: String) -> (code: CatalogueDiagnosticCode, resource: String?, phase: CatalogueLoadPhase) {
        switch error {
        case .countMismatch: return (.countMismatch, nil, .validation)
        case .unknownControlledVocabularyValue: return (.vocabularyInvalid, nil, .validation)
        case .missingImage(let id): return (.artworkMissing, artworkResource(id: id, profiles: profiles, metadata: metadata, directory: directory), .artworkValidation)
        case .invalidImage(let id), .imageTooLarge(let id): return (.artworkInvalid, artworkResource(id: id, profiles: profiles, metadata: metadata, directory: directory), .artworkValidation)
        case .emptyImageAttribution, .unsupportedImageLicense, .duplicateImageFilename:
            return (.artworkInvalid, nil, .artworkValidation)
        case .unsupportedSchemaVersion: return (.unsupportedPack, nil, .validation)
        case .reviewAccountingInvalid: return (.reviewAccountingInvalid, nil, .validation)
        default: return (.validationFailed, nil, .validation)
        }
    }

    private func artworkResource(id: UUID, profiles: [LocalSpeciesProfile], metadata: OfflineIdentificationPackMetadata, directory: String) -> String? {
        guard let fileName = profiles.first(where: { $0.id == id })?.bundledImage?.fileName else { return nil }
        return "IdentificationPacks/\(directory)/\(metadata.imageSubdirectory)/\(fileName)"
    }

    static func validate(pack: OfflineIdentificationPack, bundle: Bundle = .main, resourceDirectory: String? = nil, resourceResolver: ((String, String) -> URL?)? = nil) throws {
        let m = pack.metadata; let profiles = pack.profiles
        guard m.schemaVersion == 1 else { throw LocalCatalogError.unsupportedSchemaVersion }
        guard m.packVersion > 0 else { throw LocalCatalogError.invalidPackVersion }
        guard !m.displayName.isEmpty, !m.geographicScope.isEmpty else { throw LocalCatalogError.invalidData }
        guard m.speciesCount == profiles.count else { throw LocalCatalogError.countMismatch(expected: m.speciesCount, actual: profiles.count) }
        let directory = resourceDirectory ?? RegionCatalogRegistry.bundled.definition(for: m.id)?.resourceDirectory ?? m.id.rawValue
        try validate(profiles, metadata: m, bundle: bundle, resourceDirectory: directory, resourceResolver: resourceResolver)
    }

    static func validate(_ profiles: [LocalSpeciesProfile], metadata: OfflineIdentificationPackMetadata? = nil, bundle: Bundle = .main, resourceDirectory: String? = nil, resourceResolver: ((String, String) -> URL?)? = nil) throws {
        var ids = Set<UUID>(), sci = Set<String>(), names = Set<String>(), canonical = Set<String>(), images = Set<String>()
        for p in profiles {
            guard ids.insert(p.id).inserted else { throw LocalCatalogError.duplicateIdentifier }
            let cn = normalizedIdentity(p.commonName), sn = normalizedIdentity(p.scientificName)
            guard !cn.isEmpty else { throw LocalCatalogError.emptyCommonName }; guard !sn.isEmpty else { throw LocalCatalogError.emptyScientificName }
            guard sci.insert(sn).inserted else { throw LocalCatalogError.duplicateScientificName }
            guard names.insert(cn).inserted else { throw LocalCatalogError.duplicateCommonName }
            canonical.formUnion([cn,sn])
        }
        for p in profiles {
            guard !p.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw LocalCatalogError.emptySummary }
            guard !p.distinguishingFeatures.isEmpty else { throw LocalCatalogError.emptyDistinguishingFeatures }
            // Empty is intentional when the source does not support a separate habitat field.
            // Search still uses source-backed summary and distinguishing features.
            guard !p.geographicRange.isEmpty else { throw LocalCatalogError.emptyGeographicRange }
            guard !p.dataSources.isEmpty else { throw LocalCatalogError.missingDataSource }
            // A review method describes an approval, so it never appears on an unapproved record.
            if p.review?.reviewMethod != nil, p.review?.status != .verified { throw LocalCatalogError.unverifiedRecord }
            if p.review?.status == .verified {
                guard let reviewer = p.review?.verifiedBy, !reviewer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      p.review?.reviewDate != nil,
                      let notes = p.review?.reviewerNotes, !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                else { throw LocalCatalogError.unverifiedRecord }
                guard p.dataSources.contains(where: {
                    !($0.stableSourceID ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && !$0.sourceURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && !($0.citationReference ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && !$0.reviewedFields.isEmpty
                }) else { throw LocalCatalogError.unverifiedRecord }
            }
            try validateRange(min: p.minimumSizeCentimeters, max: p.maximumSizeCentimeters); try validateRange(min: p.minimumDepthMeters, max: p.maximumDepthMeters)
            try validate(p.categories, allowed: CatalogueVocabulary.categories); try validate(p.colors, allowed: CatalogueVocabulary.colors); try validate(p.markings, allowed: CatalogueVocabulary.markings); try validate(p.bodyShapes, allowed: CatalogueVocabulary.bodyShapes); try validate(p.habitats, allowed: CatalogueVocabulary.habitats); try validate(p.regions, allowed: CatalogueVocabulary.regions); try validate(p.behaviors, allowed: CatalogueVocabulary.behaviors)
            let own = Set([normalizedIdentity(p.commonName), normalizedIdentity(p.scientificName)])
            for a in p.aliases.map(normalizedIdentity) where !a.isEmpty && canonical.contains(a) && !own.contains(a) { throw LocalCatalogError.aliasCollidesWithCanonicalIdentity }
            var variantIDs = Set<String>()
            for v in p.appearanceVariants {
                guard variantIDs.insert(v.id).inserted else { throw LocalCatalogError.invalidData }
                try validateRange(min: v.minimumSizeCentimeters, max: v.maximumSizeCentimeters)
                try validate(v.colors, allowed: CatalogueVocabulary.colors)
                try validate(v.markings, allowed: CatalogueVocabulary.markings)
                try validate(v.bodyShapes, allowed: CatalogueVocabulary.bodyShapes)
            }
            for c in p.similarSpecies { guard c.speciesID != p.id else { throw LocalCatalogError.selfSimilarSpeciesReference }; guard ids.contains(c.speciesID), !c.distinguishingText.isEmpty else { throw LocalCatalogError.invalidSimilarSpeciesReference } }
            if let image = p.bundledImage {
                guard images.insert(image.fileName).inserted else { throw LocalCatalogError.duplicateImageFilename }
                guard isValidImageFileName(image.fileName) else { throw LocalCatalogError.invalidImage(p.id) }
                guard !image.alternativeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      !image.creatorName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      !image.sourceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      isWebURL(image.sourceURL), isWebURL(image.licenseURL), image.photoURL.map(isWebURL) ?? true
                else { throw LocalCatalogError.emptyImageAttribution }
                guard BundledSpeciesImage.supportedLicenses.contains(image.licenseName) else { throw LocalCatalogError.unsupportedImageLicense(image.licenseName) }
                if let metadata {
                    try validateImageFile(image, speciesID: p.id, metadata: metadata, bundle: bundle, resourceDirectory: resourceDirectory ?? metadata.id.rawValue, resourceResolver: resourceResolver)
                }
            }
        }
    }
    private static let maximumImageByteCount = 5_000_000
    private static let maximumImageDimension = 4_096

    private static func validateImageFile(_ image: BundledSpeciesImage, speciesID: UUID, metadata: OfflineIdentificationPackMetadata, bundle: Bundle, resourceDirectory: String, resourceResolver: ((String, String) -> URL?)?) throws {
        let path = "IdentificationPacks/\(resourceDirectory)/\(metadata.imageSubdirectory)/\(image.fileName)"
        guard let url = resourceResolver?(path, "") ?? bundle.url(
            forResource: image.fileName,
            withExtension: nil,
            subdirectory: "IdentificationPacks/\(resourceDirectory)/\(metadata.imageSubdirectory)"
        )
        else { throw LocalCatalogError.missingImage(speciesID) }
        // Photos (JPEG, PNG) are checked here by size only, without reading them: the Global
        // pack has ~2,000, and decoding each on every launch slowed the first search. Their
        // format and dimensions are checked when the pack is built
        // (Tools/CatalogReview/catalogue_validation.py), and the image loader handles a bad file.
        guard !image.fileName.lowercased().hasSuffix(".svg") else {
            try validateSVGFile(url, speciesID: speciesID)
            return
        }
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0
        else { throw LocalCatalogError.invalidImage(speciesID) }
        guard size <= maximumImageByteCount else { throw LocalCatalogError.imageTooLarge(speciesID) }
    }

    private static func validateSVGFile(_ url: URL, speciesID: UUID) throws {
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { throw LocalCatalogError.invalidImage(speciesID) }
        guard data.count <= maximumImageByteCount else { throw LocalCatalogError.imageTooLarge(speciesID) }
        guard let source = String(data: data, encoding: .utf8),
              source.range(of: #"<svg\b"#, options: .regularExpression) != nil,
              let dimensions = svgDimensions(source)
        else { throw LocalCatalogError.invalidImage(speciesID) }
        guard dimensions.width <= maximumImageDimension, dimensions.height <= maximumImageDimension
        else { throw LocalCatalogError.imageTooLarge(speciesID) }
    }

    private static func svgDimensions(_ source: String) -> (width: Int, height: Int)? {
        let pattern = #"viewBox\s*=\s*[\"']\s*[-+]?\d+(?:\.\d+)?[\s,]+[-+]?\d+(?:\.\d+)?[\s,]+(\d+(?:\.\d+)?)[\s,]+(\d+(?:\.\d+)?)[\"']"#
        guard let expression = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = expression.firstMatch(in: source, range: NSRange(source.startIndex..., in: source)),
              let widthRange = Range(match.range(at: 1), in: source),
              let heightRange = Range(match.range(at: 2), in: source),
              let width = Double(source[widthRange]), let height = Double(source[heightRange]),
              width > 0, height > 0
        else { return nil }
        return (Int(width.rounded(.up)), Int(height.rounded(.up)))
    }

    private static func isValidImageFileName(_ value: String) -> Bool {
        let url = URL(fileURLWithPath: value)
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && url.lastPathComponent == value
            && ["svg", "png", "jpg", "jpeg"].contains(url.pathExtension.lowercased())
    }

    private static func isWebURL(_ value: String) -> Bool {
        guard let components = URLComponents(string: value), let scheme = components.scheme?.lowercased() else { return false }
        return ["http", "https"].contains(scheme) && components.host != nil
    }
    private static func normalizedIdentity(_ v: String) -> String { v.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    private static func validateRange(min: Double?, max: Double?) throws { if let min, min < 0 { throw LocalCatalogError.negativeMeasurement }; if let max, max < 0 { throw LocalCatalogError.negativeMeasurement }; if let min, let max, min > max { throw LocalCatalogError.invalidMeasurementRange } }
    private static func validate(_ values: [String], allowed: Set<String>) throws { for v in values where !allowed.contains(v.lowercased()) { throw LocalCatalogError.unknownControlledVocabularyValue(v) } }
}

private extension URL { var existing: URL? { FileManager.default.fileExists(atPath: path) ? self : nil } }
