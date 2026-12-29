#if DEBUG
import SwiftUI

/// One candidate at species-page size and in a row, its open issues, and the owner's notes.
/// Swipe or use the arrows for the next.
struct PilotPager: View {
    let pilots: [SpeciesIllustration]
    @State var selection: String
    let model: PilotReviewModel
    let species: (SpeciesIllustration) -> Species?
    let openPage: (Species) -> Void
    private let positions: [String: Int]
    @State private var isInspecting = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .body) private var appHeight: CGFloat = 64

    private var rowHeight: CGFloat { model.presentation.rowSize.points.map { CGFloat($0) } ?? appHeight }
    private var position: Int { positions[selection] ?? 0 }

    init(pilots: [SpeciesIllustration], selection: String, model: PilotReviewModel, species: @escaping (SpeciesIllustration) -> Species?, openPage: @escaping (Species) -> Void) {
        self.pilots = pilots
        _selection = State(initialValue: selection)
        self.model = model
        self.species = species
        self.openPage = openPage
        positions = Dictionary(uniqueKeysWithValues: pilots.enumerated().map { ($1.assetID, $0) })
    }

    var body: some View {
        NavigationStack {
            TabView(selection: $selection) {
                ForEach(pilots, id: \.assetID) { pilot in
                    // Hundreds of pages, but only this one and its neighbours have anything in them.
                    Group { if abs((positions[pilot.assetID] ?? 0) - position) <= 1 { page(pilot) } else { Color.clear } }.tag(pilot.assetID)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .appScreenBackground()
            .safeAreaInset(edge: .top, spacing: 0) { PilotControls(model: model, frameHeight: rowHeight) }
            .navigationTitle("\(position + 1) of \(pilots.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Previous", systemImage: "chevron.left") { move(-1) }.disabled(selection == pilots.first?.assetID)
                    Button("Next", systemImage: "chevron.right") { move(1) }.disabled(selection == pilots.last?.assetID)
                }
            }
        }
        // A half-written note outlives this page, and the app.
        .onDisappear { model.saveDrafts() }
        .onChange(of: scenePhase) { if scenePhase != .active { model.saveDrafts() } }
        .fullScreenCover(isPresented: $isInspecting) {
            PilotInspector(pilots: pilots, selection: $selection, model: model, name: { species($0)?.commonName ?? "Not in the catalogue" })
                .environment(\.pilotPresentation, model.presentation)
        }
    }

    private func page(_ pilot: SpeciesIllustration) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.l) {
                SpeciesIllustrationView(species: pilot.speciesID, presentation: .page)
                    .onLoad { model.record(pilot, $0, $1, on: .preview) }
                Button("Full screen", systemImage: "arrow.up.left.and.arrow.down.right") { isInspecting = true }
                    .buttonStyle(.borderedProminent).accessibilityIdentifier("pilotFullScreen")
                VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
                    Text(species(pilot)?.commonName ?? "Not in the catalogue").font(.title.bold())
                    Text(species(pilot)?.scientificName ?? "").italic().foregroundStyle(Color.appTextSecondary)
                }
                VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
                    Text("In a list").font(.headline)
                    HStack(spacing: AppTheme.Spacing.m) {
                        SpeciesIllustrationView(species: pilot.speciesID, presentation: .row(rowHeight))
                        Text(species(pilot)?.commonName ?? "").font(.headline)
                    }
                }
                PilotNotes(pilot: pilot, model: model)
                if let found = species(pilot) {
                    Button("Open species page") { openPage(found) }
                        .buttonStyle(.bordered).accessibilityIdentifier("pilotOpenSpecies")
                }
                PilotDetails(pilot: pilot, species: species(pilot), model: model, rowHeight: rowHeight)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .padding(.bottom, AppTheme.Spacing.xxl)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func move(_ step: Int) {
        if let next = pilots.neighbour(of: selection, step) { withAnimation { selection = next } }
    }
}

extension [SpeciesIllustration] {
    func neighbour(of assetID: String, _ step: Int) -> String? {
        guard let index = firstIndex(where: { $0.assetID == assetID }), indices.contains(index + step) else { return nil }
        return self[index + step].assetID
    }
}

/// Review status, files and what was last drawn.
struct PilotDetails: View {
    let pilot: SpeciesIllustration
    let species: Species?
    let model: PilotReviewModel
    let rowHeight: CGFloat

    var body: some View {
        DisclosureGroup("Details") {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.m) {
                if let review = pilot.pilot {
                    item("Science", Self.science(review))
                    item("Technical", "\(Self.words(review.technicalQA)): \(review.technicalIssues)")
                    item("Status", "In this Debug build for review. Not approved, and not in Release or Internal.")
                    if let batch = review.batch { item("Batch", "\(review.collection ?? "") \(batch)" + (review.group.map { ", \($0) group" } ?? "")) }
                }
                item("\(pilot.pilot?.title ?? ""), revision \(pilot.revision)", "\(species?.commonName ?? "Not in the catalogue"), \(species?.scientificName ?? "")\n\(pilot.variant.label), \(pilot.view.rawValue) view\nSpecies ID \(pilot.speciesID.uuidString.lowercased())")
                item("Files", "Display \(Self.file(pilot.display))\nThumbnail \(Self.file(pilot.thumbnail))")
                item("Settings", "\(model.presentation.summary)\nRow frame \(Int(SpeciesIllustrationView.Presentation.rowSize(rowHeight).width)) × \(Int(SpeciesIllustrationView.Presentation.rowSize(rowHeight).height)) pt")
                item("Drawn above", Self.drawn(model.shown(pilot, on: .preview)))
                if let list = model.shown(pilot, on: .list) { item("Drawn in the gallery list", Self.drawn(list)) }
                if let full = model.shown(pilot, on: .fullScreen) { item("Drawn full screen", Self.drawn(full)) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, AppTheme.Spacing.s)
        }
        .accessibilityIdentifier("pilotInformation")
    }

    private func item(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xxs) {
            Text(title).font(.headline)
            Text(text).font(.subheadline).foregroundStyle(Color.appTextSecondary).textSelection(.enabled)
        }
    }

    static func words(_ status: String) -> String { status.replacingOccurrences(of: "_", with: " ").lowercased() }

    private static func science(_ review: SpeciesIllustration.Pilot) -> String {
        let status = [words(review.scientificQA), review.severity].compactMap { $0 }.joined(separator: ", ")
        let rest = [review.issue, review.action].compactMap { $0 }.joined(separator: " ")
        return "\(status). \(rest)"
    }

    private static func file(_ file: SpeciesIllustration.File) -> String {
        "\(file.width) × \(file.height) px" + (file.bytes.map { ", \($0 / 1_000) KB" } ?? "")
    }

    /// Asked for, got, and how long it took.
    static func drawn(_ shown: PilotReviewModel.Shown?) -> String {
        guard let shown else { return "Not loaded yet" }
        let asked = "Asked for \(shown.request.rendition.rawValue) px" + (shown.request.exact ? ", no stand-in" : "")
        guard let loaded = shown.state.image else { return "\(asked). Nothing drawn: \(shown.state)" }
        let load = loaded.load, source = load.file == loaded.asset.thumbnail ? "thumbnail" : "display file"
        return "\(asked). Got \(loaded.image.width) × \(loaded.image.height) px from the \(source), r\(loaded.asset.revision)\n"
            + (load.fromMemory ? "From memory" : "From file in \(load.waited.milliseconds.formatted()) ms: reading \(load.reading.milliseconds.formatted()), decoding \(load.decoding.milliseconds.formatted())")
            + ". \((Double(loaded.image.byteCount) / 1_000_000).formatted(.number.precision(.fractionLength(1)))) MB decoded"
    }
}

/// What the owner saw. Each note keeps the settings and exact pictures it was made with.
struct PilotNotes: View {
    let pilot: SpeciesIllustration
    @Bindable var model: PilotReviewModel

    var body: some View {
        // Kept by the model, because this page goes away when it is swiped past.
        let draft = $model[draft: pilot]
        VStack(alignment: .leading, spacing: AppTheme.Spacing.m) {
            Text("Your notes on r\(pilot.revision)").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: AppTheme.Spacing.s)], alignment: .leading, spacing: AppTheme.Spacing.s) {
                ForEach(PilotObservation.offered, id: \.self) { observation in
                    let isChosen = draft.wrappedValue.observations.contains(observation)
                    Button { draft.wrappedValue.observations.toggle(observation) } label: {
                        Label(observation.title, systemImage: isChosen ? "checkmark.circle.fill" : "circle")
                            .font(.subheadline).frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityAddTraits(isChosen ? .isSelected : [])
                    .accessibilityIdentifier("pilotObservation_\(observation.rawValue)")
                }
            }
            TextField("Anything else (optional)", text: draft.note, axis: .vertical)
                .lineLimit(1...5).textFieldStyle(.roundedBorder).accessibilityIdentifier("pilotNoteText")
            Button("Save note") { model.addDraft(for: pilot) }
                .buttonStyle(.borderedProminent)
                .disabled(draft.wrappedValue.isEmpty)
                .accessibilityIdentifier("pilotSaveNote")
            Text("Saved with the settings now chosen. A good note is not an approval.").font(.footnote).foregroundStyle(Color.appTextSecondary)
            if let problem = model.problem { Text(problem).foregroundStyle(Color.appError) }
            ForEach(model.notes(for: pilot)) { saved($0) }
            let earlier = model.earlierNotes(for: pilot)
            if !earlier.isEmpty {
                Text("On earlier revisions, not carried over").font(.subheadline.weight(.semibold))
                ForEach(earlier) { saved($0) }
            }
        }
    }

    private func saved(_ note: PilotReviewNote) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.xxs) {
                Text("r\(note.subject.revision): " + (note.observations.map(\.title) + (note.note.isEmpty ? [] : [note.note])).joined(separator: ", ")).font(.subheadline)
                Text("\(note.createdAt.formatted(date: .abbreviated, time: .shortened)). \(note.presentation.summary)")
                    .font(.caption).foregroundStyle(Color.appTextSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("pilotSavedNote")
            Spacer(minLength: AppTheme.Spacing.s)
            Button("Delete note", systemImage: "trash", role: .destructive) { model.delete(note) }.labelStyle(.iconOnly)
        }
    }
}
#endif
