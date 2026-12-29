import SwiftUI

struct IdentificationResultsView: View {
    @State var viewModel: IdentificationResultsViewModel
    let router: AppRouter
    /// "Was this right?" for this search; nil where feedback is unavailable (previews, tests).
    @State var feedback: FeedbackPromptViewModel? = nil
    @State private var refining: RefineRequest?

    /// The "Add details" sheet's inputs, prepared when it opens.
    struct RefineRequest: Identifiable {
        let id = UUID()
        let original: String
        let questions: [SearchRefinement.Dimension]
        let draft: SearchRefinement
    }

    /// A follow-up question is on screen; "Add Details" then moves below the matches.
    private var isAsking: Bool { viewModel.guided?.displayedQuestion != nil }

    @ViewBuilder private var guidedCard: some View {
        if viewModel.canRefine, let guided = viewModel.guided, guided.hasSomethingToShow {
            GuidedQuestionCard(viewModel: viewModel, session: guided)
        }
    }

    /// What was chosen in the builder, and the way back to it.
    @ViewBuilder private var visualChoices: some View {
        if let visual = viewModel.visualChoices {
            VisualChoicesCard(visual: visual, note: viewModel.writtenDescription) { editVisually() }
        }
    }

    private func editVisually() { router.editVisualDescription(note: viewModel.writtenDescription, refinement: viewModel.currentRefinement) }

    /// A written search can go on in the builder, and an empty result always leads somewhere.
    @ViewBuilder private var otherWays: some View {
        if viewModel.canRefine {
            if viewModel.visualChoices == nil {
                Button(AppCopy.visualFromResults, systemImage: "swatchpalette") { editVisually() }
                    .buttonStyle(.bordered).accessibilityIdentifier("buildVisually")
            }
            if case .empty = viewModel.state {
                Button("Browse the Field Guide", systemImage: "book.closed") { router.navigate(to: .fieldGuide) }
                    .buttonStyle(.bordered).accessibilityIdentifier("resultsFieldGuide")
            }
        }
    }

    @ViewBuilder private var addedDetails: some View {
        let details = viewModel.currentRefinement.detailLines, conflicts = viewModel.assessment?.conflicts.filter { !$0.isSettled } ?? []
        if !details.isEmpty || !conflicts.isEmpty {
            RefinementSummary(lines: details, text: viewModel.refinedText, conflicts: viewModel.assessment == nil ? nil : conflicts).padding().appCard()
        }
    }

    private var hasResults: Bool {
        if case .loaded(_) = viewModel.state { return true }
        return false
    }

    var body: some View {
        Group {
            switch viewModel.state {
            case .idle, .loading:
                LoadingStateView(message: viewModel.loadingMessage).accessibilityIdentifier("resultsLoading")
            case .empty where viewModel.isPhotoAbstention:
                ScrollView {
                    VStack(spacing: AppTheme.Spacing.l) {
                        EmptyStateView(title: AppCopy.noConfidentPhotoMatchTitle, message: AppCopy.noConfidentPhotoMatchMessage, systemImage: "photo")
                        photoFooter
                    }
                    .padding()
                }
                .accessibilityIdentifier("photoNoConfidentMatch")
            case .empty:
                ScrollView {
                    VStack(spacing: AppTheme.Spacing.l) {
                        if let guided = viewModel.guided, guided.displayedQuestion != nil {
                            VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
                                Text(viewModel.emptyTitle).font(.headline)
                                Text("Answer a question or two about what you saw, or add details yourself.").font(.footnote).foregroundStyle(Color.appTextSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            EmptyStateView(title: viewModel.emptyTitle, message: viewModel.emptyMessage, systemImage: "magnifyingglass")
                        }
                        visualChoices
                        guidedCard
                        addedDetails
                        if viewModel.canRefine { refineButton(prominent: true) }
                        otherWays
#if DEBUG || DIVEID_INTERNAL
                        diagnosticsPanel
#endif
                    }
                    .padding()
                }
                .accessibilityIdentifier("resultsEmpty")
#if DEBUG || DIVEID_INTERNAL
                    .onAppear { InternalSearchDiagnostics.shared.queryFinished(.noResults) }
#endif
            case .failed(let message, let retryable):
                ErrorStateView(message: message, retry: retryable ? { Task { await viewModel.retry() } } : nil)
                    .accessibilityIdentifier("resultsFailure")
#if DEBUG || DIVEID_INTERNAL
                    .onAppear { InternalSearchDiagnostics.shared.queryFinished(.failed) }
#endif
            case .loaded(let matches):
                ScrollView {
                    // At most ten results, so a plain stack: every result exists (and keeps its identifier
                    // in the accessibility tree) even when, at large text sizes, it starts below the screen.
                    VStack(alignment: .leading, spacing: AppTheme.Spacing.m) {
                        VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
                            Label(viewModel.resultsSummary, systemImage: "sparkle.magnifyingglass")
                                .labelStyle(CompactLabelStyle())
                                .font(.subheadline.weight(.semibold))
                            if viewModel.packMetadata?.isExperimental == true {
                                Label(AppCopy.draftCatalogueWarning, systemImage: "exclamationmark.triangle.fill")
                                    .labelStyle(CompactLabelStyle())
                                    .font(.footnote.bold()).foregroundStyle(Color.appWarning)
                            }
                            if let photo = viewModel.photoSummary {
                                if photo.isPlaceholder {
                                    Label(AppCopy.placeholderRecognizerWarning, systemImage: "exclamationmark.triangle.fill")
                                        .labelStyle(CompactLabelStyle())
                                        .font(.footnote.bold()).foregroundStyle(Color.appWarning)
                                        .accessibilityIdentifier("photoPlaceholderWarning")
                                }
                                if photo.abstained {
                                    Text(AppCopy.photoResultsFromDescription).font(.footnote.bold())
                                }
                                Text(AppCopy.photoMatchStrengthDisclaimer)
                                    .font(.footnote).foregroundStyle(Color.appTextSecondary)
                            } else {
                                if let summary = viewModel.assessment?.summary {
                                    Text(summary).font(.footnote.bold()).accessibilityIdentifier("resultsOutcome")
                                }
                                Text(AppCopy.matchStrengthDisclaimer)
                                    .font(.footnote).foregroundStyle(Color.appTextSecondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .appCard()
                        visualChoices
                        addedDetails
                        guidedCard
                        if viewModel.canRefine && viewModel.isAmbiguous && !isAsking {
                            VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
                                Text("These matches are close or uncertain. A few more details may narrow them down.")
                                    .font(.footnote)
                                refineButton(prominent: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .appCard()
                        }
                        ForEach(matches) { match in
                            Button { router.navigate(to: .speciesDetail(match.species, match)) } label: {
                                SpeciesResultCard(match: match)
                            }
                            .buttonStyle(AppCardButtonStyle())
                            .accessibilityIdentifier("result_\(match.species.id)")
                        }
                        if viewModel.canRefine && (!viewModel.isAmbiguous || isAsking) { refineButton(prominent: false) }
                        otherWays
                        Text(AppCopy.accuracyDisclaimer)
                            .font(.footnote).foregroundStyle(Color.appTextSecondary).padding(.top)
                        if viewModel.isPhotoSearch { photoFooter }
                        // Below the matches, after the diver has seen them all.
                        // Only the description's own results are recorded, as for "Add Details".
                        if let feedback, feedback.isAvailable, viewModel.guided?.answers.isEmpty ?? true {
                            FeedbackPrompt(model: feedback, matches: matches)
                        }
#if DEBUG || DIVEID_INTERNAL
                        diagnosticsPanel
#endif
                    }
                    .padding()
                }
                // Records the results as displayed; it never changes them.
                .task(id: matches.map(\.id)) { if viewModel.guided?.answers.isEmpty ?? true { feedback?.recordShown(matches, photo: viewModel.photoSummary) } }
#if DEBUG || DIVEID_INTERNAL
                .onAppear { InternalSearchDiagnostics.shared.queryFinished(.results) }
#endif
            }
        }
        .appScreenBackground()
        .sheet(item: $refining) { request in
            RefineSearchSheet(originalDescription: request.original, questions: request.questions, draft: request.draft) { refinement in
                Task {
                    guard let id = await viewModel.startRefinedSearch(refinement) else { return }
                    let used = await viewModel.refinement(of: id) ?? refinement
                    // Left the results meanwhile: the new search isn't opened over another screen.
                    guard router.path.last == .identificationResults(sessionID: viewModel.sessionID) else { return }
                    router.showRefinedResults(id, refinement: used, root: viewModel.rootSessionID,
                                              replacingRefined: viewModel.isRefined ? viewModel.sessionID : nil)
                }
            }
        }
        .navigationTitle("Possible Matches")
        .sensoryFeedback(.success, trigger: hasResults) { _, hasResults in hasResults }
        // A detail push cancels this view task, but the router still owns the flow.
        .task {
            await router.waitForSessionUpdates()
            guard !Task.isCancelled else { return }
            await viewModel.loadIfNeeded()
        }
    }

#if DEBUG || DIVEID_INTERNAL
    @ViewBuilder private var diagnosticsPanel: some View {
        if viewModel.diagnosedDescription != nil { IdentificationDiagnosticsPanel { await viewModel.diagnosticsReport() } }
    }
#endif

    /// Opens "Add details", with the clues this search (or the latest refinement of it) used.
    private func refineButton(prominent: Bool) -> some View {
        Button {
            Task {
                guard let request = viewModel.request, case .description(let original) = request.source else { return }
                var draft = viewModel.isRefined ? viewModel.currentRefinement : (router.latestRefinements[viewModel.rootSessionID] ?? SearchRefinement())
                draft.guided = viewModel.currentRefinement.guided
                draft.visual = viewModel.visualChoices
                refining = RefineRequest(original: original, questions: await viewModel.refinementQuestions(), draft: draft)
            }
        } label: {
            Label(viewModel.isRefined ? "Edit Details" : "Add Details", systemImage: "slider.horizontal.3").frame(maxWidth: prominent ? .infinity : nil)
        }
        .buttonStyle(.bordered)
        .accessibilityHint("Answer optional questions about what you saw to search again. Your description isn't changed.")
        .accessibilityIdentifier("refineResults")
    }

    /// Photo searches: what the recognizer covers, and the way back to describing.
    @ViewBuilder private var photoFooter: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
            if let coverage = viewModel.photoCoverageText {
                Text(coverage).font(.footnote).foregroundStyle(Color.appTextSecondary)
                    .accessibilityIdentifier("photoCoverage")
            }
            Button(AppCopy.describeItInstead, systemImage: "text.bubble") { router.navigate(to: .descriptionSearch) }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("describeInstead")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
