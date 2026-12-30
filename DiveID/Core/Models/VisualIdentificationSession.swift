import Foundation
import Observation

/// One visit to the visual builder: what is chosen, an optional written note, the answers
/// brought back from the results, and a short look at what fits so far. It searches with the
/// same service as a written description, and owns no ranking of its own.
///
/// The router keeps it while the builder is on the path, so nothing is lost behind a species
/// page or a results page.
@MainActor @Observable
final class VisualIdentificationSession {
    /// The closest species so far. Only names are shown, and never how many fit.
    enum Preview: Equatable {
        /// Nothing chosen yet that can be compared.
        case nothing
        case working([Closest])
        case closest([Closest])
        /// Compared, and nothing in the catalogue fits, or too little is known to say.
        case none(needsMore: Bool)
        case failed

        var species: [Closest] { switch self { case .working(let list), .closest(let list): list; default: [] } }
    }
    struct Closest: Equatable, Identifiable, Sendable { let id: UUID; let name: String }
    private struct Snapshot { let visual: VisualDescription, note: String, answers: SearchRefinement }

    static let previewLimit = 3
    /// The note may be as long as a written description, and can be left out.
    static let noteLimit = 2000

    private(set) var visual: VisualDescription
    private(set) var note: String
    /// "Add Details" and follow-up answers given on the results, used with the choices.
    private(set) var answers = SearchRefinement()
    private(set) var preview: Preview = .nothing
    private(set) var isCreatingSession = false
    private(set) var errorMessage: String?
    var packState: SelectedPackState = .notLoaded
    /// Animals this catalogue has no species of, so the builder doesn't offer them. All that are
    /// uncertain, until the catalogue has been read.
    private(set) var absentAnimals = VisualTraits.uncertainAnimals
    /// What "Clear All" took away, until something else is chosen.
    private var cleared: Snapshot?

    private let sessionStore: any IdentificationSessionStore
    private let service: any MarineLifeIdentificationService
    private let packLoader: SelectedPackLoader
    private let previewDelay: Duration
    private var previewTask: Task<Void, Never>?
    private var previewID: UUID?
    /// What the preview on screen was worked out from.
    private var previewed: IdentificationContext?
    private var previewedNote = ""

    init(note: String = "", refinement: SearchRefinement = SearchRefinement(), sessionStore: any IdentificationSessionStore, service: any MarineLifeIdentificationService,
         catalog: any MarineSpeciesCatalogRepository, regionRepository: any SelectedDiveRegionRepository, previewDelay: Duration = .milliseconds(250)) {
        self.note = note
        visual = refinement.visual ?? VisualDescription()
        answers = SearchRefinement(answers: refinement.answers, guided: refinement.guided)
        self.sessionStore = sessionStore; self.service = service; self.previewDelay = previewDelay
        packLoader = SelectedPackLoader(catalog: catalog, regionRepository: regionRepository)
    }

    var pack: OfflineIdentificationPackMetadata? { packState.pack }

    func load() async {
        let before = pack?.id
        packState = await packLoader.load()
        guard let pack else { return }
        if before != pack.id { SearchIndexPreparation.start(packID: pack.id, catalog: packLoader.catalog) }
        refreshPreview()
        if let species = try? await packLoader.catalog.loadPack(id: pack.id).profiles, self.pack?.id == pack.id { absentAnimals = VisualTraits.absentAnimals(from: species) }
    }

    func chooseRegion(_ id: OfflineIdentificationPackID) async {
        await packLoader.regionRepository.setSelectedRegion(id)
        await load()
    }

    // MARK: Choosing

    /// Every change goes through here: answers given about the same thing make way for it, and
    /// the matches are worked out again.
    func edit(_ change: (inout VisualDescription) -> Void) {
        let before = visual
        change(&visual)
        guard visual != before else { return }
        cleared = nil; errorMessage = nil
        drop(visual.changedTopics(from: before))
        refreshPreview()
    }

    func setNote(_ text: String) {
        guard text != note else { return }
        note = text; cleared = nil; errorMessage = nil
        refreshPreview()
    }

    /// A choice made now is newer than an answer about the same thing.
    private func drop(_ topics: Set<RefinementTopic>) {
        guard !topics.isEmpty else { return }
        answers.guided.removeAll { $0.refinementTopic.map(topics.contains) ?? false }
        for (dimension, answer) in answers.answers where !topics.isDisjoint(with: RefinementReader.topics(of: dimension, answer)) { answers.answers[dimension] = nil }
    }

    func removeAnswer(_ answer: GuidedAnswer) { answers.guided.removeAll { $0 == answer }; refreshPreview() }
    func removeDetail(_ dimension: SearchRefinement.Dimension) { answers.answers[dimension] = nil; refreshPreview() }

    func clearAll() {
        guard !isEmpty else { return }
        let snapshot = Snapshot(visual: visual, note: note, answers: answers)
        visual = VisualDescription(); note = ""; answers = SearchRefinement(); errorMessage = nil
        cleared = snapshot
        refreshPreview()
    }
    var canUndoClear: Bool { cleared != nil }
    func undoClear() {
        guard let cleared else { return }
        visual = cleared.visual; note = cleared.note; answers = cleared.answers
        self.cleared = nil
        refreshPreview()
    }

    /// The answers given on the results page that was just left.
    func takeBack(_ refinement: SearchRefinement) {
        answers = SearchRefinement(answers: refinement.answers, guided: refinement.guided)
    }

    // MARK: Searching

    private var trimmedNote: String { note.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isEmpty: Bool { visual.isEmpty && trimmedNote.isEmpty && answers.isEmpty }
    var isNoteTooLong: Bool { trimmedNote.count > Self.noteLimit }
    /// Chosen, and kept unused because it doesn't suit the animal.
    var setAside: [VisualChoice] { visual.choices.filter(\.isSetAside) }

    /// Anything chosen is enough to look: too little to compare leads to a question, not a dead end.
    var canSearch: Bool { pack != nil && !isCreatingSession && !isNoteTooLong && (!visual.isEmpty || trimmedNote.count >= 3) }

    /// The choices as the engine takes them: kinds of evidence, never a sentence made of them.
    private var context: IdentificationContext {
        var refinement = answers
        refinement.visual = visual.isEmpty ? nil : visual
        return IdentificationContext(region: pack?.id, refinement: refinement.isEmpty ? nil : refinement)
    }

    func submit() async -> UUID? {
        guard canSearch else { return nil }
        isCreatingSession = true; errorMessage = nil
        defer { isCreatingSession = false }
        do {
            return try await sessionStore.createSession(for: IdentificationRequest(source: .description(trimmedNote), context: context), photo: nil)
        } catch IdentificationSessionStoreError.capacityReached {
            errorMessage = AppCopy.sessionCapacityReached
        } catch is CancellationError {
        } catch {
            errorMessage = "The search could not be started. Please try again."
        }
        return nil
    }

    // MARK: The closest so far

    /// After a short pause, so several quick taps are one search. A newer change always wins.
    private func refreshPreview() {
        previewTask?.cancel(); previewTask = nil; previewID = nil
        let context = context, text = trimmedNote
        guard pack != nil, !isNoteTooLong, visual.hasEvidence || answers.hasEvidence || text.count >= 3 else { preview = .nothing; previewed = nil; return }
        if previewed == context, previewedNote == text { if case .working(let list) = preview { preview = .closest(list) }; return }
        let id = UUID()
        previewID = id
        preview = .working(preview.species)
        let request = IdentificationRequest(source: .description(text), context: context)
        previewTask = Task { [service, previewDelay] in
            do {
                try await Task.sleep(for: previewDelay)
                let outcome = try await service.identifyOutcome(request: request, processedPhoto: nil)
                try Task.checkCancellation()
                guard previewID == id else { return }
                let closest = outcome.matches.sorted { $0.rank < $1.rank }.prefix(Self.previewLimit).map { Closest(id: $0.species.id, name: $0.species.commonName) }
                preview = closest.isEmpty ? .none(needsMore: outcome.assessment?.level == .insufficientInformation) : .closest(closest)
                previewed = context; previewedNote = text
            } catch {
                guard previewID == id, !(error is CancellationError) else { return }
                preview = .failed; previewed = nil
            }
        }
    }

    /// The builder left the path, or the results cover it.
    func cancel() { previewTask?.cancel(); previewTask = nil; previewID = nil; previewed = nil }

    /// Finishes when the preview under way does, for tests.
    func waitForPreview() async { await previewTask?.value }
}
