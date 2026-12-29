import Foundation

/// What sources say about a species' looks beyond its record, with each colour and marking kept
/// on the part and the form it belongs to. Made by `Tools/Identification/enrich.py`, which keeps
/// the evidence for every line. The records stay as they are; the search reads both.
///
/// Optional: without the file, or with a part it can't read, the search uses the records alone.
struct SpeciesEnrichment: Sendable, Hashable {
    /// Changes with the file, so that prepared searches are rebuilt.
    let version: String
    let forms: [UUID: [Form]]
    /// In how many of five Wikipedias a species has an article: how widely it is known, and so
    /// how likely a diver is to have met it. Never evidence. Empty when the file doesn't say.
    var languages: [UUID: Int] = [:]
    static let mostLanguages = 5
    static let none = SpeciesEnrichment(version: "", forms: [:])
    static let supportedSchema = 1

    /// One form of a species, in the file's short notation:
    /// colours "tail:yellow" and "tail!:white" (its edge), patterns "stripes:white:side:vertical:2-3".
    struct Form: Sendable, Hashable, Decodable {
        var form = "main"
        var colors: [String] = [], patterns: [String] = [], features: [String] = [], shapes: [String] = [], habitats: [String] = [], behaviors: [String] = []
        /// Statements of the record its own source contradicts, as colours.
        var superseded: [String] = []
        /// The colours, patterns and features above that nobody could compare with the page they were found on.
        var unconfirmed: Set<String> = []

        enum CodingKeys: String, CodingKey { case form, c, p, f, s, h, b, x, u }
        init(from decoder: any Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            form = try values.decode(String.self, forKey: .form)
            func list(_ key: CodingKeys) -> [String] { (try? values.decodeIfPresent([String].self, forKey: key)) ?? [] }
            colors = list(.c); patterns = list(.p); features = list(.f); shapes = list(.s); habitats = list(.h); behaviors = list(.b); superseded = list(.x); unconfirmed = Set(list(.u))
        }
        init(form: String = "main", colors: [String] = [], patterns: [String] = [], features: [String] = [], shapes: [String] = [], habitats: [String] = [], behaviors: [String] = [], superseded: [String] = [], unconfirmed: Set<String> = []) {
            self.form = form; self.colors = colors; self.patterns = patterns; self.features = features; self.shapes = shapes; self.habitats = habitats; self.behaviors = behaviors; self.superseded = superseded; self.unconfirmed = unconfirmed
        }
    }

    init(version: String, forms: [UUID: [Form]], languages: [UUID: Int] = [:]) { self.version = version; self.forms = forms; self.languages = languages }

    /// Nil for a file this version of the app can't use.
    init?(data: Data) {
        struct File: Decodable { let schemaVersion: Int; let species: [String: [Form]]; let languages: [String: [String]]? }
        guard let file = try? JSONDecoder().decode(File.self, from: data), file.schemaVersion == Self.supportedSchema else { return nil }
        self.init(version: StableDigest.fnv1a64Hex(data), forms: Dictionary(file.species.compactMap { key, value in UUID(uuidString: key).map { ($0, value) } }, uniquingKeysWith: { first, _ in first }),
                  languages: (file.languages ?? [:]).reduce(into: [:]) { known, item in
                      guard let count = Int(item.key), (1...Self.mostLanguages).contains(count) else { return }
                      for id in item.value.compactMap(UUID.init(uuidString:)) { known[id] = count }
                  })
    }

    /// The part of it about some of the species, for a region or a filtered catalogue.
    func covering(_ profiles: [LocalSpeciesProfile]) -> SpeciesEnrichment {
        guard !forms.isEmpty || !languages.isEmpty else { return self }
        return SpeciesEnrichment(version: version, forms: profiles.reduce(into: [:]) { kept, profile in if let own = forms[profile.id] { kept[profile.id] = own } },
                                 languages: profiles.reduce(into: [:]) { kept, profile in kept[profile.id] = languages[profile.id] })
    }
}

// MARK: - Reading the notation

extension SpeciesEnrichment {
    struct ColorFact: Hashable, Sendable {
        /// Nil for a colour the animal can have, with no place given.
        let region: BodyRegion?
        let colors: ColorSet
        let isEdge: Bool
        var isUnconfirmed = false
    }

    /// Nil for a colour or part this version doesn't know; the rest of the species still counts.
    static func color(_ text: String) -> ColorFact? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let isEdge = parts[0].hasSuffix("!"), name = String(isEdge ? parts[0].dropLast() : parts[0]), colors = colorSet(parts[1])
        guard !colors.isEmpty else { return nil }
        if name == "listed" { return ColorFact(region: nil, colors: colors, isEdge: false) }
        guard let region = regions[name] else { return nil }
        return ColorFact(region: region, colors: colors, isEdge: isEdge)
    }

    static func pattern(_ text: String, source: TraitSource = .supplement) -> SpeciesIdentificationProfile.Pattern? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard let kind = kinds[parts[0]], parts.count <= 5 else { return nil }
        func part(_ index: Int) -> String? { parts.indices.contains(index) && !parts[index].isEmpty ? parts[index] : nil }
        var pattern = SpeciesIdentificationProfile.Pattern(kind: kind, source: source)
        if let colors = part(1) { pattern.colors = colorSet(Substring(colors)) }
        if let place = part(2) {
            guard let region = regions[place] else { return nil }
            pattern.region = region == .body ? nil : region
        }
        pattern.orientation = part(3).flatMap(PatternOrientation.init)
        if let count = part(4)?.split(separator: "-").compactMap({ Int($0) }), count.count == 2, count[0] <= count[1] { pattern.count = count[0]...count[1] }
        return pattern
    }

    /// "Dark" is black or brown: sources use it when they don't say which.
    private static func colorSet(_ names: Substring) -> ColorSet {
        names.split(separator: ",").reduce(into: ColorSet()) { set, name in
            if name == "dark" { set.formUnion([ColorSet(.black), ColorSet(.brown)]) } else { set.formUnion(ColorSet(names: [String(name)])) }
        }
    }
    private static let regions = Dictionary(uniqueKeysWithValues: BodyRegion.allCases.map { (String(describing: $0), $0) })
    private static let kinds = Dictionary(uniqueKeysWithValues: PatternKind.allCases.map { (String(describing: $0), $0) })
    static let shapes = Dictionary(uniqueKeysWithValues: ShapeClass.allCases.map { (String(describing: $0), $0) })
    static let features = Dictionary(uniqueKeysWithValues: AnatomyFeature.allCases.map { (String(describing: $0), $0) })
}
