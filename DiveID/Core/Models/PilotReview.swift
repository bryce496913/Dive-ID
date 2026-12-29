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
        // A pinch that starts with both fingers on one spot can report no real number.
        guard newScale.isFinite, point.width.isFinite, point.height.isFinite else { return }
        let target = min(max(newScale, Self.range.lowerBound), Self.range.upperBound)
        let change = target / scale
        offset = CGSize(width: point.width - (point.width - offset.width) * change, height: point.height - (point.height - offset.height) * change)
        scale = target
        clamp(in: size)
    }

    mutating func pan(to newOffset: CGSize, in size: CGSize) {
        guard newOffset.width.isFinite, newOffset.height.isFinite else { return }
        offset = newOffset
        clamp(in: size)
    }

    mutating func reset() { self = PilotZoom() }

    /// Also called when the space itself changes, as when the phone turns.
    mutating func clamp(in size: CGSize) {
        let limit = CGSize(width: size.width * (scale - 1) / 2, height: size.height * (scale - 1) / 2)
        offset = CGSize(width: min(max(offset.width, -limit.width), limit.width), height: min(max(offset.height, -limit.height), limit.height))
    }
}

enum PilotObservation: String, Codable, CaseIterable, Sendable {
    case looksCorrect, incorrectSpecies, incorrectAnatomy, incorrectColours, incorrectMarkings
    case positioningProblem, backgroundProblem, imageQualityProblem, needsFurtherReview
    // From the pilot review. No longer offered, but notes made with them still open.
    case tooSmall, tooLarge, poorContrast, croppedAnatomy, incorrectAppearance
    case transparencyIssue, needsArtworkRevision, needsScientificReview, other

    /// What the gallery offers.
    static let offered: [PilotObservation] = [.looksCorrect, .incorrectSpecies, .incorrectAnatomy, .incorrectColours, .incorrectMarkings,
                                              .positioningProblem, .backgroundProblem, .imageQualityProblem, .needsFurtherReview]

    var title: String {
        switch self {
        case .looksCorrect: "Looks correct"
        case .incorrectSpecies: "Incorrect species"
        case .incorrectAnatomy: "Incorrect anatomy"
        case .incorrectColours: "Incorrect colours"
        case .incorrectMarkings: "Incorrect markings"
        case .positioningProblem: "Cropping or positioning problem"
        case .backgroundProblem: "Background problem"
        case .imageQualityProblem: "Image quality problem"
        case .needsFurtherReview: "Needs further review"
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

/// A note being written: kept as it goes, so leaving the page or the app doesn't lose it.
struct PilotDraft: Codable, Hashable, Sendable {
    var observations: Set<PilotObservation> = []
    var note = ""

    var isEmpty: Bool { observations.isEmpty && note.allSatisfy(\.isWhitespace) }
}

/// Notes in a file of their own, apart from dives, sightings and feedback.
struct PilotReviewStore: Sendable {
    let file: URL

    struct Contents: Equatable, Sendable {
        var notes: [PilotReviewNote] = []
        var drafts: [PilotSubject: PilotDraft] = [:]
    }

    /// The file was no review this build can read, and is now beside `file` under another name.
    struct SetAside: Error {}

    static func standard() throws -> PilotReviewStore {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        // UI tests name a folder of their own, so they never touch the owner's notes.
        let folder = UserDefaults.standard.string(forKey: "pilotReviewFolder") ?? "PilotReview"
        return PilotReviewStore(file: support.appendingPathComponent(folder, isDirectory: true).appendingPathComponent("notes.json"))
    }

    private struct Document: Codable {
        struct Draft: Codable { let subject: PilotSubject; let draft: PilotDraft }
        var schemaVersion = 1
        var notes: [PilotReviewNote]
        /// Added in CC-004B. Older files have none, and an older build skips them.
        var drafts: [Draft]?
    }

    /// Damaged contents are set aside and reported as `SetAside`. Any other error means the file
    /// is still where it was, unread, so it must not be saved over.
    func load() throws -> Contents {
        let data: Data
        do { data = try Data(contentsOf: file) } catch CocoaError.fileReadNoSuchFile { return Contents() }
        if let document = try? Self.decoder.decode(Document.self, from: data), document.schemaVersion == 1 {
            return Contents(notes: document.notes, drafts: Dictionary((document.drafts ?? []).map { ($0.subject, $0.draft) }) { $1 })
        }
        try FileManager.default.moveItem(at: file, to: file.deletingLastPathComponent().appendingPathComponent("notes-unreadable-\(UUID().uuidString).json"))
        throw SetAside()
    }

    func save(_ contents: Contents) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let drafts = contents.drafts.map { Document.Draft(subject: $0, draft: $1) }.sorted { $0.subject.pilotID < $1.subject.pilotID }
        try Self.encoder.encode(Document(notes: contents.notes, drafts: drafts.isEmpty ? nil : drafts)).write(to: file, options: .atomic)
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
        let batch: String?, group: String?
        let scientificQA: String, technicalQA: String, severity: String?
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
                         batch: pilot.batch, group: pilot.group,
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
        var lines = ["# Dive ID illustration review", "", meaning, "",
                     "- Exported: \(exportedAt.formatted(.iso8601))",
                     "- Device: \(device.model), \(device.system)",
                     "- App: \(app.version) (\(app.build)), \(app.configuration)",
                     "- Presentation when exported: \(presentation.summary)",
                     "- Reviewed: \(pilots.filter { !$0.notes.isEmpty }.count) of \(pilots.count)", "", "## Notes", ""]
        for pilot in pilots where !pilot.notes.isEmpty {
            lines.append("### \(pilot.subject.pilotID) \(pilot.commonName), r\(pilot.subject.revision)")
            lines += pilot.notes.map(Self.line) + [""]
        }
        if pilots.allSatisfy(\.notes.isEmpty) { lines += ["None yet.", ""] }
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

    /// One line for each note, for a spreadsheet or for Codex. Pictures without a note aren't in it.
    var spreadsheet: String {
        func cell(_ text: String) -> String {
            text.contains(where: { ",\"\n\r".contains($0) }) ? "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : text
        }
        var rows = [["speciesID", "commonName", "scientificName", "batch", "number", "revision", "displaySHA256", "thumbnailSHA256", "outcome", "notes", "notedAt", "appliesToCurrentPicture"]]
        let names = Dictionary(pilots.map { ($0.subject.speciesID, $0) }) { first, _ in first }
        for (note, isCurrent) in pilots.flatMap({ $0.notes.map { ($0, true) } }) + earlierNotes.map({ ($0, false) }) {
            let subject = note.subject, about = names[subject.speciesID]
            // The number, not today's picture, says which batch the note's own picture was from.
            rows.append([subject.speciesID.uuidString.lowercased(), about?.commonName ?? "", about?.scientificName ?? "",
                         subject.pilotID.contains("-") ? String(subject.pilotID.prefix { $0 != "-" }) : "pilot", subject.pilotID, "\(subject.revision)",
                         subject.displaySHA256, subject.thumbnailSHA256, note.observations.map(\.title).joined(separator: "; "), note.note,
                         note.createdAt.formatted(.iso8601), isCurrent ? "yes" : "no"])
        }
        return rows.map { $0.map(cell).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    private static func line(_ note: PilotReviewNote) -> String {
        let text = plain(note.note)
        let title = note.observations.isEmpty ? "Note" : note.observations.map(\.title).joined(separator: ", ")
        return "- " + title + (text.isEmpty ? "" : ": \(text)") + " (\(note.presentation.summary))"
    }

    /// Typed text on one line, with Markdown's own characters shown as typed. The JSON file has
    /// the text untouched.
    private static func plain(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).joined(separator: " ")
            .reduce(into: "") { if "\\`*_[]<>~|&".contains($1) { $0.append("\\") }; $0.append($1) }
    }

    /// Writes the JSON, the summary and the spreadsheet to a temporary folder for the share sheet. Each export has a folder of
    /// its own, because an app that was sent the last one may still be copying it.
    func write(to directory: URL = FileManager.default.temporaryDirectory) throws -> [URL] {
        let exports = directory.appendingPathComponent("PilotReview", isDirectory: true)
        for old in (try? FileManager.default.contentsOfDirectory(at: exports, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
            guard let made = try? old.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, made < Date.now.addingTimeInterval(-3_600) else { continue }
            try? FileManager.default.removeItem(at: old)
        }
        let folder = exports.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = "DiveID-illustration-review-" + exportedAt.formatted(.iso8601.dateSeparator(.omitted).timeSeparator(.omitted))
        let json = folder.appendingPathComponent(name + ".json"), text = folder.appendingPathComponent(name + ".md"), sheet = folder.appendingPathComponent(name + ".csv")
        try PilotReviewStore.encoder.encode(self).write(to: json, options: .atomic)
        try Data(summary.utf8).write(to: text, options: .atomic)
        try Data(spreadsheet.utf8).write(to: sheet, options: .atomic)
        return [json, text, sheet]
    }
}

/// The gallery's settings, notes and measurements.
@MainActor @Observable
final class PilotReviewModel {
    enum Screen: String, Hashable, Sendable { case list, preview, fullScreen }

    struct Shown: Hashable, Sendable { let request: SpeciesIllustrationRequest; let state: SpeciesIllustrationState }

    var presentation = PilotPresentation()
    var showsDetails = false
    private var contents = PilotReviewStore.Contents()
    var notes: [PilotReviewNote] { contents.notes }
    /// Something went wrong with the notes file.
    private(set) var problem: String?
    private(set) var loadCheck: String?
    private(set) var isLoadingAll = false
    private var shown: [String: Shown] = [:]
    @ObservationIgnored private(set) var measurements: [String: PilotMeasurement] = [:]
    @ObservationIgnored private let store: PilotReviewStore?
    /// What the file holds. Nil until it has been read, and nothing is saved before that.
    @ObservationIgnored private var saved: PilotReviewStore.Contents?

    /// Reads nothing: SwiftUI may make a model it never uses.
    init(store: PilotReviewStore? = try? .standard()) { self.store = store }

    /// Reads the notes, once. Everything that saves calls it first, so notes that can't be read
    /// at one moment are tried again at the next, and never replaced by an empty list.
    @discardableResult
    func open() -> Bool {
        if saved != nil { return true }
        guard let store else { problem = "There is nowhere to keep notes on this device."; return false }
        do {
            let read = try store.load()
            saved = read
            contents.notes = read.notes
            contents.drafts.merge(read.drafts) { typed, _ in typed }
            problem = nil
            return true
        } catch is PilotReviewStore.SetAside {
            saved = .init()
            problem = "Earlier notes could not be read. The file was kept, and new notes start empty."
            return true
        } catch {
            problem = "Your notes can't be read just now. They are still on this phone, and nothing can be saved over them. Try again, or reopen the app."
            return false
        }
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
        return change {
            $0.drafts[subject] = nil
            $0.notes.append(PilotReviewNote(id: UUID(), subject: subject, observations: PilotObservation.allCases.filter(observations.contains), note: text,
                                            presentation: presentation, device: .current,
                                            // Whole seconds, as the file keeps them, so a note reads back the same.
                                            createdAt: Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down))))
        }
    }

    func delete(_ note: PilotReviewNote) { change { $0.notes.removeAll { $0.id == note.id } } }

    // MARK: Notes being written

    /// Setting changes memory only, for each key press. `saveDrafts` writes them.
    subscript(draft illustration: SpeciesIllustration) -> PilotDraft {
        get { PilotSubject(illustration).flatMap { contents.drafts[$0] } ?? PilotDraft() }
        // Spaces alone are kept here, so typing one is not undone; they are never saved as a note.
        set { if let subject = PilotSubject(illustration) { contents.drafts[subject] = newValue == PilotDraft() ? nil : newValue } }
    }

    /// Turns the draft into a note. A draft that can't be saved stays as it is.
    @discardableResult
    func addDraft(for illustration: SpeciesIllustration) -> Bool {
        let draft = self[draft: illustration]
        return add(draft.observations, draft.note, about: illustration)
    }

    /// Called when the preview closes and when the app leaves the screen.
    func saveDrafts() {
        guard contents.drafts != saved?.drafts ?? [:] else { return }
        change { _ in }
    }

    /// Shows a change only once it is on disk.
    @discardableResult
    private func change(_ body: (inout PilotReviewStore.Contents) -> Void) -> Bool {
        guard open(), let store else { return false }
        var new = contents
        body(&new)
        do {
            try store.save(new)
            saved = new
            contents = new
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
        guard !isLoadingAll else { return }
        isLoadingAll = true
        defer { isLoadingAll = false }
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

    /// Writes the review and returns its files, for the share sheet. Without the notes there is
    /// no review, so it doesn't write one that looks empty.
    func export(_ pilots: [SpeciesIllustration], names: [UUID: (common: String, scientific: String)], from store: SpeciesIllustrationStore, app: AppInfo = .current,
                to directory: URL = FileManager.default.temporaryDirectory) async -> [URL]? {
        guard open() else { return nil }
        let diagnostics = await store.diagnostics.filter { $0.code != .manifestMissing }.map(\.message)
        let review = PilotReviewExport(illustrations: pilots, names: names, notes: notes, presentation: presentation, measurements: Array(measurements.values),
                                       cachedBytes: await store.cachedByteCount, diagnostics: diagnostics,
                                       app: .init(version: app.version, build: app.build, configuration: app.channel))
        do { return try review.write(to: directory) } catch { problem = "The export could not be written. Check the storage left on this device."; return nil }
    }
}
#endif
