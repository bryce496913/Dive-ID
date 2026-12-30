import SwiftUI

/// "Build a Visual Description": everything a diver may have noticed on one screen, in any order.
/// The choices are evidence for the same search as a written description.
struct VisualIdentificationView: View {
    let session: VisualIdentificationSession
    let router: AppRouter
    @State private var expanded: Set<VisualDescription.Section> = [.animal, .colors]
    @State private var showsNote = false
    /// Sections showing the less common choices too.
    @State private var showsAll: Set<VisualDescription.Section> = []
    /// Colour parts opened beyond the body.
    @State private var openParts: Set<String> = []
    @State private var openMarkings: Set<String> = []
    @FocusState private var isTyping: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let depthUnit = MeasurementPreference().depthUnit
    private static let summaryID = "visualSummary", noteID = "visualNoteSection"

    private var visual: VisualDescription { session.visual }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: AppTheme.Spacing.m) {
                        // Drawn here so it wraps, as on "Describe What You Saw".
                        Text(AppCopy.visualTitle).font(.largeTitle.bold()).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        Text(AppCopy.visualIntro).font(.subheadline).foregroundStyle(Color.appTextSecondary).fixedSize(horizontal: false, vertical: true)
                        VisualSelectionSummary(session: session) { section in open(section, proxy) }.id(Self.summaryID)
                        ForEach(VisualDescription.Section.allCases, id: \.self) { section in
                            // A turtle or an octopus has no shapes to choose between.
                            if section != .shape || !VisualTraits.offered(.shape, for: visual.animals, without: session.absentAnimals).isEmpty { traitSection(section).id(section) }
                        }
                        noteSection.id(Self.noteID)
                        region
                        if let error = session.errorMessage { Text(error).font(.footnote).foregroundStyle(Color.appError).accessibilityIdentifier("visualError") }
                        Label("Works offline. Your choices stay on this device.", systemImage: "iphone").labelStyle(CompactLabelStyle())
                            .font(.footnote).foregroundStyle(Color.appTextSecondary)
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
            }
            matchesBar
        }
        .toolbar {
            ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
            // Always there and hidden, so adding it never takes the focus away.
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") { isTyping = false }
                    .accessibilityIdentifier("visualKeyboardDone")
                    .opacity(isTyping ? 1 : 0).disabled(!isTyping).accessibilityHidden(!isTyping)
            }
        }
        .appScreenBackground()
        .navigationTitle(AppCopy.visualTitle)
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: visual)
        .onChange(of: session.setAside.count) { old, new in
            if new > old { AccessibilityNotification.Announcement("Some choices don’t suit this animal and aren’t used. They are listed under \(AppCopy.visualChosen).").post() }
        }
        .task(id: router.path) { await session.load() }
    }

    // MARK: Sections

    private func open(_ section: VisualDescription.Section, _ proxy: ScrollViewProxy) {
        expanded.insert(section)
        withAnimation { proxy.scrollTo(section, anchor: .top) }
    }

    private func traitSection(_ section: VisualDescription.Section) -> some View {
        VisualTraitSection(title: section.title, question: section.question, chosen: visual.choices.filter { $0.section == section && !$0.isSetAside }.map(\.text),
                           isExpanded: expanded.contains(section), identifier: section.rawValue) {
            withAnimation(.easeOut(duration: 0.2)) { if expanded.remove(section) == nil { expanded.insert(section) } }
        } content: {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.m) {
                if section.allowsSeveral, section != .colors {
                    Text(section == .animal ? "Choose more than one if it could be either." : "Choose any that you saw.").font(.caption).foregroundStyle(Color.appTextSecondary)
                }
                switch section {
                case .colors: colors
                case .markings: markings
                case .size: grid(section); lengthField
                case .depth: grid(section); depthField
                default: grid(section)
                }
                footer(section)
            }
        }
    }

    private func grid(_ section: VisualDescription.Section) -> some View {
        let options = VisualTraits.offered(section, for: visual.animals, without: session.absentAnimals, showsAll: showsAll.contains(section))
        return VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
            VisualTileGrid {
                ForEach(options) { option in
                    VisualOptionTile(label: option.label, detail: option.detail(in: depthUnit), pictogram: .of(section, option.key), isSelected: isChosen(option.key, section), identifier: "visual_\(section.rawValue)_\(option.key)") {
                        let isNewMarking = section == .markings && !isChosen(option.key, section)
                        session.edit { $0.toggle(option.key, in: section) }
                        // Its colour is worth asking for straight away; the rest stays one tap deeper.
                        if isNewMarking { openMarkings.insert(option.key) }
                    }
                }
            }
            if VisualTraits.hidesMore(section, for: visual.animals, without: session.absentAnimals) {
                let isOpen = showsAll.contains(section)
                Button(isOpen ? "Show Fewer" : "Show More") { if showsAll.remove(section) == nil { showsAll.insert(section) } }
                    .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    .accessibilityLabel(isOpen ? "Show fewer choices for \(section.title.lowercased())" : "Show more choices for \(section.title.lowercased())")
                    .accessibilityIdentifier("visualMore_\(section.rawValue)")
            }
        }
    }

    private func isChosen(_ key: String, _ section: VisualDescription.Section) -> Bool {
        switch section {
        case .animal: visual.animals.contains(key)
        case .shape: visual.shape == key
        case .markings: visual.markings.contains { $0.pattern == key }
        case .features: visual.features.contains(key)
        case .size: visual.size == key
        case .habitat: visual.habitats.contains(key)
        case .behavior: visual.behaviors.contains(key)
        case .depth: visual.depthBand == key
        case .colors: false
        }
    }

    /// "Not sure" and "Clear", the same in every section.
    private func footer(_ section: VisualDescription.Section) -> some View {
        HStack(spacing: AppTheme.Spacing.m) {
            let isUnsure = visual.unsure.contains(section)
            Button { session.edit { $0.toggleUnsure(section) } } label: {
                Label(AppCopy.notSure, systemImage: isUnsure ? "checkmark.circle.fill" : "questionmark.circle").labelStyle(CompactLabelStyle()).frame(minHeight: 36)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Not sure about \(section.title.lowercased())")
            .accessibilityHint("Rules nothing out, and you won’t be asked about it.")
            .accessibilityAddTraits(isUnsure ? [.isSelected] : [])
            .accessibilityIdentifier("visualUnsure_\(section.rawValue)")
            Spacer(minLength: 0)
            if visual.hasChoice(section) {
                Button("Clear") { session.edit { $0.clear(section) } }
                    .frame(minHeight: 44)
                    .accessibilityLabel("Clear \(section.title.lowercased())")
                    .accessibilityIdentifier("visualClear_\(section.rawValue)")
            }
        }
        .font(.subheadline)
    }

    // MARK: Colours

    private var colors: some View {
        let parts = VisualTraits.parts.filter { $0.suits(visual.animals) }
        return VStack(alignment: .leading, spacing: AppTheme.Spacing.l) {
            ForEach(parts) { part in
                if part.key == "body" || openParts.contains(part.key) || visual.colors[part.key] != nil {
                    VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
                        Text(part.key == "body" ? "Main colour or colours" : part.label).font(.subheadline.weight(.semibold)).accessibilityAddTraits(.isHeader)
                        VisualSwatchGrid(selected: visual.colors[part.key]?.colors ?? [], subject: part.label.lowercased(), identifier: "visualColor_\(part.key)") { key in
                            session.edit { $0.toggleColor(key, part: part.key) }
                        }
                        if let value = visual.colors[part.key], value.colors.count > 1 { eitherPicker(part, value) }
                    }
                }
            }
            let closed = parts.filter { $0.key != "body" && !openParts.contains($0.key) && visual.colors[$0.key] == nil }
            if !closed.isEmpty {
                VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
                    Text("Was a part another colour?").font(.subheadline)
                    FlowLayout(spacing: AppTheme.Spacing.s) {
                        ForEach(closed) { part in
                            Button { withAnimation { _ = openParts.insert(part.key) } } label: { Label(part.label, systemImage: "plus").labelStyle(CompactLabelStyle()).frame(minHeight: 32) }
                                .buttonStyle(.bordered)
                                .accessibilityLabel("Add a colour for \(part.label.lowercased())")
                                .accessibilityIdentifier("visualPart_\(part.key)")
                        }
                    }
                }
            }
        }
    }

    /// Two colours are both there, unless the diver says it was one they can't settle on.
    private func eitherPicker(_ part: VisualPart, _ value: VisualDescription.PartColors) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
            Picker("Several colours", selection: Binding(get: { value.isEither }, set: { isEither in session.edit { $0.setEither(isEither, part: part.key) } })) {
                Text(value.colors.count > 2 ? "It had all of them" : "It had both").tag(false)
                Text("One, not sure which").tag(true)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("visualEither_\(part.key)")
            Text(VisualTraits.names(value.colors, either: value.isEither)).font(.footnote).foregroundStyle(Color.appTextSecondary)
        }
    }

    // MARK: Markings

    private var markings: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.m) {
            grid(.markings)
            VisualOptionTile(label: VisualTraits.plainLabel, pictogram: nil, isSelected: visual.isPlain, identifier: "visual_markings_plain") { session.edit { $0.togglePlain() } }
            if visual.isPlain { Text(AppCopy.visualPlain).font(.caption).foregroundStyle(Color.appTextSecondary) }
            ForEach(visual.markings) { marking in
                if let option = VisualTraits.option(marking.pattern, in: .markings), option.suits(visual.animals) { details(marking, option) }
            }
        }
    }

    private func details(_ marking: VisualDescription.Marking, _ option: VisualOption) -> some View {
        let places = VisualTraits.places.filter { $0.suits(visual.animals) }, counts = VisualTraits.counts(marking.pattern)
        return DisclosureGroup(isExpanded: Binding(get: { openMarkings.contains(marking.pattern) }, set: { if $0 { openMarkings.insert(marking.pattern) } else { openMarkings.remove(marking.pattern) } })) {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.m) {
                Text("Colour, if you noticed").font(.footnote.weight(.semibold))
                VisualSwatchGrid(selected: marking.colors, subject: option.label.lowercased(), identifier: "visualMarkingColor_\(marking.pattern)") { key in
                    session.edit { $0.toggleMarkingColor(key, pattern: marking.pattern) }
                }
                if VisualTraits.hasPlaces(marking.pattern) {
                    chips("Where, if you noticed", places.map { ($0.key, $0.label) }, chosen: marking.place, identifier: "visualMarkingPlace_\(marking.pattern)") { key in
                        session.edit { $0.update(marking.pattern) { $0.place = $0.place == key ? nil : key } }
                    }
                }
                if !counts.isEmpty {
                    chips("How many", counts.map { ($0.key, $0.label) }, chosen: marking.count, identifier: "visualMarkingCount_\(marking.pattern)") { key in
                        session.edit { $0.update(marking.pattern) { $0.count = $0.count == key ? nil : key } }
                    }
                }
            }
            .padding(.top, AppTheme.Spacing.s)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(VisualTraits.text(marking).sentenceCased).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                if VisualTraits.needsColor(marking.pattern), marking.colors.isEmpty { Text(AppCopy.visualNeedsColor).font(.caption).foregroundStyle(Color.appWarning) }
            }
            .frame(minHeight: 44, alignment: .leading)
        }
        .padding(AppTheme.Spacing.m)
        .background(Color.appAccent.opacity(0.08), in: RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous))
        .accessibilityIdentifier("visualMarking_\(marking.pattern)")
    }

    private func chips(_ title: String, _ items: [(String, String)], chosen: String?, identifier: String, toggle: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
            Text(title).font(.footnote.weight(.semibold))
            FlowLayout(spacing: AppTheme.Spacing.s) {
                ForEach(items, id: \.0) { item in
                    let isSelected = chosen == item.0
                    Button { toggle(item.0) } label: {
                        HStack(spacing: AppTheme.Spacing.xxs) {
                            if isSelected { Image(systemName: "checkmark").font(.caption.weight(.bold)) }
                            Text(item.1).font(.subheadline.weight(isSelected ? .bold : .regular))
                        }
                        .padding(.horizontal, AppTheme.Spacing.m)
                        .frame(minHeight: 44)
                        .background(Color.appAccent.opacity(isSelected ? 0.42 : 0.12), in: Capsule())
                        .overlay(Capsule().strokeBorder(isSelected ? Color.appTextPrimary : Color.appAccent.opacity(0.4), lineWidth: isSelected ? 2 : 1))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(AppCardButtonStyle())
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    .accessibilityIdentifier("\(identifier)_\(item.0)")
                }
            }
        }
    }

    // MARK: Measurements

    private var lengthField: some View {
        VisualMeasureField(title: "Length", units: SearchRefinement.LengthUnit.allCases, symbol: \.symbol, value: visual.length.map { ($0.value, $0.unit) },
                           problem: { value, unit in (0.5...2000).contains(unit.centimetres(value)) ? nil : "Length must be between 0.5 cm and 20 m." }, identifier: "visualLength",
                           change: { value, unit in session.edit { $0.setLength(.init(value: value, unit: unit)) } }, clear: { session.edit { $0.setLength(nil) } },
                           text: visual.length.map { DiveForm.format($0.value) } ?? "", unit: visual.length?.unit ?? (depthUnit == .feet ? .feet : .centimetres), isFocused: $isTyping)
    }

    private var depthField: some View {
        VisualMeasureField(title: "Depth", units: DepthUnit.allCases, symbol: \.symbol, value: visual.depth.map { ($0.value, $0.unit) },
                           problem: { value, unit in DiveForm.depthRange(unit).contains(value) ? nil : "Depth must be between \(DiveForm.format(DiveForm.depthRange(unit).lowerBound)) and \(DiveForm.format(DiveForm.depthRange(unit).upperBound)) \(unit.symbol)." }, identifier: "visualDepth",
                           change: { value, unit in session.edit { $0.setDepth(.init(value: value, unit: unit)) } }, clear: { session.edit { $0.setDepth(nil) } },
                           text: visual.depth.map { DiveForm.format($0.value) } ?? "", unit: visual.depth?.unit ?? depthUnit, isFocused: $isTyping)
    }

    // MARK: A written note, and the region

    private var noteSection: some View {
        VisualTraitSection(title: "Note", question: "Anything the choices don’t cover, in your own words.", chosen: session.note.isEmpty ? [] : [session.note], isExpanded: showsNote, identifier: "note") {
            withAnimation(.easeOut(duration: 0.2)) { showsNote.toggle() }
        } content: {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
                TextField("Optional", text: Binding(get: { session.note }, set: { session.setNote($0) }), axis: .vertical)
                    .lineLimit(3...8)
                    .focused($isTyping)
                    .padding(AppTheme.Spacing.m)
                    .background(Color.appAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous))
                    .accessibilityLabel("Note, optional")
                    .accessibilityIdentifier("visualNote")
                if session.isNoteTooLong { Text("Shorten your note to search.").font(.footnote).foregroundStyle(Color.appError) }
            }
        }
    }

    private var region: some View {
        Group {
            if let pack = session.pack {
                HStack(spacing: AppTheme.Spacing.m) {
                    VStack(alignment: .leading, spacing: AppTheme.Spacing.xxs) {
                        Text("Dive region: \(pack.displayName)").font(.headline)
                        Text("\(pack.speciesCount) species available offline").font(.subheadline).foregroundStyle(Color.appTextSecondary)
                    }
                    Spacer(minLength: AppTheme.Spacing.s)
                    Button("Change") { router.navigate(to: .offlineRegions) }.fontWeight(.semibold).frame(minHeight: 44)
                        .accessibilityLabel("Change dive region")
                }
                .padding()
                .appCard()
            } else {
                SelectedPackStatusView(state: session.packState, retry: { Task { await session.load() } }, changeRegion: { router.navigate(to: .offlineRegions) }, chooseRegion: { id in Task { await session.chooseRegion(id) } })
            }
        }
    }

    // MARK: Always in reach

    /// The way to the matches, and the closest names so far. It never says how many fit: the
    /// search shows ten at most, and a count of them would look like an answer.
    private var matchesBar: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.s) {
            Text(AppCopy.visualPreview(session.preview))
                .font(.footnote).foregroundStyle(Color.appTextSecondary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 1 : 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("visualPreview")
            PrimaryActionButton(title: AppCopy.visualSearch, isLoading: session.isCreatingSession, disabled: !session.canSearch) {
                isTyping = false
                Task {
#if DEBUG || DIVEID_INTERNAL
                    if let pack = session.pack { InternalSearchDiagnostics.shared.querySubmitted(packID: pack.id) }
#endif
                    await router.waitForSessionUpdates()
                    if let id = await session.submit() {
                        router.navigate(to: .identificationResults(sessionID: id), from: .visualIdentification)
                    } else {
#if DEBUG || DIVEID_INTERNAL
                        InternalSearchDiagnostics.shared.queryFinished(.failed)
#endif
                    }
                }
            }
            .accessibilityIdentifier("visualSearch")
        }
        .padding(.horizontal)
        .padding(.vertical, AppTheme.Spacing.s)
    }
}
