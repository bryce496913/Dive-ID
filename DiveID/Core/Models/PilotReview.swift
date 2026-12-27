#if DEBUG
import Foundation
import Observation

// The pilot gallery's presentation trials, review notes and export (Docs/assets/PILOT_REVIEW.md).
// Debug builds only. Nothing here approves an illustration, and nothing leaves the phone
// unless the owner shares it.

/// How the gallery is asked to draw the pilots. The default is the app's own presentation.
struct PilotPresentation: Codable, Hashable, Sendable {
    /// Height of the picture's frame in a row. The frame is 4:3, as everywhere in the app.
    enum RowSize: String, Codable, CaseIterable, Sendable {
        case appDefault, pt64, pt72, pt96, pt108

        /// Nil follows the app: 64 pt, growing with the text size. The rest are exact.
        var points: Double? {
            switch self {
            case .appDefault: nil
            case .pt64: 64
            case .pt72: 72
            case .pt96: 96
            case .pt108: 108
            }
        }
        var title: String { points.map { "\(Int($0)) pt" } ?? "App default" }
    }

    enum Rendition: String, Codable, CaseIterable, Sendable {
        case appDefault, thumbnail, medium, full

        /// Nil lets the app choose by size.
        var rendition: IllustrationRendition? {
            switch self {
            case .appDefault: nil
            case .thumbnail: .thumbnail
            case .medium: .medium
            case .full: .full
            }
        }
        var title: String {
            switch self {
            case .appDefault: "App default"
            case .thumbnail: "A. Thumbnail, 256 px"
            case .medium: "B. Display at 512 px"
            case .full: "C. Display, 1,024 px"
            }
        }
    }

    enum Background: String, Codable, CaseIterable, Sendable {
        case plate, screen, black, lightGrey, white

        var title: String {
            switch self {
            case .plate: "App plate"
            case .screen: "App screen"
            case .black: "Black"
            case .lightGrey: "Light grey"
            case .white: "White"
            }
        }
    }

    var rowSize = RowSize.appDefault
    var rendition = Rendition.appDefault
    var background = Background.plate

    var summary: String { "Row: \(rowSize.title). Picture: \(rendition.title). Background: \(background.title)." }
}

/// Pinch and pan for the full-screen view. The offset is in points from the centre, and never
/// lets the edge of the page come inside the screen.
struct PilotZoom: Equatable, Sendable {
    static let range = 1.0...8.0
    private(set) var scale = 1.0
    private(set) var offset = CGSize.zero

    var isZoomed: Bool { scale > 1 }

    /// Scales about a point, given from the centre, so what is under the fingers stays there.
    mutating func zoom(to newScale: Double, about point: CGSize, in size: CGSize) {
        let target = min(max(newScale, Self.range.lowerBound), Self.range.upperBound)
        let change = target / scale
        offset = CGSize(width: point.width - (point.width - offset.width) * change, height: point.height - (point.height - offset.height) * change)
        scale = target
        clamp(in: size)
    }

    mutating func pan(to newOffset: CGSize, in size: CGSize) { offset = newOffset; clamp(in: size) }

    mutating func reset() { self = PilotZoom() }

    private mutating func clamp(in size: CGSize) {
        let limit = CGSize(width: size.width * (scale - 1) / 2, height: size.height * (scale - 1) / 2)
        offset = CGSize(width: min(max(offset.width, -limit.width), limit.width), height: min(max(offset.height, -limit.height), limit.height))
    }
}

enum PilotObservation: String, Codable, CaseIterable, Sendable {
    case looksCorrect, tooSmall, tooLarge, poorContrast, croppedAnatomy, incorrectAppearance
    case transparencyIssue, needsArtworkRevision, needsScientificReview, other

    var title: String {
        switch self {
        case .looksCorrect: "Looks correct"
        case .tooSmall: "Too small"
        case .tooLarge: "Too large"
        case .poorContrast: "Poor contrast"
        case .croppedAnatomy: "Cropped anatomy"
        case .incorrectAppearance: "Incorrect appearance"
        case .transparencyIssue: "Transparency issue"
        case .needsArtworkRevision: "Needs artwork revision"
        case .needsScientificReview: "Needs scientific review"
        case .other: "Other"
        }
    }
}

extension Set<PilotObservation> {
    /// "Looks correct" can't stand beside a fault, nor "too small" beside "too large".
    mutating func toggle(_ observation: PilotObservation) {
        if remove(observation) != nil { return }
        switch observation {
        case .looksCorrect: removeAll()
        case .tooSmall: subtract([.tooLarge, .looksCorrect])
        case .tooLarge: subtract([.tooSmall, .looksCorrect])
        default: remove(.looksCorrect)
        }
        insert(observation)
    }
}

/// The exact pictures a note is about. A new revision is another subject, so an old note is
/// never taken for a view of it.
struct PilotSubject: Codable, Hashable, Sendable {
    let pilotID: String
    let speciesID: UUID
    let assetID: String
    let revision: Int
    let displaySHA256: String
    let thumbnailSHA256: String

    init?(_ illustration: SpeciesIllustration) {
        guard let pilot = illustration.pilot, let display = illustration.display.sha256, let thumbnail = illustration.thumbnail.sha256 else { return nil }
        pilotID = pilot.number
        speciesID = illustration.speciesID
        assetID = illustration.assetID
        revision = illustration.revision
        displaySHA256 = display
        thumbnailSHA256 = thumbnail
    }
}

/// The device and system. The model identifier only: the phone's name can hold its owner's.
struct PilotDevice: Codable, Hashable, Sendable {
    let model: String
    let system: String

    static let current: PilotDevice = {
        var info = utsname()
        uname(&info)
        let machine = withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"].map { "\($0) (simulator)" }
        return PilotDevice(model: simulated ?? machine, system: ProcessInfo.processInfo.operatingSystemVersionString)
    }()
}

struct PilotReviewNote: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    let subject: PilotSubject
    let observations: [PilotObservation]
    let note: String
    let presentation: PilotPresentation
    let device: PilotDevice
    let createdAt: Date
}

/// Notes in a file of their own, apart from dives, sightings and feedback.
struct PilotReviewStore: Sendable {
    let file: URL

    static func standard() throws -> PilotReviewStore {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        // UI tests name a folder of their own, so they never touch the owner's notes.
        let folder = UserDefaults.standard.string(forKey: "pilotReviewFolder") ?? "PilotReview"
        return PilotReviewStore(file: support.appendingPathComponent(folder, isDirectory: true).appendingPathComponent("notes.json"))
    }

    private struct Contents: Codable { var schemaVersion = 1; var notes: [PilotReviewNote] }

    /// A file that can't be read is set aside, never overwritten, and the caller is told.
    func load() throws -> [PilotReviewNote] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        let data = try Data(contentsOf: file)
        do {
            let contents = try Self.decoder.decode(Contents.self, from: data)
            guard contents.schemaVersion == 1 else { throw CocoaError(.fileReadCorruptFile) }
            return contents.notes
        } catch {
            let aside = file.deletingLastPathComponent().appendingPathComponent("notes-unreadable-\(UUID().uuidString).json")
            try FileManager.default.moveItem(at: file, to: aside)
            throw CocoaError(.fileReadCorruptFile)
        }
    }

    func save(_ notes: [PilotReviewNote]) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encoder.encode(Contents(notes: notes)).write(to: file, options: .atomic)
    }

    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

/// One picture as it was last loaded from its file, or failed to be.
struct PilotMeasurement: Codable, Hashable, Sendable {
    let pilotID: String
    let revision: Int
    let requestedPixels: Int
    /// Nil when nothing was drawn.
    var file: String?
    var drawnWidth: Int?
    var drawnHeight: Int?
    var waitedMilliseconds: Double?
    var readingMilliseconds: Double?
    var decodingMilliseconds: Double?
    var decodedBytes: Int?
    var failure: String?

    init(_ illustration: SpeciesIllustration, _ request: SpeciesIllustrationRequest, _ state: SpeciesIllustrationState) {
        pilotID = illustration.pilot?.number ?? ""
        revision = illustration.revision
        requestedPixels = request.rendition.rawValue
        guard let loaded = state.image else { failure = "\(state)"; return }
        if loaded.asset != illustration { failure = "another revision was drawn: r\(loaded.asset.revision)" }
        file = loaded.load.file.path
        drawnWidth = loaded.image.width
        drawnHeight = loaded.image.height
        waitedMilliseconds = loaded.load.waited.milliseconds
        readingMilliseconds = loaded.load.reading.milliseconds
        decodingMilliseconds = loaded.load.decoding.milliseconds
        decodedBytes = loaded.image.byteCount
    }
}

extension Duration {
    /// To a hundredth.
    var milliseconds: Double { (self / .milliseconds(1) * 100).rounded() / 100 }
}

/// What the owner brings back. It holds only what is listed here: no photos, dives,
/// sightings, places or names.
struct PilotReviewExport: Codable, Hashable, Sendable {
    struct App: Codable, Hashable, Sendable { let version: String; let build: String; let configuration: String }
    struct Pilot: Codable, Hashable, Sendable {
        let subject: PilotSubject
        let commonName: String
        let scientificName: String
        let displayWidth: Int, displayHeight: Int
        let displayBytes: Int?, thumbnailBytes: Int?
        let scientificQA: String, technicalQA: String, severity: String
        let productionEligible: Bool
        /// Notes on exactly these pictures.
        let notes: [PilotReviewNote]
    }
    struct Memory: Codable, Hashable, Sendable { let cachedPictureBytes: Int; let cacheLimitBytes: Int }

    var schemaVersion = 1
    var kind = "dive-id-pilot-review"
    var meaning = "Observations from a development build. Not an approval of any illustration."
    let exportedAt: Date
    let device: PilotDevice
    let app: App
    let presentation: PilotPresentation
    let pilots: [Pilot]
    /// Notes on pictures this build no longer shows. They don't apply to the current ones.
    let earlierNotes: [PilotReviewNote]
    let measurements: [PilotMeasurement]
    let memory: Memory
    let failures: [String]

    init(illustrations: [SpeciesIllustration], names: [UUID: (common: String, scientific: String)], notes: [PilotReviewNote], presentation: PilotPresentation,
         measurements: [PilotMeasurement], cachedBytes: Int, diagnostics: [String], app: App, device: PilotDevice = .current, now: Date = .now) {
        exportedAt = now
        self.device = device
        self.app = app
        self.presentation = presentation
        let ordered = notes.sorted { $0.createdAt < $1.createdAt }
        pilots = illustrations.compactMap { illustration in
            guard let subject = PilotSubject(illustration), let pilot = illustration.pilot else { return nil }
            let name = names[illustration.speciesID]
            return Pilot(subject: subject, commonName: name?.common ?? "Not in the catalogue", scientificName: name?.scientific ?? "",
                         displayWidth: illustration.display.width, displayHeight: illustration.display.height,
                         displayBytes: illustration.display.bytes, thumbnailBytes: illustration.thumbnail.bytes,
                         scientificQA: pilot.scientificQA, technicalQA: pilot.technicalQA, severity: pilot.severity,
                         productionEligible: illustration.productionEligible, notes: ordered.filter { $0.subject == subject })
        }
        let current = Set(pilots.map(\.subject))
        earlierNotes = ordered.filter { !current.contains($0.subject) }
        self.measurements = measurements.sorted { ($0.pilotID, $0.requestedPixels) < ($1.pilotID, $1.requestedPixels) }
        memory = Memory(cachedPictureBytes: cachedBytes, cacheLimitBytes: SpeciesIllustrationStore.cacheByteLimit)
        failures = self.measurements.compactMap { m in m.failure.map { "\(m.pilotID) r\(m.revision) at \(m.requestedPixels) px: \($0)" } } + diagnostics.sorted()
    }

    /// The same review to read or paste into a chat.
    var summary: String {
        var lines = ["# Dive ID pilot review", "", meaning, "",
                     "- Exported: \(exportedAt.formatted(.iso8601))",
                     "- Device: \(device.model), \(device.system)",
                     "- App: \(app.version) (\(app.build)), \(app.configuration)",
                     "- Presentation when exported: \(presentation.summary)",
                     "- Reviewed: \(pilots.filter { !$0.notes.isEmpty }.count) of \(pilots.count)", "", "## Notes", ""]
        for pilot in pilots {
            lines.append("### \(pilot.subject.pilotID) \(pilot.commonName), r\(pilot.subject.revision)")
            lines += pilot.notes.isEmpty ? ["Not reviewed."] : pilot.notes.map(Self.line)
            lines.append("")
        }
        if !earlierNotes.isEmpty {
            lines += ["## Notes on earlier pictures, not carried over", ""]
            lines += earlierNotes.map { "- \($0.subject.pilotID) r\($0.subject.revision): " + Self.line($0).dropFirst(2) } + [""]
        }
        let decoded = measurements.compactMap(\.decodingMilliseconds)
        lines += ["## Loading", "", measurements.isEmpty ? "Not measured. Tap \"Load every picture\" first."
                    : "\(measurements.count) loads measured. Slowest decode: \(decoded.max().map { "\($0) ms" } ?? "none"). Pictures in memory: \(memory.cachedPictureBytes / 1_000_000) MB of at most \(memory.cacheLimitBytes / 1_000_000) MB.",
                  "", "## Failures", ""]
        lines += failures.isEmpty ? ["None recorded."] : failures.map { "- \($0)" }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func line(_ note: PilotReviewNote) -> String {
        let text = note.note.split(whereSeparator: \.isNewline).joined(separator: " ")
        return "- " + note.observations.map(\.title).joined(separator: ", ") + (text.isEmpty ? "" : "\(note.observations.isEmpty ? "" : ": ")\(text)") + " (\(note.presentation.summary))"
    }

    /// Writes both files to a temporary folder for the share sheet.
    func write(to directory: URL = FileManager.default.temporaryDirectory) throws -> [URL] {
        let folder = directory.appendingPathComponent("PilotReview", isDirectory: true)
        // Only ever this function's own last export.
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = "DiveID-pilot-review-" + exportedAt.formatted(.iso8601.dateSeparator(.omitted).timeSeparator(.omitted))
        let json = folder.appendingPathComponent(name + ".json"), text = folder.appendingPathComponent(name + ".md")
        try PilotReviewStore.encoder.encode(self).write(to: json, options: .atomic)
        try Data(summary.utf8).write(to: text, options: .atomic)
        return [json, text]
    }
}

/// The gallery's settings, notes and measurements.
@MainActor @Observable
final class PilotReviewModel {
    enum Screen: String, Hashable, Sendable { case list, preview, fullScreen }

    struct Shown: Hashable, Sendable { let request: SpeciesIllustrationRequest; let state: SpeciesIllustrationState }

    var presentation = PilotPresentation()
    var showsDetails = false
    private(set) var notes: [PilotReviewNote] = []
    /// Something went wrong with the notes file.
    private(set) var problem: String?
    private(set) var loadCheck: String?
    private var shown: [String: Shown] = [:]
    @ObservationIgnored private(set) var measurements: [String: PilotMeasurement] = [:]
    @ObservationIgnored private let store: PilotReviewStore?

    init(store: PilotReviewStore? = try? .standard()) {
        self.store = store
        guard let store else { problem = "There is nowhere to keep notes on this device."; return }
        do { notes = try store.load() } catch { problem = "Earlier notes could not be read. The file was kept, and new notes start empty." }
    }

    func notes(for illustration: SpeciesIllustration) -> [PilotReviewNote] {
        guard let subject = PilotSubject(illustration) else { return [] }
        return notes.filter { $0.subject == subject }
    }

    /// Notes on this species' other pictures: shown as history, never as a view of this one.
    func earlierNotes(for illustration: SpeciesIllustration) -> [PilotReviewNote] {
        notes.filter { $0.subject.assetID == illustration.assetID && $0.subject != PilotSubject(illustration) }
    }

    @discardableResult
    func add(_ observations: Set<PilotObservation>, _ text: String, about illustration: SpeciesIllustration, now: Date = .now) -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let subject = PilotSubject(illustration), !observations.isEmpty || !text.isEmpty else { return false }
        return replace(notes + [PilotReviewNote(id: UUID(), subject: subject, observations: PilotObservation.allCases.filter(observations.contains), note: text,
                                                presentation: presentation, device: .current,
                                                // Whole seconds, as the file keeps them, so a note reads back the same.
                                                createdAt: Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down)))])
    }

    func delete(_ note: PilotReviewNote) { replace(notes.filter { $0.id != note.id }) }

    /// Keeps what is on screen the same as what is on disk.
    @discardableResult
    private func replace(_ new: [PilotReviewNote]) -> Bool {
        do {
            guard let store else { throw CocoaError(.fileWriteUnknown) }
            try store.save(new)
            notes = new
            problem = nil
            return true
        } catch {
            problem = "The note could not be saved. Check the storage left on this device and try again."
            return false
        }
    }

    // MARK: What was drawn

    func shown(_ illustration: SpeciesIllustration, on screen: Screen) -> Shown? { shown["\(screen.rawValue) \(illustration.assetID)"] }

    func record(_ illustration: SpeciesIllustration, _ request: SpeciesIllustrationRequest, _ state: SpeciesIllustrationState, on screen: Screen) {
        let new = Shown(request: request, state: state), key = "\(screen.rawValue) \(illustration.assetID)"
        if shown[key] != new || state.image?.load != shown[key]?.state.image?.load { shown[key] = new }
        measure(illustration, request, state)
    }

    /// A picture from memory took no reading or decoding, so it isn't a measurement.
    private func measure(_ illustration: SpeciesIllustration, _ request: SpeciesIllustrationRequest, _ state: SpeciesIllustrationState) {
        guard state.image?.load.fromMemory != true else { return }
        measurements["\(illustration.assetID) \(request.rendition.rawValue)"] = PilotMeasurement(illustration, request, state)
    }

    /// Reads every file again, each at its own size, and says which failed. The 512 px size is
    /// made from the display file, so it is counted apart.
    func loadAll(_ pilots: [SpeciesIllustration], from store: SpeciesIllustrationStore) async {
        loadCheck = "Loading…"
        await store.releaseMemory()
        var loaded: [IllustrationRendition: Int] = [:], failed: [String] = [], waited: [IllustrationRendition: Double] = [:]
        for rendition in [IllustrationRendition.thumbnail, .medium, .full] {
            for pilot in pilots {
                let request = SpeciesIllustrationRequest(speciesID: pilot.speciesID, variant: .key(pilot.variant.key), rendition: rendition, exact: true)
                let state = await store.load(request)
                measure(pilot, request, state)
                if state.image?.asset == pilot { loaded[rendition, default: 0] += 1 } else { failed.append("\(pilot.pilot?.number ?? "") at \(rendition.rawValue) px") }
                waited[rendition, default: 0] += state.image?.load.waited.milliseconds ?? 0
            }
        }
        let time = { (rendition: IllustrationRendition) in Int(waited[rendition] ?? 0) }
        loadCheck = (["\(loaded[.thumbnail, default: 0] + loaded[.full, default: 0]) of \(2 * pilots.count) pictures loaded.",
                      "Also at 512 px: \(loaded[.medium, default: 0]) of \(pilots.count).",
                      "Thumbnails: \(time(.thumbnail)) ms. 512 px: \(time(.medium)) ms. Full size: \(time(.full)) ms.",
                      "In memory: \(await store.cachedByteCount / 1_000_000) MB of at most \(SpeciesIllustrationStore.cacheByteLimit / 1_000_000) MB."]
                     + (failed.isEmpty ? [] : ["Failed: " + failed.joined(separator: ", ")])).joined(separator: "\n")
    }

    /// Writes the review and returns its files, for the share sheet.
    func export(_ pilots: [SpeciesIllustration], names: [UUID: (common: String, scientific: String)], from store: SpeciesIllustrationStore, app: AppInfo = .current,
                to directory: URL = FileManager.default.temporaryDirectory) async -> [URL]? {
        let diagnostics = await store.diagnostics.filter { $0.code != .manifestMissing }.map(\.message)
        let review = PilotReviewExport(illustrations: pilots, names: names, notes: notes, presentation: presentation, measurements: Array(measurements.values),
                                       cachedBytes: await store.cachedByteCount, diagnostics: diagnostics,
                                       app: .init(version: app.version, build: app.build, configuration: app.channel))
        do { return try review.write(to: directory) } catch { problem = "The export could not be written. Check the storage left on this device."; return nil }
    }
}
#endif
