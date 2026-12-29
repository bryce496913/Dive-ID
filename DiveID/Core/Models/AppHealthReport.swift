#if DEBUG
import Foundation
import Observation

/// What a Debug build says about itself after a session on a phone, so nothing has to be copied
/// out of Xcode by hand. Only counts, times, versions and fixed codes. It has no field for what
/// a diver wrote, saw, photographed or logged, or where, and nothing sends it: the owner shares
/// the file.
struct AppHealthReport: Codable, Equatable, Sendable {
    static let format = "diveid-app-health", schemaVersion = 1

    struct App: Codable, Equatable, Sendable { var version, build, configuration, device, system: String }
    struct Catalogue: Codable, Equatable, Sendable {
        var packVersion = 0, species = 0
        /// Statements the search has beyond the records, and how many of them nobody could confirm.
        var evidenceSpecies = 0, evidenceStatements = 0, unconfirmedStatements = 0
        /// A `CatalogueDiagnosticCode`, when it couldn't be opened.
        var problem: String?
    }
    struct Search: Codable, Equatable, Sendable {
        var engine = ""
        /// Where the word index came from, and how long until a search could run. Nil before a search screen has opened.
        var indexSource: String?
        var catalogueMilliseconds, indexMilliseconds, readyMilliseconds: Double?
        /// From the tap to the results on screen, for this launch.
        var searches = 0, noResults = 0, failed = 0, cancelled = 0
        var firstMilliseconds, medianMilliseconds, slowestMilliseconds: Double?
        /// More than one of either for the same content means work was repeated.
        var wordIndexBuilds = 0, comparisonIndexBuilds = 0
    }
    struct Illustrations: Codable, Equatable, Sendable {
        /// Approved, then unapproved: `ready`, `missing`, `invalid`…
        var manifests: [String] = []
        var manifestSchemaVersion = SpeciesIllustrationLibrary.supportedSchemaVersion
        var shown = 0, approved = 0, unapproved = 0, speciesWithout = 0
        var requests = 0, fromMemory = 0, filesRead = 0, abandoned = 0, failures = 0
        var cachedMegabytes = 0.0, cacheLimitMegabytes = 0.0
        /// How often each fault was seen, by its fixed code.
        var problems: [String: Int] = [:]
        var check: IllustrationCheck?
    }
    struct Memory: Codable, Equatable, Sendable { var usedMegabytes: Double?; var deviceMegabytes = 0.0; var warnings = 0 }
    struct Check: Codable, Equatable, Sendable { var name: String; var passed: Bool; var detail: String }

    var format = Self.format, schemaVersion = Self.schemaVersion
    var createdAt: Date
    var app: App
    var minutesRunning = 0.0
    var catalogue = Catalogue()
    var search = Search()
    var illustrations = Illustrations()
    var memory = Memory()
    var checks: [Check] = []
    /// Fixed codes and how often, never a message that could quote a diver.
    var errors: [String: Int] = [:]

    func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    /// The same facts to read, or to paste into a conversation.
    var text: String {
        func time(_ value: Double?) -> String { value.map { $0 < 1_000 ? "\(Int($0.rounded())) ms" : String(format: "%.2f s", $0 / 1_000) } ?? "not measured yet" }
        func megabytes(_ value: Double?) -> String { value.map { String(format: "%.0f MB", $0) } ?? "not available" }
        func counts(_ values: [String: Int]) -> String { values.isEmpty ? "none" : values.sorted { $0.key < $1.key }.map { "\($0.key) × \($0.value)" }.joined(separator: ", ") }
        var lines = ["DIVE ID HEALTH REPORT", createdAt.formatted(.iso8601), "",
                     "App \(app.version) (\(app.build)), \(app.configuration)", "\(app.device), \(app.system)", String(format: "Open for %.0f min", minutesRunning), "",
                     "CHECKS"]
        lines += checks.map { "\($0.passed ? "PASS" : "FAIL")  \($0.name): \($0.detail)" }
        lines += ["", "CATALOGUE", "Version \(catalogue.packVersion), \(catalogue.species) species" + (catalogue.problem.map { ", PROBLEM \($0)" } ?? ""),
                  "Search evidence: \(catalogue.evidenceStatements) statements for \(catalogue.evidenceSpecies) species, \(catalogue.unconfirmedStatements) of them unconfirmed"]
        lines += ["", "SEARCH", "Engine: \(search.engine)",
                  "Index: \(search.indexSource ?? "not prepared yet"). Ready after \(time(search.readyMilliseconds)) (catalogue \(time(search.catalogueMilliseconds)), word index \(time(search.indexMilliseconds)))",
                  "Built this launch: word index \(search.wordIndexBuilds), comparison index \(search.comparisonIndexBuilds)",
                  "Searches: \(search.searches), of them \(search.noResults) without results, \(search.failed) failed, \(search.cancelled) cancelled",
                  "First: \(time(search.firstMilliseconds)). Middle: \(time(search.medianMilliseconds)). Slowest: \(time(search.slowestMilliseconds))"]
        let art = illustrations
        lines += ["", "ILLUSTRATIONS", "Manifests (schema \(art.manifestSchemaVersion)): \(art.manifests.joined(separator: ", "))",
                  "Shown: \(art.shown) (\(art.approved) approved, \(art.unapproved) not approved). Species without: \(art.speciesWithout)",
                  "Asked for \(art.requests) times: \(art.fromMemory) from memory, \(art.filesRead) read, \(art.abandoned) abandoned, \(art.failures) failed",
                  String(format: "In memory: %.1f of at most %.0f MB", art.cachedMegabytes, art.cacheLimitMegabytes), "Problems: \(counts(art.problems))",
                  "Every picture: \(art.check?.summary ?? "not checked. Tap Check Every Picture first.")"]
        lines += ["", "MEMORY", "Used: \(megabytes(memory.usedMegabytes)) of \(megabytes(memory.deviceMegabytes)) on the device. Warnings: \(memory.warnings)",
                  "", "ERRORS", counts(errors), "",
                  "Holds no descriptions, notes, photos, dives, places or backups. Nothing was sent."]
        return lines.joined(separator: "\n") + "\n"
    }

    /// Both files, for the share sheet. Earlier reports in the folder are removed first.
    func write(to directory: URL = FileManager.default.temporaryDirectory.appendingPathComponent("DiveID-Health", isDirectory: true)) throws -> [URL] {
        try? FileManager.default.removeItem(at: directory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let stamp = createdAt.formatted(.iso8601.timeSeparator(.omitted)), files = ["txt", "json"].map { directory.appendingPathComponent("DiveID-Health-\(stamp).\($0)") }
        try Data(text.utf8).write(to: files[0]); try json().write(to: files[1])
        return files
    }
}

/// Every listed file, opened by the app's own store and decoder and then looked at: the right
/// species and size, not blank, and see-through around the animal.
struct IllustrationCheck: Codable, Equatable, Sendable {
    var files = 0, passed = 0
    /// "003-07 full: decodeFailed". The first forty.
    var faults: [String] = []
    /// Files whose pixels could be looked at: all of them on a phone.
    var inspected = 0
    var seconds = 0.0, slowestMilliseconds = 0.0
    var isFinished = false
    static let faultLimit = 40

    var summary: String {
        String(format: "%d of %d files fine, %d looked at pixel by pixel, %.1f s, slowest %.0f ms", passed, files, inspected, seconds, slowestMilliseconds)
            + (isFinished ? "" : " (stopped early)") + (faults.isEmpty ? "" : "\n  " + faults.joined(separator: "\n  "))
    }

    /// One at a time, so it can't crowd out the pictures on screen. Stops when its task is cancelled.
    static func run(_ store: SpeciesIllustrationStore, progress: @MainActor @Sendable (Int, Int) -> Void = { _, _ in }) async -> IllustrationCheck {
        let clock = ContinuousClock.now, all = await store.primaries().values.sorted { $0.assetID < $1.assetID }
        var check = IllustrationCheck()
        check.files = 2 * all.count
        var done = 0
        for asset in all {
            for (rendition, file) in [(IllustrationRendition.thumbnail, asset.thumbnail), (.full, asset.display)] {
                guard !Task.isCancelled else { check.seconds = (ContinuousClock.now - clock).milliseconds / 1_000; return check }
                let state = await store.load(.init(speciesID: asset.speciesID, rendition: rendition, exact: true))
                if let fault = check.fault(in: state, asset, file) {
                    if check.faults.count < faultLimit { check.faults.append("\(asset.pilot?.number ?? asset.assetID) \(rendition == .full ? "full" : "thumbnail"): \(fault)") }
                } else { check.passed += 1 }
                done += 1
                if done % 16 == 0 || done == check.files { await progress(done, check.files) }
            }
        }
        check.seconds = (ContinuousClock.now - clock).milliseconds / 1_000
        check.isFinished = true
        return check
    }

    private mutating func fault(in state: SpeciesIllustrationState, _ asset: SpeciesIllustration, _ file: SpeciesIllustration.File) -> String? {
        guard let loaded = state.image else { return "\(state)" }
        slowestMilliseconds = max(slowestMilliseconds, loaded.load.decoding.milliseconds)
        guard loaded.asset == asset, loaded.load.file == file else { return "another picture" }
        guard loaded.image.width == file.width, loaded.image.height == file.height else { return "\(loaded.image.width) × \(loaded.image.height), not \(file.width) × \(file.height)" }
        guard let look = loaded.image.look() else { return nil }
        inspected += 1
        if look.solid < 0.01 { return "blank" }
        return look.clear < 0.01 ? "no transparency" : nil
    }
}

/// Counts for the report since the app opened. Fixed codes only.
@MainActor @Observable
final class AppHealthEvents {
    static let shared = AppHealthEvents()
    private(set) var errors: [String: Int] = [:]
    private(set) var memoryWarnings = 0
    /// Kept while the app is open, so leaving the page doesn't lose a check that took a while.
    var check: IllustrationCheck?
    let started = ContinuousClock.now

    func record(_ code: String) { errors[code, default: 0] += 1 }
    func memoryWarning() { memoryWarnings += 1 }
}

extension AppHealthReport {
    /// Gathers the report. It opens the catalogue if nothing has yet, and asks the dive log only
    /// whether it can be read, never what is in it.
    @MainActor static func collect(catalog: any MarineSpeciesCatalogRepository, illustrations store: SpeciesIllustrationStore, saved: any SavedIdentificationRepository,
                                   engine: DescriptionRetrievalEngine = .productionDefault, searches: InternalSearchDiagnostics = .shared, events: AppHealthEvents = .shared,
                                   index: SearchIndexStore = .shared, comparison: SpeciesProfileIndexStore = .shared, app: AppInfo = .current, now: Date = Date()) async -> AppHealthReport {
        var report = AppHealthReport(createdAt: now, app: .init(version: app.version, build: app.build, configuration: app.channel, device: Device.model,
                                                                 system: "\(Device.system) \(ProcessInfo.processInfo.operatingSystemVersionString)"))
        report.minutesRunning = (ContinuousClock.now - events.started).milliseconds / 60_000
        do {
            let pack = try await catalog.loadPack(id: .global)
            let forms = pack.enrichment.forms
            report.catalogue = .init(packVersion: pack.metadata.packVersion, species: pack.profiles.count, evidenceSpecies: forms.count,
                                     evidenceStatements: forms.values.joined().reduce(0) { $0 + $1.statementCount }, unconfirmedStatements: forms.values.joined().reduce(0) { $0 + $1.unconfirmed.count })
            await store.checkSpecies(against: Set(pack.profiles.map(\.id)))
        } catch let failure as CatalogueLoadFailure { report.catalogue.problem = failure.code.rawValue } catch { report.catalogue.problem = "unknown" }
        let catalogue = report.catalogue
        report.checks.append(.init(name: "Catalogue", passed: catalogue.problem == nil && catalogue.species > 0, detail: catalogue.problem ?? "\(catalogue.species) species opened"))
        report.checks.append(.init(name: "Search evidence", passed: catalogue.evidenceStatements > 0, detail: "\(catalogue.evidenceStatements) statements"))

        report.search = searches.healthSummary(for: .global)
        report.search.engine = engine.rawValue
        report.search.wordIndexBuilds = await index.statistics.builds
        report.search.comparisonIndexBuilds = await comparison.builds

        let primaries = await store.primaries(), statistics = await store.statistics
        var art = Illustrations()
        art.manifests = await store.manifestStatuses()
        art.shown = primaries.count
        art.approved = primaries.values.filter(\.productionEligible).count
        art.unapproved = art.shown - art.approved
        art.speciesWithout = max(0, catalogue.species - art.shown)
        art.requests = statistics.requests; art.fromMemory = statistics.fromMemory; art.filesRead = statistics.filesRead
        art.abandoned = statistics.abandoned; art.failures = statistics.failures
        art.cachedMegabytes = Double(await store.cachedByteCount) / 1e6; art.cacheLimitMegabytes = Double(SpeciesIllustrationStore.cacheByteLimit) / 1e6
        // No approved picture exists yet, so the approved manifest being absent is no fault.
        art.problems = await store.diagnostics.filter { $0.code != .manifestMissing }.reduce(into: [:]) { $0[$1.code.rawValue, default: 0] += 1 }
        art.check = events.check
        report.illustrations = art
        report.checks.append(.init(name: "Illustrations", passed: art.problems.isEmpty, detail: art.problems.isEmpty ? "\(art.shown) species, no faults seen" : "\(art.problems.values.reduce(0, +)) faults"))
        if let check = art.check { report.checks.append(.init(name: "Every picture", passed: check.isFinished && check.passed == check.files, detail: "\(check.passed) of \(check.files) files")) }

        do { _ = try await saved.fetchAll(); report.checks.append(.init(name: "Dive log", passed: true, detail: "can be read")) }
        catch { report.checks.append(.init(name: "Dive log", passed: false, detail: (error as? SavedIdentificationRepositoryError)?.healthCode ?? "unknown")) }

        report.memory = .init(usedMegabytes: Device.memoryInUse.map { Double($0) / 1e6 }, deviceMegabytes: Double(ProcessInfo.processInfo.physicalMemory) / 1e6, warnings: events.memoryWarnings)
        report.errors = events.errors
        return report
    }
}

extension SpeciesEnrichment.Form {
    var statementCount: Int { colors.count + patterns.count + features.count + shapes.count + habitats.count + behaviors.count }
}

extension SavedIdentificationRepositoryError {
    /// The case alone: a message can quote a file or a dive.
    var healthCode: String {
        switch self {
        case .unsupportedSchema: "savedLogNewerVersion"
        case .corruptData: "savedLogDamaged"
        case .storageUnavailable, .initializationFailed: "savedLogUnavailable"
        case .diveNotFound, .sightingNotFound: "savedLogRecordMissing"
        case .invalidDive: "savedLogInvalidDive"
        }
    }
}

extension LocalIdentificationError {
    /// The case alone: a region mismatch names what the diver wrote.
    var healthCode: String {
        switch self {
        case .invalidDescription: "searchTooShort"
        case .catalogUnavailable: "searchCatalogueUnavailable"
        case .catalogueLoadFailed(let failure): failure.code.rawValue
        case .unsupportedSource: "searchUnsupportedSource"
        case .photoRecognizerUnavailable: "photoRecognizerUnavailable"
        case .photoMatchingUnavailable: "photoMatchingUnavailable"
        case .regionMismatch: "searchRegionMismatch"
        }
    }
}

/// The hardware model ("iPhone16,1"), which names no one, and this app's memory.
enum Device {
    static var model: String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated + " (simulator)" }
        var name = utsname()
        uname(&name)
        return withUnsafeBytes(of: name.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }

    static var system: String {
#if os(iOS)
        "iOS"
#else
        "not iOS,"
#endif
    }

    /// What iOS counts against the app's limit. Nil where that can't be asked.
    static var memoryInUse: UInt64? {
#if canImport(Darwin)
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return result == KERN_SUCCESS ? info.phys_footprint : nil
#else
        return nil
#endif
    }
}
#endif
