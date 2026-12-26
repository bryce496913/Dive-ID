#if DEBUG
import SwiftUI

/// Debug only: whether the app shows the CX-005 pilot candidates. On unless switched off
/// here, or for one run with the launch argument `-pilotIllustrations NO`.
enum PilotIllustrations {
    static let settingKey = "pilotIllustrations"
    static var isEnabled: Bool { UserDefaults.standard.object(forKey: settingKey) == nil || UserDefaults.standard.bool(forKey: settingKey) }
}

/// Debug only: every pilot candidate in the reviewers' order, drawn by the same view and
/// store as the rest of the app. It changes no review record.
struct PilotIllustrationsView: View {
    let router: AppRouter
    @State private var guide: FieldGuideViewModel
    @State private var pilots: [SpeciesIllustration]?
    @State private var opened: OpenedPilot?
    @State private var check: String?
    @AppStorage(PilotIllustrations.settingKey) private var isEnabled = true
    @Environment(\.speciesIllustrations) private var illustrations
    @ScaledMetric(relativeTo: .body) private var thumbnail: CGFloat = 64

    init(catalog: any MarineSpeciesCatalogRepository, router: AppRouter) {
        self.router = router
        _guide = State(initialValue: FieldGuideViewModel(catalog: catalog))
    }

    private struct OpenedPilot: Identifiable { let id: String }

    var body: some View {
        List {
            Section {
                Text(AppCopy.pilotIllustrationNotice).font(.subheadline)
                Toggle("Show pilots in the app", isOn: $isEnabled).accessibilityIdentifier("pilotToggle")
                Text("Takes effect the next time the app opens.").font(.footnote).foregroundStyle(Color.appTextSecondary)
            }
            .listRowBackground(Color.appSurface)
            if let pilots {
                Section("\(pilots.count) candidates") {
                    if pilots.isEmpty { Text(isEnabled ? "No pilot illustrations are in this build." : "Pilots are switched off.") }
                    ForEach(pilots, id: \.assetID) { pilot in
                        Button { opened = OpenedPilot(id: pilot.assetID) } label: { row(pilot) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("pilot_\(pilot.pilot?.number ?? "")")
                    }
                }
                .listRowBackground(Color.appSurface)
                Section("Loading check") {
                    Button("Load every picture") { Task { await loadAll(pilots) } }.accessibilityIdentifier("pilotLoadAll")
                    if let check { Text(check).font(.footnote).accessibilityIdentifier("pilotLoadResult") }
                }
                .listRowBackground(Color.appSurface)
            }
        }
        .scrollContentBackground(.hidden)
        .appScreenBackground()
        .navigationTitle("Pilot Illustrations")
        .task {
            await guide.load()
            pilots = await illustrations.store.pilots()
        }
        .sheet(item: $opened) { opened in
            PilotPager(pilots: pilots ?? [], selection: opened.id, species: species) { species in
                self.opened = nil
                router.navigate(to: .speciesDetail(species, nil))
            }
        }
    }

    private func species(_ pilot: SpeciesIllustration) -> Species? {
        guide.catalogue?.entries.first { $0.species.id == pilot.speciesID }?.species
    }

    private func row(_ pilot: SpeciesIllustration) -> some View {
        HStack(spacing: AppTheme.Spacing.m) {
            SpeciesIllustrationView(species: pilot.speciesID, presentation: .row(thumbnail))
            VStack(alignment: .leading, spacing: AppTheme.Spacing.xxs) {
                Text("\(pilot.pilot?.number ?? "") · \(species(pilot)?.commonName ?? "Not in the catalogue")").font(.headline)
                Text(species(pilot)?.scientificName ?? "").italic().font(.subheadline).foregroundStyle(Color.appTextSecondary)
                Text("r\(pilot.revision) · \(pilot.variant.label) · Science: \(PilotPager.words(pilot.pilot?.scientificQA))")
                    .font(.caption).foregroundStyle(Color.appTextSecondary)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// Loads both sizes of all of them from the files, and says which failed and how long it took.
    private func loadAll(_ pilots: [SpeciesIllustration]) async {
        check = "Loading…"
        var failed: [String] = [], times: [IllustrationRendition: Duration] = [:]
        await illustrations.store.releaseMemory()
        for rendition in [IllustrationRendition.thumbnail, .full] {
            let start = ContinuousClock.now
            for pilot in pilots {
                let state = await illustrations.store.load(.init(speciesID: pilot.speciesID, variant: .key(pilot.variant.key), rendition: rendition))
                if state.image?.asset != pilot { failed.append("\(pilot.pilot?.number ?? "") \(rendition == .full ? "display" : "thumbnail")") }
            }
            times[rendition] = ContinuousClock.now - start
        }
        // A thumbnail that fell back to the display image loads, but isn't right.
        let problems = await illustrations.store.diagnostics.filter { $0.code != .manifestMissing }.map(\.message).sorted()
        let milliseconds = { (rendition: IllustrationRendition) in Int((times[rendition] ?? .zero) / .milliseconds(1)) }
        check = (["\(2 * pilots.count - failed.count) of \(2 * pilots.count) pictures loaded.",
                  "Thumbnails: \(milliseconds(.thumbnail)) ms. Full size: \(milliseconds(.full)) ms.",
                  "In memory: \(await illustrations.store.cachedByteCount / 1_000_000) MB."]
                 + (failed.isEmpty ? [] : ["Failed: " + failed.joined(separator: ", ")]) + problems).joined(separator: "\n")
    }
}

/// One candidate at species-page size, with what its review still asks for. Swipe for the next.
private struct PilotPager: View {
    let pilots: [SpeciesIllustration]
    @State var selection: String
    let species: (SpeciesIllustration) -> Species?
    let openPage: (Species) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TabView(selection: $selection) {
                ForEach(pilots, id: \.assetID) { pilot in
                    ScrollView {
                        VStack(alignment: .leading, spacing: AppTheme.Spacing.l) {
                            SpeciesIllustrationView(species: pilot.speciesID, presentation: .page)
                            Text(species(pilot)?.commonName ?? "Not in the catalogue").font(.title.bold())
                            Text(species(pilot)?.scientificName ?? "").italic().foregroundStyle(Color.appTextSecondary)
                            if let found = species(pilot) {
                                Button("Open species page") { openPage(found) }
                                    .buttonStyle(.bordered).accessibilityIdentifier("pilotOpenSpecies")
                            }
                            if let review = pilot.pilot {
                                detail("Candidate", "Revision \(pilot.revision), \(pilot.variant.label), \(pilot.view.rawValue) view, \(pilot.display.width) × \(pilot.display.height)")
                                detail("Science", "\(Self.words(review.scientificQA)), \(review.severity). \(review.issue) \(review.action)")
                                detail("Technical", "\(Self.words(review.technicalQA)): \(review.technicalIssues)")
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .padding(.bottom, AppTheme.Spacing.xxl)
                    }
                    .tag(pilot.assetID)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .appScreenBackground()
            .navigationTitle("\((pilots.firstIndex { $0.assetID == selection } ?? 0) + 1) of \(pilots.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Previous", systemImage: "chevron.left") { move(-1) }.disabled(selection == pilots.first?.assetID)
                    Button("Next", systemImage: "chevron.right") { move(1) }.disabled(selection == pilots.last?.assetID)
                }
            }
        }
    }

    private func move(_ step: Int) {
        guard let index = pilots.firstIndex(where: { $0.assetID == selection }), pilots.indices.contains(index + step) else { return }
        withAnimation { selection = pilots[index + step].assetID }
    }

    private func detail(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xxs) {
            Text(title).font(.headline)
            Text(text).font(.subheadline).foregroundStyle(Color.appTextSecondary)
        }
    }

    static func words(_ status: String?) -> String { (status ?? "unknown").replacingOccurrences(of: "_", with: " ").lowercased() }
}
#endif
