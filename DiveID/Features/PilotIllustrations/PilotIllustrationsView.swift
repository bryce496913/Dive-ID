#if DEBUG
import SwiftUI

/// Debug only: whether the app shows the pilot candidates. On unless switched off here, or
/// for one run with the launch argument `-pilotIllustrations NO`.
enum PilotIllustrations {
    static let settingKey = "pilotIllustrations"
    static var isEnabled: Bool { UserDefaults.standard.object(forKey: settingKey) == nil || UserDefaults.standard.bool(forKey: settingKey) }
}

/// Debug only: every unapproved illustration in the reviewers' order, drawn by the same view
/// and store as the rest of the app, with filters, notes and an export. It changes no review
/// record, and its settings reach no other screen.
struct PilotIllustrationsView: View {
    let router: AppRouter
    @State private var guide: FieldGuideViewModel
    @State private var model = PilotReviewModel()
    @State private var gallery: IllustrationGallery?
    @State private var overview: GalleryOverview?
    @State private var filter = GalleryFilter()
    @State private var opened: OpenedPilot?
    @State private var exportFiles: [URL]?
    @AppStorage(PilotIllustrations.settingKey) private var isEnabled = true
    @Environment(\.speciesIllustrations) private var illustrations
    @ScaledMetric(relativeTo: .body) private var appHeight: CGFloat = 64

    init(catalog: any MarineSpeciesCatalogRepository, router: AppRouter) {
        self.router = router
        _guide = State(initialValue: FieldGuideViewModel(catalog: catalog))
    }

    /// The list as it was when a row was opened, so a note that changes what the filter finds
    /// doesn't move the pages under the owner's finger.
    private struct OpenedPilot: Identifiable { let id: String; let pages: [SpeciesIllustration] }

    private var rowHeight: CGFloat { model.presentation.rowSize.points.map { CGFloat($0) } ?? appHeight }

    var body: some View {
        List {
            if let gallery {
                let shown = gallery.illustrations(filter, notes: model.notes)
                if let overview { GalleryOverviewSection(overview: overview) }
                filters(gallery, shown: shown.count)
                if filter.scope == .withoutIllustration { withoutIllustration(gallery) } else { list(shown, in: gallery) }
                review(gallery.illustrations, shown: shown, in: gallery)
            }
            Section("This build") {
                Text(AppCopy.pilotIllustrationNotice).font(.subheadline)
                Toggle("Show unapproved illustrations in the app", isOn: $isEnabled).accessibilityIdentifier("pilotToggle")
                Text("Takes effect the next time the app opens.").font(.footnote).foregroundStyle(Color.appTextSecondary)
            }
            .listRowBackground(Color.appSurface)
        }
        .scrollContentBackground(.hidden)
        .appScreenBackground()
        .environment(\.pilotPresentation, model.presentation)
        .safeAreaInset(edge: .top, spacing: 0) {
            if gallery?.illustrations.isEmpty == false { PilotControls(model: model, frameHeight: rowHeight) }
        }
        .navigationTitle("Illustration Review")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $filter.text, prompt: "Name, number or species ID")
        .autocorrectionDisabled()
        .task {
            model.open()
            await guide.load()
            let contents = IllustrationGallery(illustrations: await illustrations.store.pilots(), species: guide.catalogue?.entries.map(\.species) ?? [])
            overview = contents.overview(diagnostics: await illustrations.store.diagnostics)
            gallery = contents
        }
        // An export made before a change would be out of date.
        .onChange(of: model.notes) { exportFiles = nil }
        .onChange(of: model.presentation) { exportFiles = nil }
        .onChange(of: model.loadCheck) {
            exportFiles = nil
            Task { overview = gallery?.overview(diagnostics: await illustrations.store.diagnostics) }
        }
        .sheet(item: $opened) { opened in
            PilotPager(pilots: opened.pages, selection: opened.id, model: model, species: { gallery?.species($0) }) { species in
                self.opened = nil
                router.navigate(to: .speciesDetail(species, nil))
            }
            .environment(\.pilotPresentation, model.presentation)
        }
    }

    private func filters(_ gallery: IllustrationGallery, shown: Int) -> some View {
        Section {
            Picker("Show", selection: $filter.scope) { ForEach(GalleryFilter.Scope.allCases, id: \.self) { Text($0.title).tag($0) } }
                .accessibilityIdentifier("galleryScope")
            if filter.scope != .withoutIllustration {
                Picker("Batch", selection: $filter.batch) {
                    Text("Every batch").tag(String?.none)
                    ForEach(gallery.batches, id: \.self) { Text($0).tag(String?.some($0)) }
                }
                .accessibilityIdentifier("galleryBatch")
                Picker("Group", selection: $filter.group) {
                    Text("Every group").tag(String?.none)
                    ForEach(gallery.groups, id: \.self) { Text($0).tag(String?.some($0)) }
                }
                .accessibilityIdentifier("galleryGroup")
                if filter != GalleryFilter() {
                    HStack {
                        Text("\(shown) of \(gallery.illustrations.count)").foregroundStyle(Color.appTextSecondary).accessibilityIdentifier("galleryCount")
                        Spacer()
                        Button("Clear filters") { filter = GalleryFilter() }.accessibilityIdentifier("galleryClear")
                    }
                }
            }
        }
        .pickerStyle(.menu)
        .listRowBackground(Color.appSurface)
    }

    private func list(_ shown: [SpeciesIllustration], in gallery: IllustrationGallery) -> some View {
        Section("\(shown.count) illustrations") {
            if gallery.illustrations.isEmpty { Text(isEnabled ? "No unapproved illustrations are in this build." : "Unapproved illustrations are switched off.") }
            else if shown.isEmpty { Text("Nothing matches.") }
            ForEach(shown, id: \.assetID) { pilot in
                Button { opened = OpenedPilot(id: pilot.assetID, pages: shown) } label: {
                    PilotRow(pilot: pilot, species: gallery.species(pilot), height: rowHeight, model: model)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pilot_\(pilot.pilot?.number ?? "")")
            }
        }
        // "App screen" means the app's own background, so the row's card steps aside.
        .listRowBackground(model.presentation.background == .screen ? Color.clear : Color.appSurface)
    }

    private func withoutIllustration(_ gallery: IllustrationGallery) -> some View {
        let species = gallery.speciesWithoutIllustration(filter)
        return Section("\(species.count.formatted()) species") {
            ForEach(species) { species in
                Button { router.navigate(to: .speciesDetail(species, nil)) } label: {
                    VStack(alignment: .leading, spacing: AppTheme.Spacing.xxs) {
                        Text(species.commonName).font(.headline)
                        Text(species.scientificName).italic().font(.subheadline).foregroundStyle(Color.appTextSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .listRowBackground(Color.appSurface)
    }

    private func review(_ all: [SpeciesIllustration], shown: [SpeciesIllustration], in gallery: IllustrationGallery) -> some View {
        Section("Review") {
            let noted = Set(model.notes.map(\.subject))
            Text("\(all.count { PilotSubject($0).map(noted.contains) ?? false }) of \(all.count) have notes")
                .accessibilityIdentifier("pilotReviewed")
            let unfinished = all.filter { !model[draft: $0].isEmpty }.compactMap(\.pilot?.number)
            if !unfinished.isEmpty {
                Text("Not saved yet, so not in the export: \(unfinished.joined(separator: ", "))").foregroundStyle(Color.appWarning).accessibilityIdentifier("pilotUnfinished")
            }
            if let problem = model.problem { Text(problem).foregroundStyle(Color.appError).accessibilityIdentifier("pilotProblem") }
            // Only what is listed, so one batch can be checked in a moment.
            Button("Load every picture listed (\(shown.count))") { Task { await model.loadAll(shown, from: illustrations.store) } }
                .disabled(model.isLoadingAll || shown.isEmpty).accessibilityIdentifier("pilotLoadAll")
            if let check = model.loadCheck { Text(check).font(.footnote).accessibilityIdentifier("pilotLoadResult") }
            Button("Prepare export") { Task { await prepareExport(gallery) } }.accessibilityIdentifier("pilotExport")
            if let exportFiles {
                ShareLink(items: exportFiles) { Label("Share review", systemImage: "square.and.arrow.up") }.accessibilityIdentifier("pilotShare")
            }
            Text("A JSON file, a readable summary and a spreadsheet of your notes, with this phone's model, iOS version and loading times. No photos, dives or sightings. Nothing is sent unless you share it.")
                .font(.footnote).foregroundStyle(Color.appTextSecondary)
        }
        .listRowBackground(Color.appSurface)
    }

    private func prepareExport(_ gallery: IllustrationGallery) async {
        var names: [UUID: (common: String, scientific: String)] = [:]
        for pilot in gallery.illustrations { if let found = gallery.species(pilot) { names[pilot.speciesID] = (found.commonName, found.scientificName) } }
        exportFiles = await model.export(gallery.illustrations, names: names, from: illustrations.store)
    }
}

/// How far the illustrations have got, in this build.
private struct GalleryOverviewSection: View {
    let overview: GalleryOverview

    var body: some View {
        Section {
            DisclosureGroup("\(overview.illustrated.formatted()) of \(overview.catalogueSpecies.formatted()) species illustrated (\(overview.coverage.formatted(.percent.precision(.fractionLength(1)))))") {
                LabeledContent("New candidates", value: overview.new.formatted())
                LabeledContent("Pilots", value: overview.pilots.formatted())
                LabeledContent("Without an illustration", value: overview.without.formatted())
                LabeledContent("Could not be used", value: overview.failures.formatted())
                LabeledContent("Picture files in this build", value: Int64(overview.bytes).formatted(.byteCount(style: .file)))
            }
            .accessibilityIdentifier("galleryOverview")
        }
        .listRowBackground(Color.appSurface)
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
        return "r\(pilot.revision) · \(pilot.variant.label)" + (pilot.pilot?.group.map { " · \($0)" } ?? "") + (count == 0 ? "" : count == 1 ? " · 1 note" : " · \(count) notes")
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
