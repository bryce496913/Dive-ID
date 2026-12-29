#if DEBUG
import Foundation

// What the Debug review gallery lists and counts. Nothing here approves or changes a picture.

/// Which pictures, or which species without one, the gallery shows.
struct GalleryFilter: Hashable, Sendable {
    enum Scope: String, CaseIterable, Sendable {
        case all, new, pilots, notReviewed, flagged, withoutIllustration

        var title: String {
            switch self {
            case .all: "All illustrations"
            case .new: "New candidates"
            case .pilots: "Pilots"
            case .notReviewed: "Not reviewed yet"
            case .flagged: "With a problem noted"
            case .withoutIllustration: "Species without one"
            }
        }
    }

    var scope = Scope.all
    var batch: String?
    var group: String?
    /// Matches common and scientific names, the number and the species ID.
    var text = ""
}

/// How much of the catalogue is illustrated in this build.
struct GalleryOverview: Hashable, Sendable {
    let catalogueSpecies: Int
    let illustrated: Int
    let new: Int
    let pilots: Int
    /// Entries or files this build could not use.
    let failures: Int
    /// The files' sizes, as the manifests give them.
    let bytes: Int

    var without: Int { catalogueSpecies - illustrated }
    var coverage: Double { catalogueSpecies == 0 ? 0 : Double(illustrated) / Double(catalogueSpecies) }
}

/// The gallery's contents: the build's unapproved pictures beside the catalogue's species.
struct IllustrationGallery: Sendable {
    let illustrations: [SpeciesIllustration]
    /// Every species by name, for the list of those without a picture.
    private let catalogue: [Species]
    private let byID: [UUID: Species]
    private let searchText: [UUID: String]
    private let illustrated: Set<UUID>
    let batches: [String]
    let groups: [String]

    init(illustrations: [SpeciesIllustration], species: [Species]) {
        self.illustrations = illustrations
        catalogue = species.sorted { ($0.commonName, $0.scientificName) < ($1.commonName, $1.scientificName) }
        byID = Dictionary(species.map { ($0.id, $0) }) { first, _ in first }
        searchText = byID.mapValues { Self.folded("\($0.commonName) \($0.scientificName) \($0.id.uuidString)") }
        illustrated = Set(illustrations.map(\.speciesID))
        batches = Set(illustrations.compactMap(\.pilot?.batch)).sorted()
        groups = Set(illustrations.compactMap(\.pilot?.group)).sorted()
    }

    func species(_ illustration: SpeciesIllustration) -> Species? { byID[illustration.speciesID] }

    func illustrations(_ filter: GalleryFilter, notes: [PilotReviewNote]) -> [SpeciesIllustration] {
        guard filter.scope != .withoutIllustration else { return [] }
        let words = Self.words(filter.text)
        // By exact picture, so a note on an earlier revision doesn't count as a review of this one.
        let noted = Dictionary(grouping: notes, by: \.subject)
        return illustrations.filter { illustration in
            guard let pilot = illustration.pilot else { return false }
            if let batch = filter.batch, pilot.batch != batch { return false }
            if let group = filter.group, pilot.group != group { return false }
            let own = PilotSubject(illustration).flatMap { noted[$0] } ?? []
            switch filter.scope {
            case .new where pilot.batch == nil, .pilots where pilot.batch != nil, .notReviewed where !own.isEmpty: return false
            case .flagged where !own.contains { $0.observations.contains { $0 != .looksCorrect } }: return false
            default: break
            }
            return matches(words, illustration.speciesID, also: pilot.number)
        }
    }

    /// The batch and group filters don't apply: a species without a picture has neither.
    func speciesWithoutIllustration(_ filter: GalleryFilter) -> [Species] {
        guard filter.scope == .withoutIllustration else { return [] }
        let words = Self.words(filter.text)
        return catalogue.filter { !illustrated.contains($0.id) && matches(words, $0.id) }
    }

    func overview(diagnostics: Set<IllustrationDiagnostic>) -> GalleryOverview {
        let new = illustrations.count { $0.pilot?.batch != nil }
        return GalleryOverview(catalogueSpecies: catalogue.count, illustrated: illustrated.intersection(byID.keys).count, new: new, pilots: illustrations.count - new,
                               // No approved manifest is normal until the first approvals.
                               failures: diagnostics.count { $0.code != .manifestMissing },
                               bytes: illustrations.reduce(0) { $0 + ($1.display.bytes ?? 0) + ($1.thumbnail.bytes ?? 0) })
    }

    private func matches(_ words: [String], _ id: UUID, also number: String = "") -> Bool {
        words.isEmpty || words.allSatisfy { (searchText[id]?.contains($0) ?? false) || number.hasPrefix($0) }
    }

    private static func folded(_ text: String) -> String { text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
    private static func words(_ text: String) -> [String] { folded(text).split(whereSeparator: \.isWhitespace).map(String.init) }
}
#endif
