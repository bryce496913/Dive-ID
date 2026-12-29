import SwiftUI

@main
struct DiveIDApp: App {
    @State private var router: AppRouter
    private let identificationService: any MarineLifeIdentificationService
    private let savedRepository: any SavedLogRepository
    private let sessionStore: any IdentificationSessionStore
    private let photoProcessor: any PhotoProcessingService
    private let catalogRepository: any MarineSpeciesCatalogRepository
    private let regionRepository: any SelectedDiveRegionRepository
    private let features = FeatureAvailability.current
    private let retrievalEngine: DescriptionRetrievalEngine
    private let feedback: DiverFeedbackService
    private let illustrations: SpeciesIllustrationStore
#if DEBUG
    private let semanticDiagnostics: DebugSemanticDiagnosticsReporter
#endif

    init() {
        let catalogRepository = BundleMarineSpeciesCatalogRepository()
        self.catalogRepository = catalogRepository
        self.regionRepository = UserDefaultsSelectedDiveRegionRepository()
        // Deliberately opt-in: production installations use the production default unless a
        // developer build sets DiveIDExperimentalSemanticSearch, or DiveIDPreviousSearch to
        // compare with the engine before evidence matching.
        #if DEBUG
        retrievalEngine = UserDefaults.standard.bool(forKey: "DiveIDExperimentalSemanticSearch") ? .experimentalCoreML
            : UserDefaults.standard.bool(forKey: "DiveIDPreviousSearch") ? .productionBM25 : .productionDefault
        let semanticDiagnostics = DebugSemanticDiagnosticsReporter()
        self.semanticDiagnostics = semanticDiagnostics
        #else
        // Experimental selection and its diagnostics are both excluded from production.
        retrievalEngine = .productionDefault
        #endif
        #if DEBUG
        let searchEngine = ConfiguredDescriptionSearchEngine(selection: retrievalEngine, diagnostics: semanticDiagnostics)
        #else
        let searchEngine = ConfiguredDescriptionSearchEngine(selection: retrievalEngine)
        #endif
        let features = FeatureAvailability.current
        // Photo identification: Debug and Internal only. Release never builds the photo service.
#if DEBUG || DIVEID_INTERNAL
        let photoIdentification = PhotoIdentificationService.forApp(
            features: features, searchEngine: searchEngine, recognizers: Self.makePhotoRecognizers())
#else
        let photoIdentification: PhotoIdentificationService? = nil
#endif
        identificationService = LocalMarineLifeIdentificationService(
            catalogRepository: catalogRepository,
            searchEngine: searchEngine,
            photoIdentification: photoIdentification,
            features: features
        )
        savedRepository = Self.makeSavedRepository()
        let sessionStore = InMemoryIdentificationSessionStore()
        self.sessionStore = sessionStore
        self.router = AppRouter(sessionStore: sessionStore, features: features)
        photoProcessor = DefaultPhotoProcessingService()
        feedback = Self.makeFeedbackService()
        illustrations = Self.makeIllustrationStore()
    }

#if DEBUG || DIVEID_INTERNAL
    /// Vision feature prints against the bundled reference index, loaded on first use. A
    /// missing or stale index is reported, never replaced by other results. UI tests use
    /// the deterministic test recognizer (-uiTestingSamplePhoto, Debug only).
    private static func makePhotoRecognizers() -> any PhotoRecognizerProviding {
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTestingSamplePhoto") { return StubPhotoRecognizerProvider() }
#endif
        return ConfiguredPhotoRecognizerProvider(bundled: BundledPhotoIndexProvider.bundled(), fallback: nil)
    }
#endif

    /// UI tests pass -resetDiveLogForUITests for an empty dive log in a temporary file (Debug
    /// only), so real saved identifications are never touched. -keepDiveLogForUITests reopens
    /// that same file without emptying it, to check what survives a relaunch.
    private static func makeSavedRepository() -> PersistentSavedIdentificationRepository {
#if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-resetDiveLogForUITests") || arguments.contains("-keepDiveLogForUITests") {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("uitest-saved-identifications.json")
            if arguments.contains("-resetDiveLogForUITests") { try? FileManager.default.removeItem(at: file) }
            return PersistentSavedIdentificationRepository { try JSONSavedIdentificationRepository(fileURL: file) }
        }
#endif
        return PersistentSavedIdentificationRepository()
    }

    /// The app's approved illustrations. A Debug build adds the unapproved ones for species
    /// that have none, unless they are switched off (PilotIllustrations.isEnabled). UI tests can
    /// point it at a folder of test shapes instead. Release and Internal have only the first.
    private static func makeIllustrationStore() -> SpeciesIllustrationStore {
#if DEBUG
        if let folder = ProcessInfo.processInfo.environment["DIVEID_TEST_ILLUSTRATIONS"] {
            return SpeciesIllustrationStore(packs: {
                [IllustrationPack(directory: URL(fileURLWithPath: folder, isDirectory: true),
                                  cataloguePackVersion: IllustrationPack.bundled().cataloguePackVersion, eligibility: .testFixtures())]
            })
        }
        if PilotIllustrations.isEnabled { return SpeciesIllustrationStore(packs: { [.bundled()] + IllustrationPack.unapproved() }) }
#endif
        return SpeciesIllustrationStore()
    }

    /// Feedback is stored only on this device. UI tests pass -resetFeedbackForUITests for a
    /// fresh install's feedback state (Debug only), without touching real feedback.
    @MainActor private static func makeFeedbackService() -> DiverFeedbackService {
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-resetFeedbackForUITests") {
            let suite = "DiveIDUITestFeedback"
            UserDefaults().removePersistentDomain(forName: suite)
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("uitest-diver-feedback.json")
            try? FileManager.default.removeItem(at: file)
            return DiverFeedbackService(
                repository: PersistentDiverFeedbackRepository(makeRepository: { try JSONDiverFeedbackRepository(fileURL: file) }),
                settings: UserDefaultsFeedbackSettings(defaults: UserDefaults(suiteName: suite) ?? .standard))
        }
#endif
        return DiverFeedbackService(repository: PersistentDiverFeedbackRepository(), settings: UserDefaultsFeedbackSettings())
    }

    var body: some Scene {
        WindowGroup {
            RootView(
                router: router,
                identificationService: identificationService,
                savedRepository: savedRepository,
                sessionStore: sessionStore,
                photoProcessor: photoProcessor,
                catalogRepository: catalogRepository,
                regionRepository: regionRepository,
                features: features,
                feedback: feedback,
                illustrations: illustrations
            )
            .preferredColorScheme(.dark)
            .fontDesign(.rounded)
            .safeAreaInset(edge: .bottom, spacing: 0) {
#if DEBUG
                // Only while trying another engine. On every screen it hid how the app really fits
                // a phone, and with the app's own engine it had nothing to say; the health report
                // names the engine. Its text size is capped, and it reserves its space, so it
                // can't cover the search controls.
                if retrievalEngine != .productionDefault {
                    DebugSemanticSearchStatusView(selection: retrievalEngine, reporter: semanticDiagnostics)
                        .dynamicTypeSize(...DynamicTypeSize.large)
                        .allowsHitTesting(false)
                }
#elseif DIVEID_INTERNAL
                // An Internal build must never be mistaken for Release on screen.
                InternalBuildBanner().dynamicTypeSize(...DynamicTypeSize.large).allowsHitTesting(false)
#endif
            }
        }
    }
}

#if DIVEID_INTERNAL && !DEBUG
/// Shown on every screen of the Internal configuration: optimized like Release, but
/// opening the draft development catalogue. Never compiled into Release or Debug.
private struct InternalBuildBanner: View {
    var body: some View {
        Text("Internal build · draft catalogue · not Release")
            .font(.caption2.monospaced().bold())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Color.appWarning)
            .foregroundStyle(.black)
            .accessibilityIdentifier("internalBuildBanner")
    }
}
#endif
