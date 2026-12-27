import SwiftUI

/// "Help narrow it down": one optional question at a time, directly above the matches it
/// updates. The matches stay on screen and usable throughout.
struct GuidedQuestionCard: View {
    let viewModel: IdentificationResultsViewModel
    let session: GuidedIdentificationSession
    @State private var showsAnswers = false
    /// The question that has been on screen long enough to be read.
    @State private var settledQuestion: String?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let depthUnit = MeasurementPreference().depthUnit

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.m) {
            if let question = session.displayedQuestion {
                header
                questionView(question)
            } else {
                stopped
            }
            if let error = viewModel.guidedError {
                Label(error, systemImage: "exclamationmark.triangle").labelStyle(CompactLabelStyle())
                    .font(.footnote).foregroundStyle(Color.appWarning)
                    .accessibilityIdentifier("guidedError")
            }
            if let note = session.changeNote {
                Text(note).font(.footnote).foregroundStyle(Color.appTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("guidedChange")
            }
            if !session.answers.isEmpty || !session.correctable.isEmpty { review }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .appCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("guidedCard")
        .onChange(of: session.steps.count) { announce() }
    }

    /// The card stays at the same place while the matches below it change, so VoiceOver says so.
    private func announce() {
        let first = session.current.matches.first.map { "First match: \($0.species.commonName)." } ?? "No matches yet."
        AccessibilityNotification.Announcement("Matches updated. \(first)").post()
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppTheme.Spacing.s) {
            Label(AppCopy.guidedTitle, systemImage: "questionmark.circle").labelStyle(CompactLabelStyle())
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
            Spacer(minLength: AppTheme.Spacing.s)
            if session.isUpdating { ProgressView().controlSize(.small).accessibilityLabel("Updating matches") }
            Button(session.isChanging ? "Cancel" : "Skip") {
                if session.isChanging { viewModel.stopChangingAnswer() } else { viewModel.dismissQuestions() }
            }
            .font(.subheadline)
            .frame(minHeight: 44)
            .disabled(session.isUpdating)
            .accessibilityHint(session.isChanging ? "Keeps the answer as it was." : "Puts the questions away. Your matches stay.")
            .accessibilityIdentifier("guidedSkip")
        }
    }

    // MARK: The question

    private func questionView(_ question: RefinementQuestion) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.m) {
            Text(question.prompt)
                .font(.title3.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("guidedQuestion")
            VStack(spacing: AppTheme.Spacing.s) {
                ForEach(rows(of: question), id: \.first?.key) { row in
                    HStack(alignment: .top, spacing: AppTheme.Spacing.s) {
                        ForEach(row) { answerButton($0, question) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button(AppCopy.notSure) { viewModel.answer(.notSure, to: question.topic) }
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityHint("Leaves the matches as they are.")
                .accessibilityIdentifier("guidedNotSure")
        }
        // A tap while the matches update would answer a question that is about to change, and
        // the second tap of a double tap would answer the one that has just appeared.
        .disabled(session.isUpdating || settledQuestion != question.id)
        .task(id: question.id) {
            try? await Task.sleep(for: .milliseconds(350))
            if !Task.isCancelled { settledQuestion = question.id }
        }
        .id(question.id)
    }

    private struct Answer: Identifiable {
        let key: String, label: String, detail: String?, response: RefinementAnswer
        var id: String { key }
    }

    /// Two to a row, or one when the text is large or the labels are long.
    private func rows(of question: RefinementQuestion) -> [[Answer]] {
        var answers = question.choices.map { Answer(key: $0.key, label: $0.label, detail: $0.detail(in: depthUnit), response: .option($0.key)) }
        if question.offersSomethingElse { answers.append(Answer(key: "somethingElse", label: AppCopy.somethingElse, detail: nil, response: .somethingElse)) }
        let width = dynamicTypeSize >= .xxLarge || answers.contains { $0.label.count > 26 } ? 1 : 2
        return stride(from: 0, to: answers.count, by: width).map { Array(answers[$0..<min($0 + width, answers.count)]) }
    }

    private func answerButton(_ answer: Answer, _ question: RefinementQuestion) -> some View {
        let isChosen = session.isChanging && session.answers.contains { $0.refinementTopic == question.topic && $0.response == answer.response }
        return Button { viewModel.answer(answer.response, to: question.topic) } label: {
            VStack(spacing: AppTheme.Spacing.xxs) {
                Text(answer.label).font(.subheadline.weight(.semibold))
                if let detail = answer.detail { Text(detail).font(.caption).foregroundStyle(Color.appTextSecondary) }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(AppTheme.Spacing.s)
            .frame(maxWidth: .infinity, minHeight: 48, maxHeight: .infinity)
            .background(Color.appAccent.opacity(isChosen ? 0.45 : 0.18), in: RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous).strokeBorder(Color.appAccent.opacity(0.6), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous))
        }
        .buttonStyle(AppCardButtonStyle())
        .accessibilityAddTraits(isChosen ? [.isSelected] : [])
        .accessibilityIdentifier("guided_\(question.topic.rawValue)_\(answer.key)")
    }

    // MARK: Between questions

    @ViewBuilder private var stopped: some View {
        if let stop = session.stop, let message = AppCopy.guidedStop(stop) {
            Text(message).font(.footnote).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("guidedStop")
        }
        if session.canContinue {
            Button { viewModel.resumeQuestions() } label: {
                Label(session.answers.isEmpty ? AppCopy.guidedTitle : "Answer Another Question", systemImage: "questionmark.circle")
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("guidedResume")
        }
    }

    // MARK: What has been said

    private var review: some View {
        DisclosureGroup(isExpanded: $showsAnswers) {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
                ForEach(session.answers) { answer in
                    if let topic = answer.refinementTopic {
                        row(answer.summaryLine, note: session.isSetAside(answer) ? "Not used now" : nil) {
                            Button("Change") { viewModel.changeAnswer(topic) }
                                .accessibilityLabel("Change \(topic.title.lowercased())")
                                .accessibilityIdentifier("guidedChange_\(topic.rawValue)")
                            Button { viewModel.removeAnswer(topic) } label: { Image(systemName: "xmark.circle.fill").frame(minWidth: 32, minHeight: 44) }
                                .accessibilityLabel("Remove \(topic.title.lowercased())")
                                .accessibilityIdentifier("guidedRemove_\(topic.rawValue)")
                        }
                    }
                }
                if !session.answers.isEmpty {
                    Button("Clear answers and show the first matches") { viewModel.clearAnswers() }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("guidedClear")
                }
                if !session.correctable.isEmpty {
                    Text("From your description").font(.footnote.weight(.semibold)).foregroundStyle(Color.appTextSecondary)
                    ForEach(session.correctable, id: \.topic) { item in
                        row("\(item.topic.title): \(item.phrase)", note: nil) {
                            Button("Correct") { viewModel.correctDescription(item.topic) }
                                .accessibilityLabel("Correct \(item.topic.title.lowercased())")
                                .accessibilityIdentifier("guidedCorrect_\(item.topic.rawValue)")
                        }
                    }
                }
            }
            .font(.footnote)
            .disabled(session.isUpdating)
            .padding(.top, AppTheme.Spacing.xs)
        } label: {
            Text(session.answers.isEmpty ? "What I described" : session.answers.count == 1 ? "1 answer" : "\(session.answers.count) answers")
                .font(.footnote.weight(.semibold))
                .frame(minHeight: 32)
        }
        .accessibilityIdentifier("guidedReview")
    }

    /// The buttons go under the text when it is large.
    private func row(_ text: String, note: String?, @ViewBuilder buttons: () -> some View) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.Spacing.xs)) : AnyLayout(HStackLayout(spacing: AppTheme.Spacing.m))
        return layout {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.xxs) {
                Text(text).fixedSize(horizontal: false, vertical: true)
                if let note { Text(note).foregroundStyle(Color.appTextSecondary) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: AppTheme.Spacing.m) { buttons() }.frame(minHeight: 44)
        }
    }
}
