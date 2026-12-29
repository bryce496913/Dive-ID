import Foundation

// The runtime side of Docs/assets/ASSET_CONTRACT.md: what the app reads from
// IllustrationManifest.json, and which illustration it picks. Nothing here loads pixels
// (SpeciesIllustrationStore) or is known to the catalogue, search or identification.

/// The appearance an illustration shows. Attributes, not one name, because life stage, sex
/// and colour phase combine (contract, section 3).
struct SpeciesIllustrationVariant: Decodable, Hashable, Sendable {
    enum LifeStage: String, Decodable, Sendable { case adult, subadult, juvenile }
    enum Sex: String, Decodable, Sendable { case male, female }
    enum Phase: String, Decodable, Sendable { case initial, terminal }

    let lifeStage: LifeStage
    let sex: Sex?
    let phase: Phase?
    let breeding: Bool
    let morph: String?
    let regionalForm: String?
    let description: String?
    let catalogueVariantID: String?
    let regions: [String]

    /// For example `adult`, `adult_male_terminal` or `juvenile_morph-yellow`.
    var key: String {
        [lifeStage.rawValue, sex?.rawValue, phase?.rawValue, breeding ? "breeding" : nil,
         morph.map { "morph-\($0)" }, regionalForm.map { "form-\($0)" }].compactMap { $0 }.joined(separator: "_")
    }

    /// What a diver reads beside the picture: "Adult", "Adult male, terminal phase".
    var label: String {
        if let description { return description }
        let subject = [lifeStage.rawValue, sex?.rawValue].compactMap { $0 }.joined(separator: " ")
        return subject.prefix(1).uppercased() + subject.dropFirst() + (phase.map { ", \($0.rawValue) phase" } ?? "")
    }

    /// Impossible combinations, and special forms nobody could name for a diver.
    var isConsistent: Bool {
        if lifeStage != .adult, phase != nil || breeding { return false }
        if phase == .terminal, sex == .female { return false }
        return !(breeding || morph != nil || regionalForm != nil) || description?.isEmpty == false
    }
}

/// One approved illustration: a subject in one view, at one revision.
struct SpeciesIllustration: Decodable, Hashable, Sendable {
    enum View: String, Decodable, Sendable, CaseIterable { case lateral, dorsal, oblique, frontal, ventral, detail }

    struct File: Decodable, Hashable, Sendable {
        let path: String
        let width: Int
        let height: Int
        let format: String
        var sha256: String? = nil
        var bytes: Int? = nil
    }

    /// What Codex's review says about an unapproved picture: one of the 20 CX-005 pilots, or a
    /// candidate from a later batch. Never in a production manifest.
    struct Pilot: Decodable, Hashable, Sendable {
        /// `14` for a pilot. `003-07` for the seventh species of batch 003.
        let number: String
        /// The task that made it, such as `CX-008`, and its batch. Nil for the pilots.
        var collection: String? = nil
        var batch: String? = nil
        /// Codex's anatomical group, such as `reef` or `moray`.
        var group: String? = nil
        let scientificQA: String
        let technicalQA: String
        var severity: String? = nil
        let issue: String
        var action: String? = nil
        let technicalIssues: String

        var title: String { batch == nil ? "Pilot \(number)" : "Candidate \(number)" }
    }

    let assetID: String
    let speciesID: UUID
    let assetType: String
    let variant: SpeciesIllustrationVariant
    let primary: Bool
    let view: View
    let styleVersion: String
    let revision: Int
    let alternativeText: String
    let display: File
    let thumbnail: File
    let productionEligible: Bool
    let pilot: Pilot?

    var aspectRatio: Double { Double(display.width) / Double(display.height) }

    /// Width over height of the plate behind it on a species page: the animal's own shape
    /// plus its padding, so a shark gets no tall empty box. A tall animal is held to a little
    /// over the page's width, to leave the name on screen.
    func pagePlateRatio(padding: Double) -> Double {
        let width = 361.0  // an iPhone's content width; the ratio barely changes with it
        return max(0.9, width / ((width - 2 * padding) / aspectRatio + 2 * padding))
    }

    static let format = "webp"
    static let displayEdge = 1_024
    static let thumbnailEdge = 256

    /// The rule the entry breaks, or nil. File names follow from the identity, so an entry
    /// whose picture belongs to another species, variant or revision can't pass.
    var problem: IllustrationDiagnostic.Code? {
        let species = speciesID.uuidString.lowercased()
        let subject = "\(species)-illus-\(variant.key)-\(view.rawValue)-r", stem = subject + "\(revision)"
        guard display.format == Self.format, thumbnail.format == Self.format else { return .unsupportedFormat }
        guard variant.isConsistent else { return .invalidVariant }
        // The right animal, but another revision's file.
        if [display.path, thumbnail.path].contains(where: { path in
            path.contains("/\(subject)") && !path.hasSuffix("/\(stem).webp") && !path.hasSuffix("/\(stem)-thumb.webp")
        }) { return .revisionMismatch }
        guard assetType == "illustration", revision >= 1, !alternativeText.isEmpty,
              assetID == "illus:\(species):\(variant.key):\(view.rawValue)",
              display.path == "display/\(stem).webp", thumbnail.path == "thumbnails/\(stem)-thumb.webp",
              // Written into a path, so nothing but the contract's characters.
              stem.utf8.allSatisfy({ (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95 }),
              max(display.width, display.height) == Self.displayEdge, min(display.width, display.height) > 0,
              max(thumbnail.width, thumbnail.height) == Self.thumbnailEdge, min(thumbnail.width, thumbnail.height) > 0
        else { return .invalidMapping }
        return nil
    }

    /// Only an adult seen everywhere, drawn whole, may stand for the species.
    var canBePrimary: Bool {
        variant.lifeStage == .adult && variant.regionalForm == nil && variant.regions.isEmpty && view != .detail
    }
}

/// Which manifests and entries a build may show.
enum IllustrationEligibility: Hashable, Sendable {
    /// The app: a production manifest, and only entries with a recorded approval.
    case production
    /// Tests and Debug previews: an `example` manifest whose entries claim no approval.
    /// `withheld` stands in for "not approved", so that path can be tested too.
    case testFixtures(withheld: Set<String> = [])
#if DEBUG
    /// The owner's look at unapproved candidates in a Debug build: a `pilot` manifest, whose
    /// entries say they are not approved. Release and Internal can't express this.
    case pilot
#endif

    var purpose: String {
        switch self {
        case .production: "production"
        case .testFixtures: "example"
#if DEBUG
        case .pilot: "pilot"
#endif
        }
    }

    /// Production files are checked when the pack is built, and iOS checks the app's signature.
    var verifiesChecksums: Bool { purpose == "pilot" }

    func admits(_ asset: SpeciesIllustration) -> Bool {
        switch self {
        case .production: asset.productionEligible
        case .testFixtures(let withheld): !asset.productionEligible && !withheld.contains(asset.assetID)
#if DEBUG
        case .pilot: !asset.productionEligible && asset.pilot != nil
#endif
        }
    }
}

/// Something wrong with illustrations, for developers. Never shown to divers, never about a
/// diver's photo, and separate from catalogue failures.
struct IllustrationDiagnostic: Hashable, Sendable {
    enum Code: String, Sendable {
        case manifestMissing, pilotMissing, manifestInvalid, manifestVersionUnsupported, packIncompatible
        case entryMalformed, entryNotEligible, invalidMapping, revisionMismatch, invalidVariant, unknownSpecies
        case thumbnailUnavailable, resourceMissing, resourceUnreadable, resourceCorrupt, checksumMismatch, unsupportedFormat, decodeFailed
    }
    let code: Code
    var assetID: String? = nil
    var speciesID: UUID? = nil
    var detail: String? = nil

    var message: String {
        ["illustration \(code.rawValue)", assetID.map { "asset=\($0)" }, speciesID.map { "species=\($0.uuidString.lowercased())" }, detail]
            .compactMap { $0 }.joined(separator: " ")
    }
}

/// The illustrations one manifest makes available, indexed by species. Built once.
struct SpeciesIllustrationLibrary: Sendable {
    enum Status: Hashable, Sendable { case ready, missing, invalid, unsupportedVersion, incompatible }

    static let supportedSchemaVersion = 1
    static let empty = SpeciesIllustrationLibrary(status: .missing)

    let status: Status
    /// Best first: the primary, then by view and asset ID.
    private(set) var assets: [UUID: [SpeciesIllustration]] = [:]
    /// Species with a primary illustration, which is what lists and pages show.
    private(set) var illustratedSpeciesIDs: Set<UUID> = []
    private(set) var diagnostics: [IllustrationDiagnostic] = []

    private init(status: Status, diagnostics: [IllustrationDiagnostic] = []) {
        self.status = status
        self.diagnostics = diagnostics
    }

    /// Reads a manifest. One bad entry loses that entry; a bad manifest loses the
    /// illustrations and nothing else.
    init(manifest data: Data?, cataloguePackVersion: Int?, eligibility: IllustrationEligibility = .production) {
        guard let data else {
            self.init(status: .missing, diagnostics: [.init(code: eligibility.purpose == "pilot" ? .pilotMissing : .manifestMissing)]); return
        }
        let decoder = JSONDecoder()
        guard let version = try? decoder.decode(Version.self, from: data) else {
            self.init(status: .invalid, diagnostics: [.init(code: .manifestInvalid)]); return
        }
        guard version.schemaVersion == Self.supportedSchemaVersion else {
            self.init(status: .unsupportedVersion, diagnostics: [.init(code: .manifestVersionUnsupported, detail: "schemaVersion=\(version.schemaVersion)")]); return
        }
        guard let manifest = try? decoder.decode(Manifest.self, from: data), manifest.purpose == eligibility.purpose else {
            self.init(status: .invalid, diagnostics: [.init(code: .manifestInvalid)]); return
        }
        let range = manifest.catalogue
        guard range.packID == "global", let packVersion = cataloguePackVersion, packVersion >= range.minimumPackVersion,
              packVersion <= range.maximumPackVersion ?? .max else {
            self.init(status: .incompatible, diagnostics: [.init(code: .packIncompatible, detail: "catalogue=\(cataloguePackVersion.map(String.init) ?? "unknown")")]); return
        }
        self.init(status: .ready)
        var current: [String: SpeciesIllustration] = [:]
        for entry in manifest.assets {
            guard let asset = entry.asset else { diagnostics.append(.init(code: .entryMalformed, assetID: entry.assetID)); continue }
            if let problem = asset.problem { report(problem, asset); continue }
            guard eligibility.admits(asset) else { report(.entryNotEligible, asset); continue }
            // The contract allows one entry per asset. If two slip through, the newest wins.
            if let other = current[asset.assetID] {
                report(.invalidMapping, asset, "duplicate asset")
                if other.revision >= asset.revision { continue }
            }
            current[asset.assetID] = asset
        }
        for (species, found) in Dictionary(grouping: current.values, by: \.speciesID) {
            let primaries = found.filter(\.primary).sorted { $0.assetID < $1.assetID }
            let lead = primaries.count == 1 && primaries[0].canBePrimary ? primaries[0] : nil
            // Two leads, or an unsuitable one, is a mistake the app can't settle by guessing.
            if lead == nil, let wrong = primaries.first { report(.invalidMapping, wrong, "no single suitable primary") }
            if lead != nil { illustratedSpeciesIDs.insert(species) }
            assets[species] = found.sorted { a, b in
                if (a.assetID == lead?.assetID) != (b.assetID == lead?.assetID) { return a.assetID == lead?.assetID }
                return a.view == b.view ? a.assetID < b.assetID : Self.order(a.view) < Self.order(b.view)
            }
        }
    }

    private mutating func report(_ code: IllustrationDiagnostic.Code, _ asset: SpeciesIllustration, _ detail: String? = nil) {
        diagnostics.append(.init(code: code, assetID: asset.assetID, speciesID: asset.speciesID, detail: detail))
    }

    private static func order(_ view: SpeciesIllustration.View) -> Int { SpeciesIllustration.View.allCases.firstIndex(of: view) ?? 0 }

    func primary(of species: UUID) -> SpeciesIllustration? { illustratedSpeciesIDs.contains(species) ? assets[species]?.first : nil }

    enum Resolution: Hashable, Sendable {
        /// `label` is set when the picture must say what it shows, because it isn't what was asked for.
        case asset(SpeciesIllustration, label: String?)
        case unassigned
        case variantUnavailable
    }

    /// The illustration for a request. Only ever this species' own, and never one variant
    /// passed off as another.
    func resolve(_ request: SpeciesIllustrationRequest) -> Resolution {
        let found = assets[request.speciesID] ?? []
        let primary = primary(of: request.speciesID)
        guard let variant = request.variant else { return primary.map { .asset($0, label: nil) } ?? .unassigned }
        let match = found.first { asset in
            switch variant {
            case .key(let key): asset.variant.key == key
            case .catalogueVariant(let id): asset.variant.catalogueVariantID == id
            }
        }
        if let match { return .asset(match, label: nil) }
        if request.allowsLabelledPrimary, let primary { return .asset(primary, label: primary.variant.label) }
        return .variantUnavailable
    }

    private struct Version: Decodable { let schemaVersion: Int }

    private struct Manifest: Decodable {
        struct Range: Decodable { let packID: String; let minimumPackVersion: Int; let maximumPackVersion: Int? }
        let purpose: String
        let catalogue: Range
        let assets: [Entry]
    }

    /// Decodes to nil rather than throwing, so a malformed entry can't take the rest with it.
    private struct Entry: Decodable {
        let asset: SpeciesIllustration?
        let assetID: String?
        private enum Key: String, CodingKey { case assetID }
        init(from decoder: Decoder) throws {
            asset = try? SpeciesIllustration(from: decoder)
            assetID = asset?.assetID ?? (try? decoder.container(keyedBy: Key.self).decode(String.self, forKey: .assetID))
        }
    }
}

/// What a view asks for. Also the identity of its load: a view showing another request's
/// outcome shows nothing.
struct SpeciesIllustrationRequest: Hashable, Sendable {
    enum Variant: Hashable, Sendable {
        /// The contract's variant key, such as `juvenile`.
        case key(String)
        /// An `appearanceVariants` ID in the species record.
        case catalogueVariant(String)
    }

    let speciesID: UUID
    /// Nil for the species' primary illustration.
    var variant: Variant? = nil
    /// Show the primary, labelled with what it is, when the variant isn't drawn.
    var allowsLabelledPrimary = false
    var rendition: IllustrationRendition = .thumbnail
    /// Only from the file this size is meant to come from, never a stand-in. For comparing
    /// renditions: a stand-in would be judged as the real one.
    var exact = false
}

/// How one picture came to be on screen, for the pilot's diagnostics.
struct IllustrationLoad: Hashable, Sendable {
    /// The file it was decoded from.
    let file: SpeciesIllustration.File
    let fromMemory: Bool
    /// What the view waited, and what reading (with checks) and decoding took when the file was read.
    let waited: Duration
    let reading: Duration
    let decoding: Duration
}

/// The decoded sizes the app keeps. A few fixed sizes, not one per row height, so screens
/// share cached images and a text-size change doesn't decode everything again.
enum IllustrationRendition: Int, Hashable, Sendable {
    case thumbnail = 256
    case medium = 512
    case full = 1_024

    /// The smallest that is sharp at this many pixels on the longest edge.
    static func fitting(pixels: Double) -> IllustrationRendition {
        pixels <= 256 ? .thumbnail : pixels <= 512 ? .medium : .full
    }
}

/// Where one picture is. Only `loading` means waiting; every other state is final until the
/// view asks again.
enum SpeciesIllustrationState: Hashable, Sendable {
    case notRequested
    case loading
    case loaded(LoadedIllustration)
    /// The species has no illustration. Normal, and not an error.
    case unassigned
    case variantUnavailable
    /// The file isn't there.
    case resourceUnavailable
    /// The file is damaged, or isn't what the manifest says it is.
    case invalidAsset
    case unsupportedVersion
    /// A read that may work next time.
    case recoverableFailure

    var image: LoadedIllustration? { if case .loaded(let image) = self { image } else { nil } }
}

struct LoadedIllustration: Hashable, Sendable {
    let asset: SpeciesIllustration
    let image: IllustrationImage
    /// Says what is shown when it isn't the variant asked for.
    let label: String?
    let load: IllustrationLoad

    static func == (a: Self, b: Self) -> Bool {
        a.asset == b.asset && a.label == b.label && a.image.width == b.image.width && a.load.file == b.load.file
    }
    func hash(into hasher: inout Hasher) { hasher.combine(asset); hasher.combine(label) }
}

/// A view's outcome, kept with the request it answers, so a reused row can't show the
/// previous species while its own picture loads.
struct IllustrationSlot: Sendable {
    private var request: SpeciesIllustrationRequest?
    private var outcome = SpeciesIllustrationState.notRequested

    func state(for request: SpeciesIllustrationRequest) -> SpeciesIllustrationState { self.request == request ? outcome : .notRequested }

    mutating func begin(_ request: SpeciesIllustrationRequest) {
        if self.request == request, outcome.image != nil { return }
        self.request = request
        outcome = .loading
    }

    mutating func finish(_ request: SpeciesIllustrationRequest, _ state: SpeciesIllustrationState) {
        if self.request == request { outcome = state }
    }
}
