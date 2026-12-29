import SwiftUI

/// The store, and each illustrated species' primary illustration. Read once when the app
/// opens and put in the environment, so a screen knows straight away whether there is
/// anything to load, and its shape.
struct SpeciesIllustrations: Sendable {
    let store: SpeciesIllustrationStore
    var primaries: [UUID: SpeciesIllustration] = [:]

    var speciesIDs: Set<UUID> { Set(primaries.keys) }
    var isEmpty: Bool { primaries.isEmpty }
    /// Unapproved candidates are on show, in a development build.
    var hasPilots: Bool { primaries.values.contains { $0.pilot != nil } }
    func contains(_ species: Species) -> Bool { primaries[species.id] != nil }
}

private struct SpeciesIllustrationsKey: EnvironmentKey {
    static let defaultValue = SpeciesIllustrations(store: SpeciesIllustrationStore(packs: { [] }))
}

extension EnvironmentValues {
    var speciesIllustrations: SpeciesIllustrations {
        get { self[SpeciesIllustrationsKey.self] }
        set { self[SpeciesIllustrationsKey.self] = newValue }
    }
}

/// Provides the illustrations to every screen below it, and frees their memory when the
/// system asks.
struct SpeciesIllustrationsProvider: ViewModifier {
    @State private var illustrations: SpeciesIllustrations

    init(store: SpeciesIllustrationStore) { _illustrations = State(initialValue: SpeciesIllustrations(store: store)) }

    func body(content: Content) -> some View {
        content
            .environment(\.speciesIllustrations, illustrations)
            .task { illustrations.primaries = await illustrations.store.primaries() }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
#if DEBUG
                AppHealthEvents.shared.memoryWarning()
#endif
                let store = illustrations.store
                Task { await store.releaseMemory() }
            }
    }
}

/// A species illustration, or the neutral stand-in. The only view that draws one: screens
/// say which species and where it goes, never which file.
///
/// The whole animal is fitted, never cropped, stretched or recoloured. It sits on a mid-tone
/// plate because the app is almost black, and a black fish would vanish on it.
struct SpeciesIllustrationView: View {
    enum Presentation: Hashable {
        /// A list row, result card or dive row, this many points tall. The name is beside it,
        /// so VoiceOver skips it.
        case row(CGFloat)
        /// The species page: full width, as tall as the animal's shape needs, with a caption
        /// and a description.
        case page
#if DEBUG
        /// The pilot's full-screen view: the whole space, always from the display file.
        case fill
#endif

        /// Rows are 4:3, because most animals are wider than tall: in a square a shark is a
        /// thin line. They stop growing here, or the largest text would leave no room for names.
        static func rowSize(_ height: CGFloat) -> CGSize {
            let height = min(height, 108)
            return CGSize(width: (height * 4 / 3).rounded(), height: height)
        }
    }

    let speciesID: UUID
    let presentation: Presentation
    /// Nil for the species' primary illustration.
    var variant: SpeciesIllustrationRequest.Variant?

    init(species: UUID, presentation: Presentation, variant: SpeciesIllustrationRequest.Variant? = nil) {
        speciesID = species
        self.presentation = presentation
        self.variant = variant
    }

    @Environment(\.speciesIllustrations) private var illustrations
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var slot = IllustrationSlot()
#if DEBUG
    @Environment(\.pilotPresentation) private var trial
    fileprivate var onLoad: (@MainActor (SpeciesIllustrationRequest, SpeciesIllustrationState) -> Void)?
#endif

    private var request: SpeciesIllustrationRequest {
        let pixels: Double = switch presentation {
        // A tenth of enlargement can't be seen, and lets ordinary rows use the thumbnail file.
        case .row(let height): Double((Presentation.rowSize(height).width - 2 * Self.rowPadding) * displayScale) / 1.1
        case .page: Double(IllustrationRendition.full.rawValue)
#if DEBUG
        case .fill: Double(IllustrationRendition.full.rawValue)
#endif
        }
#if DEBUG
        if presentation != .fill, let rendition = trial?.rendition.rendition {
            return SpeciesIllustrationRequest(speciesID: speciesID, variant: variant, allowsLabelledPrimary: true, rendition: rendition, exact: true)
        }
#endif
        return SpeciesIllustrationRequest(speciesID: speciesID, variant: variant, allowsLabelledPrimary: true,
                                          rendition: .fitting(pixels: pixels))
    }

    private static let rowPadding: CGFloat = 3
    private static let pagePadding: CGFloat = AppTheme.Spacing.s  // the art has its own margin

    var body: some View {
        switch presentation {
        case .row(let height):
            // With no illustrations at all, lists are text: a column of identical symbols
            // tells a diver nothing. Once any species has one, every row keeps the space, so
            // names stay in line.
            if !illustrations.isEmpty {
                let size = Presentation.rowSize(height)
                plate(radius: 14, padding: Self.rowPadding)
                    .frame(width: size.width, height: size.height)
                    .accessibilityHidden(true)
            }
        case .page:
            if let primary = illustrations.primaries[speciesID] { page(primary) }
#if DEBUG
        case .fill: plate(radius: 0, padding: Self.pagePadding)
#endif
        }
    }

    /// A page with a missing or damaged picture closes up, as if there were none.
    @ViewBuilder private func page(_ primary: SpeciesIllustration) -> some View {
        switch slot.state(for: request) {
        case .notRequested, .loading, .loaded:
            let loaded = slot.state(for: request).image
            VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
                plate(radius: AppTheme.heroRadius, padding: Self.pagePadding)
                    .aspectRatio((loaded?.asset ?? primary).pagePlateRatio(padding: Self.pagePadding), contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(loaded?.asset.alternativeText ?? "Illustration loading")
                    .accessibilityAddTraits(.isImage)
                    .accessibilityIdentifier("speciesIllustration")
                Text(AppCopy.illustrationCaption(loaded.flatMap(Self.caption), pilot: (loaded?.asset ?? primary).pilot?.title))
                    .font(.caption).foregroundStyle(Color.appTextSecondary)
                    .accessibilityIdentifier("speciesIllustrationCaption")
            }
        default:
            EmptyView()
        }
    }

    /// Names what is drawn when it isn't what was asked for, or isn't a plain adult.
    private static func caption(_ loaded: LoadedIllustration) -> String? {
        loaded.label ?? (loaded.asset.variant.key == "adult" ? nil : loaded.asset.variant.label)
    }

    private func plate(radius: CGFloat, padding: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let hasOne = illustrations.primaries[speciesID] != nil
        let request = request
        let state = hasOne ? slot.state(for: request) : .unassigned
        return ZStack {
            switch state {
            case .loaded(let loaded):
                shape.fill(background)
                picture(loaded.image).padding(padding)
            case .notRequested, .loading:
                // The empty plate, without a spinner: the picture is a moment away.
                shape.fill(background)
            default:
                shape.fill(Color.appSurfaceElevated)
                Image(systemName: "water.waves")
                    .resizable().scaledToFit()
                    .foregroundStyle(Color.appTextSecondary.opacity(0.5))
                    .frame(maxWidth: 28, maxHeight: 28)
                    .padding(AppTheme.Spacing.s)
            }
        }
        .overlay(shape.strokeBorder(contrast == .increased ? Color.appTextSecondary : Color.appStroke, lineWidth: 1))
        .task(id: hasOne ? request : nil) {
            guard hasOne else { return }
            slot.begin(request)
            let result = await illustrations.store.load(request)
            guard !Task.isCancelled else { return }
            slot.finish(request, result)
#if DEBUG
            onLoad?(request, result)
#endif
        }
        // Lists may keep a row's state after it scrolls away, and the gallery its visited pages.
        // Without this, every picture passed would stay in memory, outside the cache's limit.
        // Coming back loads again, usually from the cache. Only a picture is dropped: forgetting
        // a failure would bring a closed-up page back to fail again.
        .onDisappear { if dropsPictureWhenHidden, slot.state(for: request).image != nil { slot = IllustrationSlot() } }
    }

    private var dropsPictureWhenHidden: Bool {
        if case .row = presentation { return true }
#if DEBUG
        return trial != nil
#else
        return false
#endif
    }

    private var background: AnyShapeStyle {
#if DEBUG
        if let trial { return trial.background.style }
#endif
        return AnyShapeStyle(LinearGradient.appIllustrationPlate)
    }

    @ViewBuilder private func picture(_ image: IllustrationImage) -> some View {
        if let cgImage = image.cgImage {
            Image(decorative: cgImage, scale: displayScale).resizable().interpolation(.high).scaledToFit()
        }
    }
}

#if DEBUG
extension SpeciesIllustrationView {
    /// Tells the pilot's diagnostics what was asked for and what came, each time that changes.
    func onLoad(_ action: @escaping @MainActor (SpeciesIllustrationRequest, SpeciesIllustrationState) -> Void) -> Self {
        var copy = self
        copy.onLoad = action
        return copy
    }
}

private struct PilotPresentationKey: EnvironmentKey { static let defaultValue: PilotPresentation? = nil }

extension EnvironmentValues {
    /// Set only by the pilot gallery. Nil everywhere else, which is the app's own presentation.
    var pilotPresentation: PilotPresentation? {
        get { self[PilotPresentationKey.self] }
        set { self[PilotPresentationKey.self] = newValue }
    }
}

extension PilotPresentation.Background {
    /// Drawn behind the picture, which is never changed. On the main actor like the gradient,
    /// which gets that from being a view.
    @MainActor var style: AnyShapeStyle {
        switch self {
        case .plate: AnyShapeStyle(LinearGradient.appIllustrationPlate)
        case .screen: AnyShapeStyle(Color.clear)  // what is behind shows through
        case .black: AnyShapeStyle(Color.black)
        case .lightGrey: AnyShapeStyle(Color(red: 0.85, green: 0.85, blue: 0.85))
        case .white: AnyShapeStyle(Color.white)
        }
    }
}
#endif
