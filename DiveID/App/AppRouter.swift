import Observation
import Foundation

enum AppRoute: Hashable {
    case descriptionSearch
    case visualIdentification
    case photoIdentification
    case identificationResults(sessionID: UUID)
    case speciesDetail(Species, IdentificationMatch?)
    case savedIdentification(SavedIdentification)
    case savedIdentifications
    case offlineRegions
    case credits
    case speciesCatalogue
    case fieldGuide
    case fieldGuideGroup(id: String)
    case dive(id: UUID)
#if DEBUG
    case pilotIllustrations
    case appHealth
#endif
}

@MainActor @Observable
final class AppRouter {
    var path: [AppRoute] = [] {
        didSet {
            // A disabled feature is never reachable, even by a programmatic push.
            if !features.photoIdentificationEnabled, path.contains(.photoIdentification) {
                path.removeAll { $0 == .photoIdentification }
            }
            reconcileSessions(previous: oldValue)
        }
    }
    let features: FeatureAvailability
    private let sessionStore: any IdentificationSessionStore
    @ObservationIgnored private var resultsModels: [UUID: IdentificationResultsViewModel] = [:]
    @ObservationIgnored private var sessionUpdateTask: Task<Void, Never>?
    /// One field guide per visit, shared by its group screens; dropped when the guide closes.
    @ObservationIgnored private var fieldGuide: FieldGuideViewModel?
    /// One visual builder per visit, kept behind the results and species pages it opens.
    @ObservationIgnored private var visualSession: VisualIdentificationSession?
    /// What the next builder starts from, when it is opened from a written search.
    @ObservationIgnored private var visualStart: (note: String, refinement: SearchRefinement)?
    /// One Dive Log per visit, shared by its dive pages; dropped when the log closes.
    @ObservationIgnored private var diveLog: DiveLogViewModel?

    init(sessionStore: any IdentificationSessionStore = InMemoryIdentificationSessionStore(), features: FeatureAvailability = .current) {
        self.sessionStore = sessionStore
        self.features = features
    }

    func navigate(to route: AppRoute) { path.append(route) }

    /// For a screen whose work finished after a wait: opens the route only if that screen is
    /// still on top. A diver who went back isn't sent on, and a second tap opens nothing twice.
    @discardableResult
    func navigate(to route: AppRoute, from screen: AppRoute) -> Bool {
        guard path.last == screen else { return false }
        path.append(route)
        return true
    }

    /// The clues last applied to each first search, so reopening "Add details" shows them.
    @ObservationIgnored private(set) var latestRefinements: [UUID: SearchRefinement] = [:]

    /// Shows a refined search. It replaces a refined results page on top (the newer request
    /// supersedes it, and the old one is cancelled with its session), so Back always returns
    /// to the first search's results.
    func showRefinedResults(_ sessionID: UUID, refinement: SearchRefinement, root: UUID, replacingRefined current: UUID?) {
        latestRefinements[root] = refinement
        if let current, path.last == .identificationResults(sessionID: current) {
            path[path.count - 1] = .identificationResults(sessionID: sessionID)
        } else {
            path.append(.identificationResults(sessionID: sessionID))
        }
    }
    func goBack() { if !path.isEmpty { path.removeLast() } }

    func resultsModel(sessionID: UUID, service: any MarineLifeIdentificationService,
                      catalog: any MarineSpeciesCatalogRepository) -> IdentificationResultsViewModel {
        if let existing = resultsModels[sessionID] { return existing }
        let model = IdentificationResultsViewModel(sessionID: sessionID, service: service,
                                                   sessionStore: sessionStore, catalog: catalog)
        resultsModels[sessionID] = model
        return model
    }

    func visualSession(service: any MarineLifeIdentificationService, catalog: any MarineSpeciesCatalogRepository,
                       regionRepository: any SelectedDiveRegionRepository) -> VisualIdentificationSession {
        if let visualSession { return visualSession }
        let session = VisualIdentificationSession(note: visualStart?.note ?? "", refinement: visualStart?.refinement ?? SearchRefinement(), sessionStore: sessionStore,
                                                  service: service, catalog: catalog, regionRepository: regionRepository)
        visualStart = nil
        visualSession = session
        return session
    }

    /// Opens the builder for the search on screen: back to it when the search came from there, and
    /// otherwise a new one that starts from what was written and answered.
    func editVisualDescription(note: String, refinement: SearchRefinement) {
        if let index = path.lastIndex(of: .visualIdentification) { path.removeSubrange((index + 1)...); return }
        visualStart = (note, refinement)
        path.append(.visualIdentification)
    }

    /// Answers given on a results page belong to the visit, so the builder takes them back when
    /// the page it opened is left.
    private func returnToBuilder(from previous: [AppRoute]) {
        guard let visualSession, path.last == .visualIdentification, let start = previous.lastIndex(of: .visualIdentification), path.count == start + 1 else { return }
        let left = previous[(start + 1)...].compactMap { if case .identificationResults(let id) = $0 { return id }; return nil as UUID? }
        guard let id = left.last, let model = resultsModels[id], model.request != nil else { return }
        var answers = model.currentRefinement
        // Details added on a page the diver then went back from still count, as "Add Details" shows them.
        if !model.isRefined, let latest = latestRefinements[id] { answers.answers = latest.answers }
        visualSession.takeBack(answers)
    }

    func fieldGuideModel(catalog: any MarineSpeciesCatalogRepository) -> FieldGuideViewModel {
        if let fieldGuide { return fieldGuide }
        let model = FieldGuideViewModel(catalog: catalog)
        fieldGuide = model
        return model
    }

    func diveLogModel(repository: any SavedLogRepository, catalog: any MarineSpeciesCatalogRepository) -> DiveLogViewModel {
        if let diveLog { return diveLog }
        let model = DiveLogViewModel(repository: repository, catalog: catalog)
        diveLog = model
        return model
    }

    private static func sessions(in path: [AppRoute]) -> Set<UUID> {
        Set(path.compactMap { route in
            switch route {
            case .identificationResults(let id): return id
            case .speciesDetail(_, let match): return match?.sourceSessionID
            default: return nil // Persisted sightings do not own temporary sessions.
            }
        })
    }

    private func reconcileSessions(previous: [AppRoute]) {
        returnToBuilder(from: previous)
        if !path.contains(.visualIdentification) { visualSession?.cancel(); visualSession = nil }
        if !path.contains(.fieldGuide) { fieldGuide = nil }
        if !path.contains(.savedIdentifications) { diveLog = nil }
        let active = Self.sessions(in: path)
        latestRefinements = latestRefinements.filter { active.contains($0.key) }
        let removed = Self.sessions(in: previous).subtracting(active)
        for id in removed {
            resultsModels.removeValue(forKey: id)?.cancel()
        }
        // Serialize actor updates so fast path edits cannot reorder pin/release work.
        let preceding = sessionUpdateTask
        sessionUpdateTask = Task { [sessionStore] in
            await preceding?.value
            for id in removed { await sessionStore.removeSession(id) }
            await sessionStore.retainSessions(active)
        }
    }

    func waitForSessionUpdates() async { await sessionUpdateTask?.value }
}
