#if DEBUG
import SwiftUI

/// Debug only: whether the app shows the pilot candidates. On unless switched off here, or
/// for one run with the launch argument `-pilotIllustrations NO`.
enum PilotIllustrations {
    static let settingKey = "pilotIllustrations"
    static var isEnabled: Bool { UserDefaults.standard.object(forKey: settingKey) == nil || UserDefaults.standard.bool(forKey: settingKey) }
}

/// Debug only: every pilot candidate in the reviewers' order, drawn by the same view and
/// store as the rest of the app, with controls to try other presentations and take notes.
/// It changes no review record, and its settings reach no other screen.
struct PilotIllustrationsView: View {
    let router: AppRouter
    @State private var guide: FieldGuideViewModel
    @State private var model = PilotReviewModel()
    @State private var pilots: [SpeciesIllustration]?
    @State private var opened: OpenedPilot?
    @State private var exportFiles: [URL]?
    @AppStorage(PilotIllustrations.settingKey) private var isEnabled = true
    @Environment(\.speciesIllustrations) private var illustrations
    @ScaledMetric(relativeTo: .body) private var appHeight: CGFloat = 64

    init(catalog: any MarineSpeciesCatalogRepository, router: AppRouter) {
        self.router = router
        _guide = State(initialValue: FieldGuideViewModel(catalog: catalog))
    }

    private struct OpenedPilot: Identifiable { let id: String }

    private var rowHeight: CGFloat { model.presentation.rowSize.points.map { CGFloat($0) } ?? appHeight }

    var body: some View {
        List {
            if let pilots {
                Section("\(pilots.count) candidates") {
                    if pilots.isEmpty { Text(isEnabled ? "No pilot illustrations are in this build." : "Pilots are switched off.") }
                    ForEach(pilots, id: \.assetID) { pilot in
                        Button { opened = OpenedPilot(id: pilot.assetID) } label: {
                            PilotRow(pilot: pilot, species: species(pilot), height: rowHeight, model: model)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("pilot_\(pilot.pilot?.number ?? "")")
                    }
                }
                // "App screen" means the app's own background, so the row's card steps aside.
                .listRowBackground(model.presentation.background == .screen ? Color.clear : Color.appSurface)
                review(pilots)
            }
            Section("This build") {
                Text(AppCopy.pilotIllustrationNotice).font(.subheadline)
                Toggle("Show pilots in the app", isOn: $isEnabled).accessibilityIdentifier("pilotToggle")
                Text("Takes effect the next time the app opens.").font(.footnote).foregroundStyle(Color.appTextSecondary)
            }
            .listRowBackground(Color.appSurface)
        }
        .scrollContentBackground(.hidden)
        .appScreenBackground()
        .environment(\.pilotPresentation, model.presentation)
        .safeAreaInset(edge: .top, spacing: 0) {
            if pilots?.isEmpty == false { PilotControls(model: model, frameHeight: rowHeight) }
        }
        .navigationTitle("Pilot Illustrations")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            model.open()
            await guide.load()
            pilots = await illustrations.store.pilots()
        }
        // An export made before a change would be out of date.
        .onChange(of: model.notes) { exportFiles = nil }
        .onChange(of: model.presentation) { exportFiles = nil }
        .onChange(of: model.loadCheck) { exportFiles = nil }
        .sheet(item: $opened) { opened in
            PilotPager(pilots: pilots ?? [], selection: opened.id, model: model, species: species) { species in
                self.opened = nil
                router.navigate(to: .speciesDetail(species, nil))
            }
            .environment(\.pilotPresentation, model.presentation)
        }
    }

    private func review(_ pilots: [SpeciesIllustration]) -> some View {
        Section("Review") {
            Text("\(pilots.filter { !model.notes(for: $0).isEmpty }.count) of \(pilots.count) have notes")
                .accessibilityIdentifier("pilotReviewed")
            let unfinished = pilots.filter { !model[draft: $0].isEmpty }.compactMap(\.pilot?.number)
            if !unfinished.isEmpty {
                Text("Not saved yet, so not in the export: \(unfinished.joined(separator: ", "))").foregroundStyle(Color.appWarning).accessibilityIdentifier("pilotUnfinished")
            }
            if let problem = model.problem { Text(problem).foregroundStyle(Color.appError).accessibilityIdentifier("pilotProblem") }
            Button("Load every picture") { Task { await model.loadAll(pilots, from: illustrations.store) } }
                .disabled(model.isLoadingAll).accessibilityIdentifier("pilotLoadAll")
            if let check = model.loadCheck { Text(check).font(.footnote).accessibilityIdentifier("pilotLoadResult") }
            Button("Prepare export") { Task { await prepareExport(pilots) } }.accessibilityIdentifier("pilotExport")
            if let exportFiles {
                ShareLink(items: exportFiles) { Label("Share review", systemImage: "square.and.arrow.up") }.accessibilityIdentifier("pilotShare")
            }
            Text("A JSON file and a readable summary. Your notes, this phone's model and iOS version, and loading times. No photos, dives or sightings. Nothing is sent unless you share it.")
                .font(.footnote).foregroundStyle(Color.appTextSecondary)
        }
        .listRowBackground(Color.appSurface)
    }

    private func species(_ pilot: SpeciesIllustration) -> Species? {
        guide.catalogue?.entries.first { $0.species.id == pilot.speciesID }?.species
    }

    private func prepareExport(_ pilots: [SpeciesIllustration]) async {
        var names: [UUID: (common: String, scientific: String)] = [:]
        for pilot in pilots { if let found = species(pilot) { names[pilot.speciesID] = (found.commonName, found.scientificName) } }
        exportFiles = await model.export(pilots, names: names, from: illustrations.store)
    }
}

/// One candidate as a list row. The picture's frame is the chosen size; the row is as tall as
/// its frame or its text needs, plus the list's own padding.
private struct PilotRow: View {
    let pilot: SpeciesIllustration
    let species: Species?
    let height: CGFloat
    let model: PilotReviewModel
    @State private var contentHeight: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Above the text at accessibility sizes, as on result cards.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.Spacing.m)) : AnyLayout(HStackLayout(spacing: AppTheme.Spacing.m))
        layout {
            SpeciesIllustrationView(species: pilot.speciesID, presentation: .row(height))
                .onLoad { model.record(pilot, $0, $1, on: .list) }
            VStack(alignment: .leading, spacing: AppTheme.Spacing.xxs) {
                Text("\(pilot.pilot?.number ?? "") · \(species?.commonName ?? "Not in the catalogue")").font(.headline)
                Text(species?.scientificName ?? "").italic().font(.subheadline).foregroundStyle(Color.appTextSecondary)
                Text(status).font(.caption).foregroundStyle(Color.appTextSecondary)
                if model.showsDetails {
                    Text(details).font(.caption2.monospacedDigit()).foregroundStyle(Color.appTextSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var status: String {
        let count = model.notes(for: pilot).count
        return "r\(pilot.revision) · \(pilot.variant.label)" + (count == 0 ? "" : count == 1 ? " · 1 note" : " · \(count) notes")
    }

    private var details: String {
        let frame = SpeciesIllustrationView.Presentation.rowSize(height)
        return "Frame \(Int(frame.width)) × \(Int(frame.height)) pt, row content \(Int(contentHeight)) pt\n" + PilotDetails.drawn(model.shown(pilot, on: .list))
    }
}

/// The presentation controls: one line that scrolls sideways if the text is large.
struct PilotControls: View {
    @Bindable var model: PilotReviewModel
    /// The row picture's height. Nil full screen, where only the background can change.
    var frameHeight: CGFloat?

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AppTheme.Spacing.s) {
                    if frameHeight != nil {
                        menu("Row size", "arrow.up.and.down", "pilotRowSize", $model.presentation.rowSize, PilotPresentation.RowSize.allCases, \.title)
                        menu("Picture", "photo", "pilotRendition", $model.presentation.rendition, PilotPresentation.Rendition.allCases, \.title)
                    }
                    menu("Background", "circle.lefthalf.filled", "pilotBackground", $model.presentation.background, PilotPresentation.Background.allCases, \.title)
                    if frameHeight != nil {
                        Toggle("Details", isOn: $model.showsDetails).toggleStyle(.button).accessibilityIdentifier("pilotDetails")
                        Button("Reset") { model.presentation = PilotPresentation() }
                            .disabled(model.presentation == PilotPresentation())
                            .accessibilityIdentifier("pilotReset")
                    }
                }
                .buttonStyle(.bordered)
                .padding(.horizontal)
            }
            if let frameHeight {
                let size = SpeciesIllustrationView.Presentation.rowSize(frameHeight)
                Text("Picture frame \(Int(size.width)) × \(Int(size.height)) pt. The row around it is taller.")
                    .font(.caption).foregroundStyle(Color.appTextSecondary).padding(.horizontal)
                    .accessibilityIdentifier("pilotFrameSize")
            }
        }
        .padding(.vertical, AppTheme.Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appSurface)
        // Larger than this, the controls would take the room the pictures need.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func menu<Value: Hashable>(_ title: String, _ symbol: String, _ identifier: String, _ value: Binding<Value>, _ all: [Value],
                                       _ name: KeyPath<Value, String>) -> some View {
        Menu {
            Picker(title, selection: value) {
                ForEach(all, id: \.self) { Text($0[keyPath: name]).tag($0) }
            }
        } label: {
            Label("\(title): \(value.wrappedValue[keyPath: name])", systemImage: symbol).font(.subheadline)
        }
        .accessibilityIdentifier(identifier)
    }
}
#endif
