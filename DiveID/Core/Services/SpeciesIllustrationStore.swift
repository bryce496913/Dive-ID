import Foundation
#if canImport(ImageIO)
import CoreGraphics
import ImageIO
#endif
#if canImport(os)
import os
#endif

/// Decoded pixels, ready to draw.
struct IllustrationImage: @unchecked Sendable {  // a CGImage is immutable
    let width: Int
    let height: Int
#if canImport(ImageIO)
    var cgImage: CGImage?
#endif
    var byteCount: Int { width * height * 4 }

#if DEBUG
    /// How much of the picture is solid and how much is see-through, 0 to 1, from a small copy.
    /// Nil where the pixels can't be read.
    func look() -> (solid: Double, clear: Double)? {
#if canImport(ImageIO)
        let edge = 64
        guard let cgImage, let context = CGContext(data: nil, width: edge, height: edge, bitsPerComponent: 8, bytesPerRow: 4 * edge, space: CGColorSpaceCreateDeviceRGB(),
                                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: edge, height: edge))
        guard let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let alphas = (0..<edge * edge).map { pixels[4 * $0 + 3] }, all = Double(alphas.count)
        return (Double(alphas.filter { $0 > 200 }.count) / all, Double(alphas.filter { $0 < 8 }.count) / all)
#else
        return nil
#endif
    }
#endif
}

protocol IllustrationDecoding: Sendable {
    /// Decodes to at most `maxPixelSize` on the longest edge, keeping transparency. Nil when it can't.
    func decode(_ data: Data, maxPixelSize: Int) -> IllustrationImage?
}

/// ImageIO: decodes straight to the wanted size, never the full image first.
struct ImageIOIllustrationDecoder: IllustrationDecoding {
    func decode(_ data: Data, maxPixelSize: Int) -> IllustrationImage? {
#if canImport(ImageIO)
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,  // decode now, off the main thread
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return IllustrationImage(width: image.width, height: image.height, cgImage: image)
#else
        return nil
#endif
    }
}

/// Where a set of illustrations lives. The store doesn't care whether the folder came with
/// the app or, one day, from an optional pack.
struct IllustrationPack: Sendable {
    /// Holds IllustrationManifest.json, display/ and thumbnails/. Nil when there is none.
    let directory: URL?
    /// The Global catalogue's `packVersion`, which the manifest must be made for.
    let cataloguePackVersion: Int?
    var eligibility = IllustrationEligibility.production

    static func bundled(in bundle: Bundle = .main) -> IllustrationPack {
        struct Version: Decodable { let packVersion: Int }
        let global = bundle.resourceURL?.appendingPathComponent("IdentificationPacks/Global", isDirectory: true)
        let version = global.flatMap { try? Data(contentsOf: $0.appendingPathComponent("PackManifest.json")) }
            .flatMap { try? JSONDecoder().decode(Version.self, from: $0) }
        return IllustrationPack(directory: global?.appendingPathComponent("Illustrations", isDirectory: true), cataloguePackVersion: version?.packVersion)
    }

#if DEBUG
    /// The unapproved pictures the owner allowed for review (Tools/PilotIllustrations): the
    /// CX-005 pilots, then the later batches' candidates. In that order, so a revision the
    /// owner chose by name is never displaced. Xcode copies the folder into Debug builds only.
    static func unapproved(in bundle: Bundle = .main) -> [IllustrationPack] {
        let folder = bundle.resourceURL?.appendingPathComponent("PilotIllustrations", isDirectory: true), version = bundled(in: bundle).cataloguePackVersion
        return [folder, folder?.appendingPathComponent("Candidates", isDirectory: true)].map { IllustrationPack(directory: $0, cataloguePackVersion: version, eligibility: .pilot) }
    }
#endif
}

/// Finds, decodes and keeps species illustrations. The only place the app does so.
///
/// The manifest is read once, on first use, away from the main thread. A species without an
/// illustration costs a dictionary lookup. Nothing here can throw into the catalogue,
/// search or identification, and nothing uses the network.
actor SpeciesIllustrationStore {
    private typealias Source = (pack: IllustrationPack, library: SpeciesIllustrationLibrary)
    /// `source` keeps an approved revision apart from a pilot candidate with the same number.
    private struct Key: Hashable { let source: Int; let assetID: String; let revision: Int; let rendition: IllustrationRendition; let exact: Bool }
    private struct Picture: Sendable { let image: IllustrationImage; let file: SpeciesIllustration.File; let reading: Duration; let decoding: Duration }
    private struct Flight { let id: UUID; let task: Task<Outcome, Never>; var waiters: Int }

    enum Failure: Error, Hashable, Sendable {
        case missing, unreadable, corrupt, checksumMismatch, unsupportedFormat, decodeFailed, cancelled

        /// Trying again can't help until the app or the pack changes.
        var isPermanent: Bool { self != .unreadable && self != .cancelled }
        var state: SpeciesIllustrationState {
            switch self {
            case .missing: .resourceUnavailable
            case .corrupt, .checksumMismatch, .unsupportedFormat, .decodeFailed: .invalidAsset
            case .unreadable, .cancelled: .recoverableFailure
            }
        }
        var code: IllustrationDiagnostic.Code {
            switch self {
            case .missing: .resourceMissing
            case .unreadable, .cancelled: .resourceUnreadable
            case .corrupt: .resourceCorrupt
            case .checksumMismatch: .checksumMismatch
            case .unsupportedFormat: .unsupportedFormat
            case .decodeFailed: .decodeFailed
            }
        }
    }

    private struct Outcome: Sendable {
        let result: Result<Picture, Failure>
        /// Files that failed on the way, including one that a fallback then covered.
        let problems: [IllustrationDiagnostic]
    }

    private let makePacks: @Sendable () -> [IllustrationPack]
    private let decoder: any IllustrationDecoding
    private let log: @Sendable (IllustrationDiagnostic) -> Void
    private var opening: Task<[Source], Never>?
    private var images: ByteLimitedCache<Key, Picture>
    private var flights: [Key: Flight] = [:]
    /// Files known to be bad. At most one per listed file and size; a species with no
    /// illustration is never recorded.
    private var failures: [Key: Failure] = [:]
    private(set) var diagnostics: Set<IllustrationDiagnostic> = []

    /// What was asked of the store since the app opened.
    struct Statistics: Equatable, Sendable { var requests = 0, fromMemory = 0, filesRead = 0, abandoned = 0, failures = 0 }
    private(set) var statistics = Statistics()

    static let cacheByteLimit = 32_000_000
    /// Enough for every problem worth reading, so a broken pack can't fill memory with reports.
    private static let diagnosticLimit = 200

    /// The first pack that has a picture wins, so approved illustrations go first.
    init(packs: @escaping @Sendable () -> [IllustrationPack] = { [.bundled()] }, decoder: any IllustrationDecoding = ImageIOIllustrationDecoder(),
         cacheByteLimit: Int = SpeciesIllustrationStore.cacheByteLimit, log: @escaping @Sendable (IllustrationDiagnostic) -> Void = IllustrationLog.write) {
        makePacks = packs
        self.decoder = decoder
        self.log = log
        images = ByteLimitedCache(limit: cacheByteLimit)
    }

    /// Each illustrated species' primary illustration, which screens read once: whether
    /// there is one, and its shape, are then known before anything loads.
    func primaries() async -> [UUID: SpeciesIllustration] {
        await open().reduce(into: [:]) { found, source in
            for species in source.library.illustratedSpeciesIDs where found[species] == nil { found[species] = source.library.primary(of: species) }
        }
    }

    /// The unapproved pictures in the reviewers' order: the pilots, then batch by batch. One
    /// for each species, as everywhere else in the app.
    func pilots() async -> [SpeciesIllustration] {
        var found: [UUID: SpeciesIllustration] = [:]
        for source in await open() where source.pack.eligibility.purpose == "pilot" {
            for species in source.library.illustratedSpeciesIDs where found[species] == nil { found[species] = source.library.primary(of: species) }
        }
        return found.values.sorted { a, b in
            let first = (a.pilot?.batch ?? "", a.pilot?.number ?? ""), second = (b.pilot?.batch ?? "", b.pilot?.number ?? "")
            return first < second
        }
    }

    /// Whether each pack could be read: `ready`, `missing`, `invalid`…
    func manifestStatuses() async -> [String] { await open().map { "\($0.pack.eligibility.purpose) \($0.library.status)" } }

    /// The variant asked for from any pack, before a labelled stand-in from any.
    private static func resolve(_ request: SpeciesIllustrationRequest, in sources: [Source]) -> (source: Int, asset: SpeciesIllustration, label: String?)? {
        for allowsStandIn in request.allowsLabelledPrimary && request.variant != nil ? [false, true] : [false] {
            var request = request
            request.allowsLabelledPrimary = allowsStandIn
            for (index, source) in sources.enumerated() {
                if case .asset(let asset, let label) = source.library.resolve(request) { return (index, asset, label) }
            }
        }
        return nil
    }

    /// Reports illustrations of species the catalogue doesn't have. They are never shown,
    /// because nothing asks for them, but one means the wrong pack was built.
    func checkSpecies(against catalogue: Set<UUID>) async {
        for species in await open().flatMap(\.library.assets.keys) where !catalogue.contains(species) { report(.init(code: .unknownSpecies, speciesID: species)) }
    }

    /// The picture for a request, from memory if it is there. A thumbnail falls back to the
    /// scaled display image, and a middling size to the thumbnail; a full-size page never
    /// shows an enlarged thumbnail.
    func load(_ request: SpeciesIllustrationRequest) async -> SpeciesIllustrationState {
        let start = ContinuousClock.now
        let sources = await open()
        guard !Task.isCancelled else { return .recoverableFailure }
        guard let (index, asset, label) = Self.resolve(request, in: sources) else {
            if sources.contains(where: { $0.library.status == .unsupportedVersion }) { return .unsupportedVersion }
            return request.variant == nil ? .unassigned : .variantUnavailable
        }
        statistics.requests += 1
        let pack = sources[index].pack
        let key = Key(source: index, assetID: asset.assetID, revision: asset.revision, rendition: request.rendition, exact: request.exact)
        func loaded(_ picture: Picture, fromMemory: Bool) -> SpeciesIllustrationState {
            .loaded(.init(asset: asset, image: picture.image, label: label, load: IllustrationLoad(
                file: picture.file, fromMemory: fromMemory, waited: ContinuousClock.now - start, reading: picture.reading, decoding: picture.decoding)))
        }
        if let picture = images[key] { statistics.fromMemory += 1; return loaded(picture, fromMemory: true) }
        if let failure = failures[key] { return failure.state }

        let flight: Flight
        if let running = flights[key] {
            flight = running
        } else {
            let decoder = decoder
            flight = Flight(id: UUID(), task: Task.detached(priority: .userInitiated) {
                Self.read(asset, request.rendition, exact: request.exact, in: pack, decoder: decoder)
            }, waiters: 0)
            flights[key] = flight
        }
        flights[key]?.waiters += 1
        let outcome = await withTaskCancellationHandler { await flight.task.value } onCancel: { Task { await self.leave(key, flight.id) } }
        // The first to return files the outcome for everyone. A flight abandoned by all is gone already.
        if flights[key]?.id == flight.id {
            flights[key] = nil
            for problem in outcome.problems { report(problem) }
            switch outcome.result {
            case .success(let picture): statistics.filesRead += 1; images.insert(picture, for: key, bytes: picture.image.byteCount)
            case .failure(let failure): statistics.failures += 1; if failure.isPermanent { failures[key] = failure }
            }
        }
        switch outcome.result {
        case .success(let picture): return loaded(picture, fromMemory: false)
        case .failure(let failure): return failure.state
        }
    }

    /// Drops decoded images when the system is short of memory. What is on screen stays,
    /// because views hold their own.
    func releaseMemory() { images.removeAll() }

    var cachedByteCount: Int { images.bytes }
    var runningLoads: Int { flights.count }

    /// Stops a load nobody waits for any more, such as a row scrolled past.
    private func leave(_ key: Key, _ id: UUID) {
        guard flights[key]?.id == id else { return }
        flights[key]?.waiters -= 1
        if flights[key]?.waiters == 0 { statistics.abandoned += 1; flights[key]?.task.cancel(); flights[key] = nil }
    }

    private func open() async -> [Source] {
        if let opening { return await opening.value }
        let task = Task.detached(priority: .userInitiated) { [makePacks] in
            makePacks().map { pack -> Source in
                let data = pack.directory.flatMap { try? Data(contentsOf: $0.appendingPathComponent("IllustrationManifest.json")) }
                return (pack, SpeciesIllustrationLibrary(manifest: data, cataloguePackVersion: pack.cataloguePackVersion, eligibility: pack.eligibility))
            }
        }
        opening = task
        let opened = await task.value
        for problem in opened.flatMap(\.library.diagnostics) { report(problem) }
        return opened
    }

    /// Each problem once, however often a list scrolls past it.
    private func report(_ diagnostic: IllustrationDiagnostic) {
        guard diagnostics.count < Self.diagnosticLimit, diagnostics.insert(diagnostic).inserted else { return }
        log(diagnostic)
    }

    // MARK: Files, off the actor

    private static func read(_ asset: SpeciesIllustration, _ rendition: IllustrationRendition, exact: Bool, in pack: IllustrationPack, decoder: any IllustrationDecoding) -> Outcome {
        let candidates: [SpeciesIllustration.File] = switch rendition {
        case .thumbnail: [asset.thumbnail, asset.display]
        case .medium: [asset.display, asset.thumbnail]
        case .full: [asset.display]
        }
        var problems: [IllustrationDiagnostic] = [], first: Failure?
        for file in exact ? Array(candidates.prefix(1)) : candidates {
            guard !Task.isCancelled else { return Outcome(result: .failure(.cancelled), problems: []) }
            switch read(file, maxPixelSize: rendition.rawValue, in: pack, decoder: decoder) {
            case .success(let picture): return Outcome(result: .success(picture), problems: problems)
            case .failure(.cancelled): return Outcome(result: .failure(.cancelled), problems: [])
            case .failure(let failure):
                first = first ?? failure
                let isThumbnail = file == asset.thumbnail
                problems.append(.init(code: isThumbnail ? .thumbnailUnavailable : failure.code, assetID: asset.assetID, speciesID: asset.speciesID,
                                      detail: isThumbnail ? failure.code.rawValue : nil))
                // A passing read error on one file isn't a verdict on the picture.
                if failure == .unreadable { first = .unreadable }
            }
        }
        return Outcome(result: .failure(first ?? .missing), problems: problems)
    }

    private static func read(_ file: SpeciesIllustration.File, maxPixelSize: Int, in pack: IllustrationPack, decoder: any IllustrationDecoding) -> Result<Picture, Failure> {
        let start = ContinuousClock.now
        guard let url = pack.directory?.appendingPathComponent(file.path), FileManager.default.fileExists(atPath: url.path) else { return .failure(.missing) }
        guard let data = try? Data(contentsOf: url) else { return .failure(.unreadable) }
        switch WebPHeader.parse(data) {
        case .failure(let failure): return .failure(failure)
        case .success(let size) where size.width != file.width || size.height != file.height: return .failure(.corrupt)
        case .success: break
        }
        if pack.eligibility.verifiesChecksums, file.sha256 != StableSHA256.hexDigest(of: data) { return .failure(.checksumMismatch) }
        guard !Task.isCancelled else { return .failure(.cancelled) }
        let read = ContinuousClock.now
        guard let image = decoder.decode(data, maxPixelSize: maxPixelSize), image.width > 0, image.height > 0 else { return .failure(.decodeFailed) }
        return .success(Picture(image: image, file: file, reading: read - start, decoding: ContinuousClock.now - read))
    }
}

/// The size in a WebP file's header. Checked before decoding, because a system decoder may
/// return half a picture for a cut-off file.
enum WebPHeader {
    static func parse(_ data: Data) -> Result<(width: Int, height: Int), SpeciesIllustrationStore.Failure> {
        let bytes = [UInt8](data.prefix(30))
        func number(_ range: Range<Int>) -> Int { range.reversed().reduce(0) { $0 << 8 | Int(bytes[$1]) } }
        guard bytes.count >= 12 else { return .failure(.corrupt) }
        guard bytes[0..<4].elementsEqual("RIFF".utf8), bytes[8..<12].elementsEqual("WEBP".utf8) else { return .failure(.unsupportedFormat) }
        guard bytes.count == 30, number(4..<8) + 8 == data.count else { return .failure(.corrupt) }
        switch String(decoding: bytes[12..<16], as: UTF8.self) {
        case "VP8X": return .success((number(24..<27) + 1, number(27..<30) + 1))
        case "VP8L" where bytes[20] == 0x2F:
            let bits = number(21..<25)
            return .success((bits & 0x3FFF + 1, bits >> 14 & 0x3FFF + 1))
        case "VP8 " where bytes[23..<26].elementsEqual([0x9D, 0x01, 0x2A]):
            return .success((number(26..<28) & 0x3FFF, number(28..<30) & 0x3FFF))
        default: return .failure(.corrupt)
        }
    }
}

/// Keeps the most recently used values within a byte limit. NSCache may exceed its limits
/// and drops things unpredictably, which would leave the memory bound untestable.
struct ByteLimitedCache<Key: Hashable, Value> {
    private var entries: [Key: (value: Value, bytes: Int, used: UInt64)] = [:]
    private var clock: UInt64 = 0
    private(set) var bytes = 0
    let limit: Int

    init(limit: Int) { self.limit = limit }

    var count: Int { entries.count }

    subscript(key: Key) -> Value? {
        mutating get {
            guard let value = entries[key]?.value else { return nil }
            clock += 1
            entries[key]?.used = clock
            return value
        }
    }

    mutating func insert(_ value: Value, for key: Key, bytes size: Int) {
        guard size <= limit else { return }
        if let old = entries.removeValue(forKey: key) { bytes -= old.bytes }
        clock += 1
        entries[key] = (value, size, clock)
        bytes += size
        while bytes > limit, let oldest = entries.min(by: { $0.value.used < $1.value.used }) {
            bytes -= oldest.value.bytes
            entries[oldest.key] = nil
        }
    }

    mutating func removeAll() { entries = [:]; bytes = 0 }
}

/// Diagnostics go to the local system log in Debug and Internal builds only.
enum IllustrationLog {
    @Sendable static func write(_ diagnostic: IllustrationDiagnostic) {
        guard BuildChannel.current.showsDiagnosticCodes else { return }
#if canImport(os)
        let logger = Logger(subsystem: "com.brycecameron.DiveID", category: "illustrations")
        // No manifest is normal until the first illustrations are approved.
        if diagnostic.code == .manifestMissing { logger.debug("\(diagnostic.message, privacy: .public)") } else { logger.warning("\(diagnostic.message, privacy: .public)") }
#endif
    }
}
