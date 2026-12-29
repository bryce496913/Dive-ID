import SwiftUI

struct SpeciesDetailView: View {
    @State var viewModel: SpeciesDetailViewModel
    /// Set only when the page was reached from a search's results.
    @State var feedback: FeedbackPromptViewModel? = nil
    @State private var showsAppearance = true
    @State private var showsHabitat = false
    @State private var showsTaxonomy = false
    @State private var confirmingRemoval = false
    @State private var showsAddToDive = false
    @State private var choosingDive = false
    @State private var creatingDive = false
    @State private var sightingEditor: SightingEditorViewModel?
    /// Called after a sighting edit is saved, so the Dive Log and dive pages refresh.
    var onSightingChanged: (() async -> Void)? = nil
    @Environment(\.speciesIllustrations) private var illustrations

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.xl) {
                hero
                // From a search this saves the match; from the field guide, the species alone.
                PrimaryActionButton(title: viewModel.isSaved ? "Remove from Saved Identifications" : "Save Identification") {
                    Task {
                        if await viewModel.removalLosesDetails() { confirmingRemoval = true } else { await viewModel.toggleSaved() }
                    }
                }
                .accessibilityIdentifier("toggleSaved")
                .confirmationDialog("Remove this saved identification?", isPresented: $confirmingRemoval, titleVisibility: .visible) {
                    Button("Remove \(viewModel.species.commonName)", role: .destructive) { Task { await viewModel.toggleSaved() } }
                        .accessibilityIdentifier("confirmRemoveSaved")
                } message: {
                    Text("Your notes, depth and dive for this sighting are deleted from this device.")
                }
                .disabled(viewModel.isUpdatingSavedState)
                .sensoryFeedback(.success, trigger: viewModel.isSaved) { _, isSaved in isSaved }
                // A field-guide species can be logged on many dives: each tap is a new sighting
                // with its own time, and Remove above only removes the species' bookmark.
                if viewModel.canLogAnotherSighting && viewModel.isSaved {
                    Button { Task { await viewModel.logAnotherSighting() } } label: {
                        Label("Log Another Sighting", systemImage: "plus.circle").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isUpdatingSavedState)
                    .accessibilityHint("Adds a new sighting of this species, for example on another dive.")
                    .accessibilityIdentifier("logAnotherSighting")
                }
                if let error = viewModel.errorMessage {
                    VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
                        Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.appError)
                        Button(AppCopy.tryAgain) { Task { await viewModel.retry() } }
                            .disabled(viewModel.isUpdatingSavedState)
                    }
                }
                if viewModel.canEditSighting, let sighting = viewModel.sighting {
                    sightingCard(sighting)
                }
                // What a diver needs to judge the match comes first: why it matched, what is
                // missing, and how to tell it apart from look-alikes.
                matchEvidence
                if let feedback, feedback.isAvailable {
                    FeedbackThisIsWhatISawButton(model: feedback, species: viewModel.species)
                }
                if !viewModel.species.similarSpecies.isEmpty {
                    DetailCard { similarSpecies }
                }
                DetailCard { DetailSection(title: "Identification summary", text: viewModel.species.summary) }
                appearance
                habitat
                if let taxonomy = viewModel.species.taxonomy {
                    DetailGroup(title: "Taxonomy", isExpanded: $showsTaxonomy) {
                        DetailSection(title: "Classification", text: Self.taxonomyText(taxonomy))
                    }
                }
                // Source attribution stays expanded: the source licence asks for it on each record.
                DetailCard {
                    if !viewModel.species.dataSources.isEmpty { SourceSection(sources: viewModel.species.dataSources) }
                    if let review = viewModel.species.review {
                        DetailSection(title: "Record review status", text: AppCopy.recordReviewStatus(review))
                    }
                    DetailSection(title: "Accuracy", text: AppCopy.accuracyDisclaimer)
                }
            }
            .padding()
        }
        .appScreenBackground()
        // "Add to dive" after a new save. Skip is one tap; tapping outside also skips.
        .onChange(of: viewModel.addToDiveOffer) { _, offer in showsAddToDive = offer != nil && !choosingDive && !creatingDive }
        .confirmationDialog("Add to a dive?", isPresented: $showsAddToDive, titleVisibility: .visible, presenting: viewModel.addToDiveOffer) { offer in
            if let today = offer.todaysDive {
                Button("Add to Today's Dive" + (today.siteName.map { " (\($0))" } ?? "")) { Task { await viewModel.addToDive(today) } }
                    .accessibilityIdentifier("addToTodaysDive")
            }
            if offer.dives.contains(where: { $0.id != offer.todaysDive?.id }) {
                Button("Choose Another Dive…") { choosingDive = true }.accessibilityIdentifier("chooseDive")
            }
            Button("New Dive…") { creatingDive = true }.accessibilityIdentifier("newDiveForSighting")
            // iOS 26 doesn't show a cancel-role button in an iPhone action sheet (only tapping
            // outside dismisses it), so Skip is a plain button there. Earlier versions would add
            // their own Cancel next to a plain one, so it keeps the cancel role.
            if #available(iOS 26, *) {
                Button("Skip") { viewModel.skipAddToDive() }.accessibilityIdentifier("skipAddToDive")
            } else {
                Button("Skip", role: .cancel) { viewModel.skipAddToDive() }.accessibilityIdentifier("skipAddToDive")
            }
        }
        .sheet(isPresented: $choosingDive, onDismiss: { viewModel.skipAddToDive() }) {
            DivePicker(dives: viewModel.addToDiveOffer?.dives ?? [], regionName: { $0?.rawValue.replacingOccurrences(of: "-", with: " ").capitalized }) { dive in
                Task { await viewModel.addToDive(dive); choosingDive = false }
            }
        }
        .sheet(isPresented: $creatingDive, onDismiss: { viewModel.skipAddToDive() }) {
            DiveFormView(title: "New Dive", form: DiveLogView.newForm(), regions: []) { form in
                await viewModel.createDiveAndAdd(form)
            }
        }
        .sheet(item: $sightingEditor) { editor in
            SightingEditorView(model: editor) { stored in
                await viewModel.sightingEdited(stored)
                await onSightingChanged?()
            }
        }
        .navigationTitle(viewModel.species.commonName)
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.load() }
    }

    /// The diver's own record of this sighting: its dive, depth and notes, with Edit.
    private func sightingCard(_ sighting: SavedIdentification) -> some View {
        DetailCard {
            HStack(alignment: .firstTextBaseline) {
                Text("Your sighting").font(.headline)
                Spacer(minLength: AppTheme.Spacing.s)
                Button("Edit") { sightingEditor = viewModel.makeSightingEditor() }
                    .accessibilityLabel("Edit sighting")
                    .accessibilityHint("Change the dive, depth or notes.")
                    .accessibilityIdentifier("editSighting")
            }
            LabeledContent("Dive", value: Self.diveText(sighting, viewModel.sightingDive))
                .accessibilityIdentifier("sightingDiveValue")
            LabeledContent("Depth", value: sighting.depth.map { "\(DiveForm.format($0.value)) \($0.unit.symbol)" } ?? "Not recorded")
                .accessibilityIdentifier("sightingDepthValue")
            VStack(alignment: .leading, spacing: AppTheme.Spacing.xxs) {
                Text("Notes").font(.subheadline).foregroundStyle(Color.appTextSecondary)
                Text(sighting.notes ?? "None")
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("sightingNotesValue")
        }
    }

    static func diveText(_ sighting: SavedIdentification, _ dive: Dive?) -> String {
        if let dive { return SightingEditorView.label(dive) }
        return sighting.diveID == nil ? "No dive" : "On a dive (details unavailable)"
    }

    /// The illustration, when there is one, then the name: never set over the animal. Without
    /// one the page starts with the name.
    private var hero: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.l) {
            SpeciesIllustrationView(species: viewModel.species.id, presentation: .page)
            VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
                if let match = viewModel.match {
                    MatchStrengthBadge(strength: match.matchStrength)
                }
                Text(viewModel.species.commonName).font(.largeTitle.bold())
                Text(viewModel.species.scientificName).font(.title3).italic().foregroundStyle(Color.appTextSecondary)
                if let match = viewModel.match, match.taxonomicResolution != .species {
                    Text("Taxonomic level: \(match.taxonomicResolution.rawValue.capitalized)").font(.caption).foregroundStyle(Color.appTextSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Each comparison in words, beside the other species' illustration when it has one.
    private var similarSpecies: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
            Text("Similar species").font(.headline)
            ForEach(viewModel.species.similarSpecies, id: \.self) { comparison in
                HStack(spacing: AppTheme.Spacing.m) {
                    if illustrations.primaries[comparison.speciesID] != nil {
                        SpeciesIllustrationView(species: comparison.speciesID, presentation: .row(64))
                    }
                    Text(comparison.distinguishingText).foregroundStyle(Color.appTextSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var matchEvidence: some View {
        if let recognizer = viewModel.match?.photoRecognizer {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
                if recognizer.isPlaceholder {
                    Label(AppCopy.savedPlaceholderWarning, systemImage: "exclamationmark.triangle.fill")
                        .labelStyle(CompactLabelStyle())
                        .font(.footnote.bold()).foregroundStyle(Color.appWarning)
                        .accessibilityIdentifier("placeholderPhotoResult")
                }
                Text(AppCopy.savedPhotoSource(recognizer)).font(.footnote).foregroundStyle(Color.appTextSecondary)
            }
        }
        if let match = viewModel.match, !match.explanation.isEmpty || !match.cautions.isEmpty || !match.observationDescription.isEmpty || match.refinement != nil {
            DetailCard {
                if let evidence = match.evidence, !evidence.matched.isEmpty {
                    DetailSection(title: "What matched", text: evidence.matched.map(\.sentenceCased).joined(separator: " • "))
                    if !evidence.conflicts.isEmpty { DetailSection(title: "What didn’t fit", text: evidence.conflicts.map(\.sentenceCased).joined(separator: " • ")) }
                    if !evidence.unrecorded.isEmpty { DetailSection(title: "Not in this species’ record", text: evidence.unrecorded.map(\.sentenceCased).joined(separator: " • ")) }
                    if let uncertainty = evidence.uncertainty { DetailSection(title: "Possible uncertainty", text: uncertainty) }
                } else if !match.explanation.isEmpty { DetailSection(title: "Why it matched", text: match.explanation) }
                if !match.cautions.isEmpty { DetailSection(title: "Cautions and missing evidence", text: match.cautions.joined(separator: " • ")) }
                if !match.observationDescription.isEmpty { DetailSection(title: "Original observation", text: match.observationDescription) }
                if let chosen = match.refinement?.visual?.summaryLines, !chosen.isEmpty { DetailSection(title: AppCopy.visualChosen, text: chosen.joined(separator: " • ")) }
                if let added = match.refinement?.summaryLines, !added.isEmpty {
                    DetailSection(title: "Details added after the search", text: added.joined(separator: " • "))
                }
            }
        }
    }

    private var appearance: some View {
        let species = viewModel.species
        return DetailGroup(title: "Appearance", isExpanded: $showsAppearance) {
            DetailSection(title: "Visual characteristics", text: species.visualCharacteristics.joined(separator: " • "))
            if let measurements = species.measurements { DetailSection(title: "Size / measurements", text: Self.measurementsText(measurements)) }
            if let tailShape = species.tailShape, !tailShape.isEmpty { DetailSection(title: "Tail shape", text: tailShape) }
            if !species.mouthAndHeadShape.isEmpty { DetailSection(title: "Head and mouth clues", text: species.mouthAndHeadShape.joined(separator: " • ")) }
            if !species.finAndSpineClues.isEmpty { DetailSection(title: "Fin and spine clues", text: species.finAndSpineClues.joined(separator: " • ")) }
            if !species.appearanceVariants.isEmpty { DetailSection(title: "Life-stage differences", text: species.appearanceVariants.map { $0.description }.joined(separator: " • ")) }
        }
    }

    private var habitat: some View {
        let species = viewModel.species
        return DetailGroup(title: "Habitat and range", isExpanded: $showsHabitat) {
            DetailSection(title: "Typical habitat", text: species.habitat)
            DetailSection(title: "General geographic range", text: species.geographicRange)
            if let occurrence = species.regionalOccurrence { DetailSection(title: "Regional occurrence", text: occurrence.capitalized) }
            if let pack = species.packContext { DetailSection(title: "Dive region", text: pack.displayName) }
        }
    }

    static func taxonomyText(_ taxonomy: SpeciesTaxonomy) -> String {
        [("Accepted name", Optional(taxonomy.acceptedScientificName)), ("Class", taxonomy.taxonomicClass), ("Order", taxonomy.order), ("Family", taxonomy.family), ("Genus", taxonomy.genus)]
            .compactMap { label, value in value.map { "\(label): \($0)" } }.joined(separator: " • ")
    }

    static func measurementsText(_ measurements: SpeciesMeasurements) -> String {
        var parts: [String] = []
        if let minimum = measurements.typicalObservedMinimumCentimeters, let maximum = measurements.typicalObservedMaximumCentimeters { parts.append("Typically \(minimum.formatted())–\(maximum.formatted()) cm") }
        else if let minimum = measurements.typicalObservedMinimumCentimeters { parts.append("Typically from \(minimum.formatted()) cm") }
        else if let maximum = measurements.typicalObservedMaximumCentimeters { parts.append("Typically up to \(maximum.formatted()) cm") }
        if let maximum = measurements.maximumRecordedCentimeters { parts.append("Maximum recorded: \(maximum.formatted()) cm") }
        parts.append(measurements.type.rawValue.replacingOccurrences(of: "Length", with: " length").replacingOccurrences(of: "Width", with: " width").capitalized)
        return parts.joined(separator: " • ")
    }
}

/// A surface card holding one or more detail sections.
private struct DetailCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.l) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .appCard()
    }
}

/// A collapsible card for reference detail that most sightings do not need at a glance.
private struct DetailGroup<Content: View>: View {
    let title: String
    @Binding var isExpanded: Bool
    @ViewBuilder let content: Content

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.l) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, AppTheme.Spacing.m)
        } label: {
            Text(title).font(.title3.bold()).foregroundStyle(Color.appTextPrimary)
        }
        .padding()
        .appCard()
    }
}

private struct DetailSection: View {
    let title: String
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
            Text(title).font(.headline)
            Text(text).foregroundStyle(Color.appTextSecondary)
        }
    }
}

/// The source page link and reference that the source licence asks for on each record.
private struct SourceSection: View {
    let sources: [SpeciesDataSourceReference]
    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
            Text("Source").font(.headline)
            ForEach(Array(CatalogueAttribution.sourceLines(for: sources).enumerated()), id: \.offset) { _, line in
                if let url = line.url {
                    Link(line.text, destination: url)
                } else {
                    Text(line.text).foregroundStyle(Color.appTextSecondary)
                }
            }
        }
        .accessibilityIdentifier("speciesSources")
    }
}
