import Foundation

/// Credits for catalogue content licensed CC BY-NC 4.0 by FishBase and SeaLifeBase.
/// The licence requires credit to the creators, a licence notice and link, a link to
/// each record's source page and a statement that Dive ID modified the content.
struct CatalogueCredit: Hashable, Sendable {
    let name: String
    let citation: String
    let release: String
    let websiteURL: String
}

/// A species photo's credit for Data Sources and Credits.
struct PhotoCredit: Hashable, Sendable {
    let commonName: String
    let scientificName: String
    let image: BundledSpeciesImage
}

enum CatalogueAttribution {
    /// The pinned bulk-data release (Tools/FishBaseIntake/release_manifest.json).
    static let release = "v26.06"
    static let licenseName = "CC BY-NC 4.0"
    static let licenseURL = "https://creativecommons.org/licenses/by-nc/4.0/"

    static let credits: [CatalogueCredit] = [
        CatalogueCredit(name: "FishBase",
                        citation: "Froese, R. and D. Pauly. Editors. 2026. FishBase. World Wide Web electronic publication. www.fishbase.org.",
                        release: release, websiteURL: "https://www.fishbase.org"),
        CatalogueCredit(name: "SeaLifeBase",
                        citation: "Palomares, M.L.D. and D. Pauly. Editors. 2026. SeaLifeBase. World Wide Web electronic publication. www.sealifebase.org.",
                        release: release, websiteURL: "https://www.sealifebase.org")
    ]

    static let licenseNotice = "Species text and data from FishBase and SeaLifeBase are licensed under \(licenseName) and are used non-commercially."
    static let modificationNotice = "Dive ID changed this content: facts were summarised in new wording, mapped to Dive ID's descriptive vocabulary and ranges, and grouped into dive regions. FishBase and SeaLifeBase do not endorse Dive ID."
    /// For the search evidence beside the records (`SpeciesEnrichment`), which no species page shows.
    static let searchEvidenceNotice = "To find species by description, Dive ID also uses details from FishBase and SeaLifeBase descriptions, from Wikipedia articles in English, German, French, Spanish and Italian (June 2023, by their contributors, CC BY-SA 3.0) and, for some species, from other published descriptions and the colours seen in iNaturalist photographs. Dive ID turned them into its own terms for colours, markings and places on the body. Nobody has reviewed them species by species, and species pages do not show them."
    static let searchEvidenceLicenseURL = "https://creativecommons.org/licenses/by-sa/3.0/"
    static let perRecordNotice = "Each species page links to its source record and cites its main reference."

    /// One line per source of a species, citing its reference and licence, with the
    /// source page link the licence asks for.
    static func sourceLines(for sources: [SpeciesDataSourceReference]) -> [(text: String, url: URL?)] {
        sources.map { source in
            var parts = [source.sourceName]
            if let reference = source.citationReference, !reference.isEmpty { parts.append("Reference: \(reference)") }
            if let license = source.sourceLicense, !license.isEmpty { parts.append(license) }
            return (parts.joined(separator: " — "), URL(string: source.sourceURL))
        }
    }

    static let photoNotice = "Species photos are by the photographers named, from iNaturalist observations, under the licence shown with each. Dive ID resized them; the photographers do not endorse Dive ID."

    /// The one photo in the app that no species shows: development builds use it to check
    /// photo recognition on the device (`BundledPhotoIndexProvider.parityPhotoDirectory`).
    static let recognitionPhotoCredit = "The app includes one test photo for photo recognition, which it never shows as a species picture: Atlantic Blue Tang © Kostas Aristeidou, CC BY-NC 4.0, iNaturalist photo 164616342. Dive ID resized it."
    static let recognitionPhotoURL = "https://www.inaturalist.org/photos/164616342"

    /// One credit per bundled photo across the given packs, by species name. A region drawn
    /// from Global repeats Global's records, so each photo is listed once. Packs exposed in a
    /// Release build hold only approved records, and only approved photos are bundled.
    static func photoCredits(in packs: [OfflineIdentificationPack]) -> [PhotoCredit] {
        var seen = Set<String>()
        var credits: [PhotoCredit] = []
        for profile in packs.flatMap(\.profiles) {
            guard let image = profile.bundledImage, image.isPhoto, seen.insert(image.fileName).inserted else { continue }
            credits.append(PhotoCredit(commonName: profile.commonName, scientificName: profile.scientificName, image: image))
        }
        return credits.sorted {
            let order = $0.commonName.localizedStandardCompare($1.commonName)
            return order == .orderedSame ? $0.image.fileName < $1.image.fileName : order == .orderedAscending
        }
    }
}
