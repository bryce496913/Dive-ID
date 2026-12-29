import SwiftUI

/// One choice: a drawing, its label and a tick when chosen. Selection shows as a tick, a
/// heavier edge and a brighter fill, so it never rests on colour alone.
struct VisualOptionTile: View {
    let label: String
    var detail: String? = nil
    let pictogram: VisualPictogram?
    let isSelected: Bool
    let identifier: String
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var drawingHeight: CGFloat = 40

    /// The drawing moves beside the label at accessibility sizes, where tiles take the full width.
    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(HStackLayout(spacing: AppTheme.Spacing.m)) : AnyLayout(VStackLayout(spacing: AppTheme.Spacing.xs))
    }

    var body: some View {
        Button(action: action) {
            layout {
                if let pictogram {
                    VisualPictogramView(pictogram: pictogram).frame(height: min(drawingHeight, 64)).foregroundStyle(Color.appTextPrimary)
                }
                VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .center, spacing: 2) {
                    Text(label).font(.footnote.weight(isSelected ? .bold : .medium))
                    if let detail { Text(detail).font(.caption2).foregroundStyle(Color.appTextSecondary) }
                }
                .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .center)
                .fixedSize(horizontal: false, vertical: true)
                if dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
            }
            .padding(AppTheme.Spacing.s)
            .frame(maxWidth: .infinity, minHeight: pictogram == nil ? 48 : 88, maxHeight: .infinity)
            .background(Color.appAccent.opacity(isSelected ? 0.42 : 0.12), in: RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                .strokeBorder(isSelected ? Color.appTextPrimary : Color.appAccent.opacity(0.4), lineWidth: isSelected ? 2 : 1))
            .overlay(alignment: .topTrailing) {
                if isSelected { Image(systemName: "checkmark.circle.fill").font(.footnote).foregroundStyle(Color.appTextPrimary).padding(5).accessibilityHidden(true) }
            }
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous))
        }
        .buttonStyle(AppCardButtonStyle())
        .accessibilityLabel(detail.map { "\(label), \($0)" } ?? label)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier(identifier)
    }
}

/// Tiles in as many columns as fit, one at accessibility sizes.
struct VisualTileGrid<Content: View>: View {
    var minimum: CGFloat = 98
    @ViewBuilder let content: () -> Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let column = dynamicTypeSize.isAccessibilitySize ? GridItem(.flexible()) : GridItem(.adaptive(minimum: dynamicTypeSize >= .xxLarge ? minimum * 1.35 : minimum), spacing: AppTheme.Spacing.s, alignment: .top)
        LazyVGrid(columns: [column], spacing: AppTheme.Spacing.s) { content() }
    }
}

/// Labelled swatches. The label is always there, for anyone who can't tell two apart.
struct VisualSwatchGrid: View {
    let selected: [String]
    /// "body", "spots": what the colour is of, for VoiceOver.
    let subject: String
    let identifier: String
    let toggle: (String) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var size: CGFloat = 34

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 130 : dynamicTypeSize >= .xxLarge ? 88 : 66), spacing: AppTheme.Spacing.xs, alignment: .top)], spacing: AppTheme.Spacing.s) {
                ForEach(VisualTraits.colors) { color in swatch(color) }
            }
            if selected.count >= VisualTraits.colorLimit {
                Text("That’s the most colours here. Take one back to choose another.").font(.caption).foregroundStyle(Color.appTextSecondary)
            }
        }
    }

    private func swatch(_ color: VisualColor) -> some View {
        let isSelected = selected.contains(color.key), isFull = selected.count >= VisualTraits.colorLimit && !isSelected
        return Button { toggle(color.key) } label: {
            VStack(spacing: AppTheme.Spacing.xxs) {
                Circle().fill(color.swatch)
                    // A light edge, so black shows on the dark card and dark grey isn't taken for it.
                    .overlay(Circle().strokeBorder(Color.white.opacity(isSelected ? 1 : 0.55), lineWidth: isSelected ? 3 : 1))
                    .overlay { if isSelected { Image(systemName: "checkmark").font(.footnote.weight(.black)).foregroundStyle(color.tick) } }
                    .frame(width: min(size, 56), height: min(size, 56))
                Text(color.label).font(.caption.weight(isSelected ? .bold : .regular)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .contentShape(Rectangle())
            .opacity(isFull ? 0.4 : 1)
        }
        .buttonStyle(AppCardButtonStyle())
        .disabled(isFull)
        .accessibilityLabel("\(color.label), \(subject)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("\(identifier)_\(color.key)")
    }
}

/// A part of the builder that opens and closes, with what is chosen in its heading.
struct VisualTraitSection<Content: View>: View {
    let title: String
    let question: String
    let chosen: [String]
    let isExpanded: Bool
    let identifier: String
    let toggle: () -> Void
    @ViewBuilder let content: () -> Content

    /// Apart from the view, so the compiler never has to work it out together with the modifiers.
    private var spokenState: String {
        let state = isExpanded ? "Open" : "Closed"
        return chosen.isEmpty ? state : "\(state). Chosen: \(chosen.joined(separator: ", "))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.m) {
            Button(action: toggle) {
                HStack(spacing: AppTheme.Spacing.s) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.headline)
                        if !isExpanded, !chosen.isEmpty {
                            Text(chosen.joined(separator: " • ")).font(.footnote).foregroundStyle(Color.appTextSecondary).lineLimit(2).multilineTextAlignment(.leading)
                        }
                    }
                    Spacer(minLength: AppTheme.Spacing.s)
                    if !chosen.isEmpty { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.appAccent) }
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Color.appTextSecondary)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(AppCardButtonStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits([.isHeader, .isButton])
            .accessibilityLabel(title)
            .accessibilityValue(spokenState)
            .accessibilityAction { toggle() }
            .accessibilityIdentifier("visualSection_\(identifier)")
            if isExpanded {
                Text(question).font(.subheadline).foregroundStyle(Color.appTextSecondary).fixedSize(horizontal: false, vertical: true)
                content()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
        .padding(.vertical, AppTheme.Spacing.s)
        .appCard()
    }
}

/// A typed measurement with its units. Blank is fine; a mistake is explained and not used.
struct VisualMeasureField<Unit: Hashable>: View {
    let title: String
    let units: [Unit]
    let symbol: (Unit) -> String
    /// The measurement in use, from the choices.
    let value: (Double, Unit)?
    /// What is wrong with a number, if anything.
    let problem: (Double, Unit) -> String?
    let identifier: String
    let change: (Double, Unit) -> Void
    let clear: () -> Void
    @State var text: String
    @State var unit: Unit
    @FocusState.Binding var isFocused: Bool

    private var number: Double? { DiveForm.number(text) }
    private var isBlank: Bool { text.trimmingCharacters(in: .whitespaces).isEmpty }
    private var error: String? {
        guard !isBlank else { return nil }
        guard let number else { return "\(title) must be a number." }
        return problem(number, unit)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
            HStack(spacing: AppTheme.Spacing.s) {
                TextField("Or type it", text: $text)
                    .keyboardType(.decimalPad)
                    .focused($isFocused)
                    .padding(.horizontal, AppTheme.Spacing.m)
                    .frame(minHeight: 48)
                    .background(Color.appAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous))
                    .accessibilityLabel(title)
                    .accessibilityIdentifier(identifier)
                Picker("Units", selection: $unit) { ForEach(units, id: \.self) { Text(symbol($0)).tag($0) } }
                    .labelsHidden()
                    .frame(minHeight: 48)
                    .accessibilityIdentifier(identifier + "Unit")
            }
            if let error { Text(error).font(.footnote).foregroundStyle(Color.appError).accessibilityIdentifier(identifier + "Error") }
        }
        .onChange(of: text) { send() }
        .onChange(of: unit) { send() }
        // A band chosen instead, or the measurement removed elsewhere, empties the field; a
        // number still being typed doesn't.
        .onChange(of: value?.0) {
            if let value { if number != value.0 { text = DiveForm.format(value.0); unit = value.1 } }
            else if number != nil, error == nil { text = "" }
        }
    }

    private func send() { if let number, error == nil { change(number, unit) } else if value != nil { clear() } }
}
