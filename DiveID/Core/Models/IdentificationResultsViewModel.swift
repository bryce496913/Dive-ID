import Foundation
import Observation

@MainActor @Observable
final class IdentificationResultsViewModel {
    let sessionID: UUID
    private(set) var state: LoadState<[IdentificationMatch]> = .idle
    private(set) var packMetadata: OfflineIdentificationPackMetadata?
    /// Set for a photo search once it has run.
    private(set) var photoSummary: PhotoMatchSummary?
    /// How far the description got, once a description search has run.
    private(set) var assessment: IdentificationAssessment?
    /// The search as asked: its unchanged description and any clues added to it.
    private(set) var request: IdentificationRequest?
    /// What the added clues did, for a refined search once it has run.
    private(set) var refinedText: RefinedSearchText?
    private(set) var isStartingRefinedSearch = false
    /// Follow-up questions and answers; nil for photo searches and engines that ask none.
    private(set) var guided: GuidedIdentificationSession?
    /// The last answer couldn't be used; the results shown are the ones from before it.
    private(set) var guidedError: String?
    private let service: any MarineLifeIdentificationService
    private let sessionStore: any IdentificationSessionStore
    private let catalog: any MarineSpeciesCatalogRepository
    private var loadTask: Task<Void, Never>?
    private var loadID: UUID?
    private var updateTask: Task<Void, Never>?
    private var updateID: UUID?
    /// The session as it was before the answer being worked on.
    private var beforeUpdate: GuidedIdentificationSession?
    private var keepTask: Task<Void, Never>?

    init(sessionID: UUID, service: any MarineLifeIdentificationService, sessionStore: any IdentificationSessionStore, catalog: any MarineSpeciesCatalogRepository = BundleMarineSpeciesCatalogRepository()) {
        self.sessionID = sessionID
        self.service = service
        self.sessionStore = sessionStore
        self.catalog = catalog
    }

    var loadingMessage: String {
        guard let packMetadata else { return "Searching the selected dive region…" }
        return "Searching the \(packMetadata.displayName) dive region…"
    }

    var isPhotoSearch: Bool { photoSummary != nil }

    /// "Photo matching covers N of M species…", for photo searches.
    var photoCoverageText: String? {
        photoSummary.map { AppCopy.photoCoverage(covered: $0.coveredSpeciesCount, total: $0.catalogueSpeciesCount) }
    }

    /// No confident photo match, and nothing from the diver's text either.
    var isPhotoAbstention: Bool {
        guard let photoSummary, photoSummary.abstained, case .empty = state else { return false }
        return true
    }

    var resultsSummary: String {
        guard let packMetadata else { return "Matches from the selected dive region" }
        return "Matches from \(packMetadata.speciesCount.formatted()) locally stored \(packMetadata.displayName) records"
    }

    func loadIfNeeded() async {
        guard !Task.isCancelled, case .idle = state, loadTask == nil else { return }
        await execute()
    }

    func retry() async {
        guard !Task.isCancelled, loadTask == nil else { return }
        if case .failed = state { await execute() }
    }

    private func execute() async {
        guard !Task.isCancelled, loadTask == nil else { return }
        state = .loading
        let id = UUID()
        loadID = id
        let task = Task { [service, sessionStore, catalog, sessionID] in
            do {
                let request = try await sessionStore.request(for: sessionID)
                try checkOwnership(id)
                self.request = request
                if case .description(let description) = request.source, request.context.refinement != nil {
                    refinedText = await RefinedSearchText.compose(original: description, refinement: request.context.refinement)
                    try checkOwnership(id)
                }
                if let packID = request.context.region {
                    if let packs = try? await catalog.availablePacks() {
                        try checkOwnership(id)
                        for metadata in packs where metadata.id == packID {
                            packMetadata = metadata
                            break
                        }
                    }
                }
                try checkOwnership(id)
                if let cached = try await sessionStore.result(for: sessionID) {
                    try checkOwnership(id)
                    photoSummary = cached.photoSummary
                    assessment = cached.assessment
                    guided = cached.guided
                    apply(cached.matches)
                    return
                }
                try checkOwnership(id)
                let photo: ProcessedPhoto?
                if case .processedPhoto(let reference) = request.source {
                    photo = try await sessionStore.photo(for: reference)
                } else {
                    photo = nil
                }
                try checkOwnership(id)
                let outcome = try await service.identifyOutcome(request: request, processedPhoto: photo)
                try checkOwnership(id)
                let displayed = normalized(outcome.matches).map { value in
                    var value = value; value.sourceSessionID = sessionID
                    if case .description(let description) = request.source {
                        value.observationDescription = description  // as written, never with the added clues
                        value.refinement = request.context.refinement
                    }
                    return value
                }
                let guided = outcome.guidance.map {
                    GuidedIdentificationSession(refinement: request.context.refinement, results: .init(matches: displayed, assessment: outcome.assessment, guidance: $0))
                }
                try await sessionStore.saveResult(.init(matches: displayed, completedAt: Date(), photoSummary: outcome.photoSummary, assessment: outcome.assessment, guided: guided), for: sessionID)
                try checkOwnership(id)
                photoSummary = outcome.photoSummary
                assessment = outcome.assessment
                self.guided = guided
                apply(displayed)
            } catch is CancellationError {
                if loadID == id { state = .idle }
            } catch let error as LocalIdentificationError {
                guard loadID == id, !Task.isCancelled else { return }
#if DEBUG
                AppHealthEvents.shared.record(error.healthCode)
#endif
                state = .failed(Self.message(for: error), retryable: error != .unsupportedSource && error != .photoRecognizerUnavailable && { if case .photoMatchingUnavailable = error { return false }; return true }() && { if case .regionMismatch = error { return false }; return true }())
            } catch {
                guard loadID == id, !Task.isCancelled else { return }
#if DEBUG
                AppHealthEvents.shared.record("searchFailed")
#endif
                state = .failed("Identification could not be completed locally. Please try again.", retryable: true)
            }
        }
        loadTask = task
        await task.value
        if loadID == id {
            loadTask = nil
            loadID = nil
        }
    }

    static func message(for error: LocalIdentificationError,
                        includesDiagnostics: Bool = BuildChannel.current.showsDiagnosticCodes) -> String {
        switch error {
        case .invalidDescription:
            "Add more detail about the animal before trying again."
        case .catalogUnavailable:
            AppCopy.catalogueLoadFailed
        case .catalogueLoadFailed(let failure):
            includesDiagnostics
                ? "\(AppCopy.catalogueLoadFailed)\nDiagnostic: \(failure.code.rawValue)"
                : AppCopy.catalogueLoadFailed
        case .unsupportedSource:
            "Photo identification is not available in this offline version yet."
        case .photoRecognizerUnavailable:
            "Photo matching isn't available for this dive region yet. Try describing the animal instead."
        case .photoMatchingUnavailable(let code):
            includesDiagnostics
                ? "\(AppCopy.photoMatchingUnavailable)\nDiagnostic: \(code)"
                : AppCopy.photoMatchingUnavailable
        case .regionMismatch(let selected, let mentioned):
            "Your description mentions \(mentioned), but the selected dive region covers the \(selected.rawValue.capitalized). Choose another dive region and try again."
        }
    }

    /// Why there are no results, as far as the search knows.
    var emptyTitle: String {
        switch assessment?.level {
        case .insufficientInformation: AppCopy.nothingToCompareTitle
        case .noSupportedMatch: AppCopy.notInCatalogueTitle
        default: "No useful matches"
        }
    }
    var emptyMessage: String {
        switch assessment?.level {
        case .insufficientInformation: AppCopy.nothingToCompareMessage
        case .noSupportedMatch: AppCopy.notInCatalogueMessage
        default: "No useful match was found in the offline catalogue. Add more detail about color, shape, markings, size, habitat, behavior, depth, or location and try again."
        }
    }

#if DEBUG || DIVEID_INTERNAL || SWIFT_PACKAGE
    /// The description a search ran on; nil for photo searches and before a search has run.
    var diagnosedDescription: String? {
        guard assessment != nil, case .description(let description)? = request?.source else { return nil }
        return description
    }

    /// How the results came about, worked out again when asked for. Kept only in memory while shown.
    func diagnosticsReport() async -> String {
        guard let text = diagnosedDescription, let id = request?.context.region ?? packMetadata?.id,
              let pack = try? await catalog.loadPack(id: id), let report = try? await IdentificationDiagnostics.explain(text, refinement: guided?.refinement ?? request?.context.refinement, session: guided, pack: pack) else { return "Not available" }
        return report
    }
#endif

    // MARK: Refining a description search

    /// Description searches can always be refined, whatever the results.
    var canRefine: Bool {
        guard let request, case .description = request.source else { return false }
        switch state { case .loaded, .empty: return true; default: return false }
    }

    /// The clues this search already uses (empty for the first search), follow-up answers included.
    var currentRefinement: SearchRefinement { (guided.map(\.refinement) ?? request?.context.refinement) ?? SearchRefinement() }
    /// Details were added to an earlier search. Visual choices are where a search starts, not a detail.
    var isRefined: Bool { request?.context.refinesSessionID != nil || request?.context.refinement.map { $0.visual == nil } ?? false }
    /// What was chosen in the visual builder; nil for a written or photo search.
    var visualChoices: VisualDescription? { request?.context.refinement?.visual }
    /// What the diver wrote, as written; empty when a search has only choices.
    var writtenDescription: String { if case .description(let text)? = request?.source { text } else { "" } }
    /// The first, unrefined search in this chain.
    var rootSessionID: UUID { request?.context.refinesSessionID ?? sessionID }

    /// The results are close or thin: worth inviting the diver to add details.
    var isAmbiguous: Bool {
        switch state {
        case .empty: return true
        case .loaded(let matches):
            guard let first = matches.first else { return true }
            if first.informationLevel == .limited || first.informationLevel == .insufficient { return true }
            if first.matchStrength != .strong && first.matchStrength != .good { return true }
            if matches.count > 1, first.score - matches[1].score < 0.08 { return true }
            return false
        default: return false
        }
    }

    /// The questions to ask, most useful first (RefinementQuestions.order).
    func refinementQuestions(parser: some ObservationParsing = LocalObservationParser()) async -> [SearchRefinement.Dimension] {
        guard let request, case .description(let description) = request.source else { return SearchRefinement.Dimension.allCases }
        let candidates: [Species]
        if case .loaded(let matches) = state { candidates = matches.map(\.species) } else { candidates = [] }
        return RefinementQuestions.order(observation: await parser.parse(description), candidates: candidates, answered: Set(currentRefinement.guided.compactMap(\.refinementTopic)).union(visualChoices?.answered ?? []))
    }

    /// A new search: the same description, region and context, with these clues. Returns its
    /// session; nil when nothing would change or a refined search is already starting.
    func startRefinedSearch(_ refinement: SearchRefinement) async -> UUID? {
        guard !isStartingRefinedSearch, guided?.isUpdating != true, let request, case .description = request.source else { return nil }
        let current = currentRefinement
        guard refinement.answers != current.answers else {
            // Only the follow-up answers were cleared: that needs no new search.
            if refinement.guided.isEmpty, !current.guided.isEmpty { clearAnswers() }
            return nil
        }
        // A detail given now is newer than a follow-up answer about the same thing.
        var changed = refinement
        // The choices are changed in the builder, never from here.
        changed.visual = current.visual
        for dimension in SearchRefinement.Dimension.allCases {
            guard let answer = refinement.answers[dimension], answer != current.answers[dimension] else { continue }
            let topics = RefinementReader.topics(of: dimension, answer)
            changed.guided.removeAll { $0.refinementTopic.map(topics.contains) ?? false }
        }
        let wanted = changed.isEmpty ? nil : changed
        isStartingRefinedSearch = true
        defer { isStartingRefinedSearch = false }
        var context = request.context
        context.refinement = wanted
        context.refinesSessionID = rootSessionID
        let refined = IdentificationRequest(source: request.source, context: context)
        return try? await sessionStore.createSession(for: refined, photo: nil)
    }

    /// The clues a started search really uses, which can be fewer than were on the sheet.
    func refinement(of sessionID: UUID) async -> SearchRefinement? { try? await sessionStore.request(for: sessionID).context.refinement }

    // MARK: Follow-up questions

    /// Answers the question on screen. The results update in place.
    func answer(_ response: RefinementAnswer, to topic: RefinementTopic) { update { $0.answer(response, to: topic) } }
    func removeAnswer(_ topic: RefinementTopic) { update { $0.remove(topic) } }
    /// Back to the results the search started with.
    func clearAnswers() { update { $0.clear() } }
    func changeAnswer(_ topic: RefinementTopic) { guidedError = nil; guided?.change(topic) }
    func correctDescription(_ topic: RefinementTopic) { guidedError = nil; guided?.correct(topic) }
    func stopChangingAnswer() { guided?.stopEditing() }
    func dismissQuestions() { guided?.dismiss(); keepSession() }
    func resumeQuestions() { guided?.resume(); keepSession() }

    /// Finishes when the update under way does, for tests.
    func waitForUpdate() async { await updateTask?.value }

    private func update(_ change: (inout GuidedIdentificationSession) -> Bool) {
        guard var next = guided, let request, case .description(let description) = request.source else { return }
        let before = next, needsSearch = change(&next)
        guidedError = nil
        guided = next
        // A tap while the results update changes nothing.
        guard needsSearch else { if !next.isUpdating { showCurrent() }; return }
        let id = UUID(), wanted = next.refinement
        updateID = id; beforeUpdate = before
        updateTask?.cancel()
        var context = request.context
        context.refinement = wanted
        let search = IdentificationRequest(id: request.id, source: request.source, context: context, createdAt: request.createdAt)
        updateTask = Task { [service, sessionID] in
            do {
                let outcome = try await service.identifyOutcome(request: search, processedPhoto: nil)
                try Task.checkCancellation()
                guard updateID == id, let guidance = outcome.guidance, var session = guided else { return }
                let matches = normalized(outcome.matches).map { value in
                    var value = value
                    value.sourceSessionID = sessionID; value.observationDescription = description
                    return value
                }
                guard session.update(.init(matches: matches, assessment: outcome.assessment, guidance: guidance), for: wanted) else { return }
                updateID = nil; beforeUpdate = nil
                guided = session
                showCurrent()
            } catch {
                // The answer is taken back, so what is shown always matches the answers listed.
                guard updateID == id else { return }
                updateID = nil; beforeUpdate = nil
                guided = before
                if !(error is CancellationError) { guidedError = AppCopy.guidedFailed }
            }
        }
    }

    /// Shows the session's results, each carrying the answers in force for a save.
    private func showCurrent() {
        guard let guided else { return }
        assessment = guided.current.assessment
        let refinement = guided.recordedRefinement
        apply(guided.current.matches.map { var match = $0; match.refinement = refinement; return match })
        keepSession()
    }

    /// Kept with the search, so a rebuilt screen shows the same answers and results.
    private func keepSession() {
        guard let guided, !guided.isUpdating else { return }
        let matches: [IdentificationMatch] = if case .loaded(let matches) = state { matches } else { [] }
        let result = IdentificationSessionResult(matches: matches, completedAt: Date(), assessment: assessment, guided: guided)
        let previous = keepTask
        keepTask = Task { [sessionStore, sessionID] in
            await previous?.value
            try? await sessionStore.saveResult(result, for: sessionID)
        }
    }

    private func apply(_ matches: [IdentificationMatch]) {
        let displayed = normalized(matches)
        state = displayed.isEmpty ? .empty : .loaded(displayed)
    }

    private func normalized(_ matches: [IdentificationMatch]) -> [IdentificationMatch] {
        var seen = Set<UUID>()
        return Array(matches.sorted { $0.rank == $1.rank ? $0.score > $1.score : $0.rank < $1.rank }.filter { seen.insert($0.species.id).inserted }.prefix(10))
    }

    private func checkOwnership(_ id: UUID) throws {
        try Task.checkCancellation()
        guard loadID == id else { throw CancellationError() }
    }

    // Owned by the navigation route, not the results view's temporary visibility.
    func cancel() {
#if DEBUG || DIVEID_INTERNAL
        if case .loading = state { InternalSearchDiagnostics.shared.queryFinished(.cancelled) }
#endif
        loadID = nil
        loadTask?.cancel()
        loadTask = nil
        updateID = nil
        updateTask?.cancel()
        updateTask = nil
        if let beforeUpdate { guided = beforeUpdate; self.beforeUpdate = nil }
        if case .loading = state { state = .idle }
    }
}

