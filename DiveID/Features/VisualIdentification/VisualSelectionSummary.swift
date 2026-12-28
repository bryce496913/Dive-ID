import SwiftUI

/// Everything chosen so far. Tapping one goes to its section; the cross takes it back.
struct VisualSelectionSummary: View {
    let session: VisualIdentificationSession
    let open: (VisualDescription.Section) -> Void

    private var used: [VisualChoice] { session.visual.choices.filter { !$0.isSetAside } }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
            HStack {
                Text(AppCopy.visualChosen).font(.headline).accessibilityAddTraits(.isHeader)
                Spacer(minLength: AppTheme.Spacing.s)
                if !session.isEmpty {
                    Button("Clear All") { session.clearAll() }.font(.subheadline).frame(minHeight: 44).accessibilityIdentifier("visualClearAll")
                } else if session.canUndoClear {
                    Button("Undo Clear") { session.undoClear() }.font(.subheadline.weight(.semibold)).frame(minHeight: 44).accessibilityIdentifier("visualUndoClear")
                }
            }
            if session.isEmpty {
                Text(AppCopy.visualNothing).font(.footnote).foregroundStyle(Color.appTextSecondary).accessibilityIdentifier("visualNothing")
            }
            chips(used)
            if !session.setAside.isEmpty {
                Label(AppCopy.visualSetAside, systemImage: "info.circle").labelStyle(CompactLabelStyle())
                    .font(.footnote).foregroundStyle(Color.appWarning).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("visualSetAside")
                chips(session.setAside)
            }
            answers
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .appCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("visualSummary")
    }

    private func chips(_ choices: [VisualChoice]) -> some View {
        FlowLayout(spacing: AppTheme.Spacing.s) {
            ForEach(choices) { choice in
                VisualChip(text: choice.text, name: "\(choice.section.title): \(choice.text)", isDimmed: choice.isSetAside, tap: { open(choice.section) }) { session.edit { $0.remove(choice.source) } }
            }
        }
    }

    /// Given on the results page, and still used until the diver takes them back.
    @ViewBuilder private var answers: some View {
        let details = SearchRefinement.Dimension.allCases.compactMap { dimension in session.answers.answers[dimension].map { (dimension, $0) } }
        if !details.isEmpty || !session.answers.guided.isEmpty {
            Text("From your answers").font(.footnote.weight(.semibold)).foregroundStyle(Color.appTextSecondary)
            FlowLayout(spacing: AppTheme.Spacing.s) {
                ForEach(session.answers.guided) { answer in VisualChip(text: answer.summaryLine, name: answer.summaryLine) { session.removeAnswer(answer) } }
                ForEach(details, id: \.0) { dimension, answer in
                    let line = SearchRefinement(answers: [dimension: answer]).detailLines.joined()
                    VisualChip(text: line, name: line) { session.removeDetail(dimension) }
                }
            }
        }
    }
}

private struct VisualChip: View {
    let text: String
    let name: String
    var isDimmed = false
    var tap: (() -> Void)? = nil
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            if let tap {
                Button(action: tap) { label }.accessibilityLabel(name).accessibilityHint("Opens this section to change it.")
            } else { label }
            Button(action: remove) { Image(systemName: "xmark").font(.caption.weight(.bold)).frame(width: 40, height: 44).contentShape(Rectangle()) }
                .accessibilityLabel("Remove \(name)")
        }
        .buttonStyle(AppCardButtonStyle())
        .foregroundStyle(Color.appTextPrimary)
        .background(Color.appAccent.opacity(isDimmed ? 0.08 : 0.24), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.appAccent.opacity(isDimmed ? 0.3 : 0.6), lineWidth: 1))
        .opacity(isDimmed ? 0.75 : 1)
    }

    private var label: some View {
        Text(text).font(.subheadline).multilineTextAlignment(.leading).padding(.leading, AppTheme.Spacing.m).padding(.vertical, AppTheme.Spacing.xs).frame(minHeight: 44)
    }
}

/// On the results: what the search was made of, and the way back to change it.
struct VisualChoicesCard: View {
    let visual: VisualDescription
    let note: String
    let change: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
            HStack {
                Text(AppCopy.visualChosen).font(.subheadline.weight(.semibold))
                Spacer(minLength: AppTheme.Spacing.s)
                Button("Change", action: change).font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    .accessibilityLabel("Change what you chose").accessibilityIdentifier("changeVisual")
            }
            Text(visual.choices.filter { !$0.isSetAside }.map(\.text).joined(separator: " • ")).font(.footnote).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("resultsVisualChoices")
            if !note.isEmpty { Text("Your note: \(note)").font(.footnote).foregroundStyle(Color.appTextSecondary).lineLimit(3) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .appCard()
    }
}
