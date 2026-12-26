import SwiftUI

/// The store, and which species have an illustration. Read once when the app opens and put
/// in the environment, so a screen knows straight away whether there is anything to load.
struct SpeciesIllustrations: Sendable {
    let store: SpeciesIllustrationStore
    var speciesIDs: Set<UUID> = []

    func contains(_ species: Species) -> Bool { speciesIDs.contains(species.id) }
}

private struct SpeciesIllustrationsKey: EnvironmentKey {
    static let defaultValue = SpeciesIllustrations(store: SpeciesIllustrationStore(pack: { IllustrationPack(directory: nil, cataloguePackVersion: nil) }))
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
            .task { illustrations.speciesIDs = await illustrations.store.illustratedSpeciesIDs() }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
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
        /// A list row, result card or dive row: a square of this many points. The name is
        /// beside it, so VoiceOver skips it.
        case row(CGFloat)
        /// The species page: full width, at most this tall, with a caption and a description.
        case page(CGFloat)
    }

    let species: Species
    let presentation: Presentation
    /// Nil for the species' primary illustration.
    var variant: SpeciesIllustrationRequest.Variant? = nil

    @Environment(\.speciesIllustrations) private var illustrations
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var slot = IllustrationSlot()

    private var request: SpeciesIllustrationRequest {
        // Rows stop at the middle size: at the largest text they'd otherwise each decode a page-sized image.
        let pixels: Double = switch presentation {
        case .row(let side): min(Double(side * displayScale), Double(IllustrationRendition.medium.rawValue))
        case .page: Double(IllustrationRendition.full.rawValue)
        }
        return SpeciesIllustrationRequest(speciesID: species.id, variant: variant, allowsLabelledPrimary: true,
                                          rendition: .fitting(pixels: pixels))
    }

    var body: some View {
        switch presentation {
        case .row(let side):
            // With no illustrations at all, lists are text: a column of identical symbols
            // tells a diver nothing. Once any species has one, every row keeps the space, so
            // names stay in line.
            if !illustrations.speciesIDs.isEmpty {
                plate(radius: 14, padding: 3)
                    .frame(width: side, height: side)
                    .accessibilityHidden(true)
            }
        case .page(let height):
            if illustrations.contains(species) { page(height) }
        }
    }

    /// A page with a missing or damaged picture closes up, as if there were none.
    @ViewBuilder private func page(_ height: CGFloat) -> some View {
        switch slot.state(for: request) {
        case .notRequested, .loading, .loaded:
            let loaded = slot.state(for: request).image
            VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
                plate(radius: AppTheme.heroRadius, padding: AppTheme.Spacing.l)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(loaded?.asset.alternativeText ?? "Illustration loading")
                    .accessibilityAddTraits(.isImage)
                    .accessibilityIdentifier("speciesIllustration")
                Text(AppCopy.illustrationCaption(loaded.flatMap(Self.caption)))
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
        let hasOne = illustrations.contains(species)
        let request = request
        let state = hasOne ? slot.state(for: request) : .unassigned
        return ZStack {
            switch state {
            case .loaded(let loaded):
                shape.fill(LinearGradient.appIllustrationPlate)
                picture(loaded.image).padding(padding)
            case .notRequested, .loading:
                // The empty plate, without a spinner: the picture is a moment away.
                shape.fill(LinearGradient.appIllustrationPlate)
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
        }
    }

    @ViewBuilder private func picture(_ image: IllustrationImage) -> some View {
        if let cgImage = image.cgImage {
            Image(decorative: cgImage, scale: displayScale).resizable().interpolation(.high).scaledToFit()
        }
    }
}
