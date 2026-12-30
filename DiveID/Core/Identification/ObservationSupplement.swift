import Foundation

/// An answer or added detail, as the observation it stands for. It goes to the engine beside
/// the description's own observations; the description's text is never changed or extended.
struct SupplementaryObservation: Hashable, Sendable {
    let observation: DiverObservation
    /// Where it came from: a `RefinementTopic` or an "Add Details" question.
    let source: String
}

/// A difference between two things the diver told us, and which one is used.
struct ObservationConflict: Hashable, Codable, Sendable {
    /// "yellow tail", as described.
    let described: String
    /// "black tail", as answered later. This is the one compared.
    let answered: String
    let source: String
    /// The diver meant to correct it. Otherwise the search is kept from being sure.
    let isSettled: Bool
}

extension ParsedDescription {
    /// The description with later answers taken into account:
    /// - the same thing said again counts once,
    /// - an answer about something already described adds to it (stripes, then their direction), and
    /// - an answer that contradicts it replaces it, and the difference is reported.
    func adding(_ items: [SupplementaryObservation]) -> ParsedDescription {
        var result = self
        for item in items { result.add(item) }
        return result
    }

    static let choicesSource = "your choices"
    /// The description with what was chosen in the visual builder. The choices belong together, so
    /// "blue" and "yellow" chosen for one body never contradict each other. Beside a written note,
    /// a choice that says the same counts once, one that says more adds to it, and one that
    /// contradicts it is used instead, and the difference is reported.
    func adding(chosen: [DiverObservation], addsWording: Bool = false) -> ParsedDescription {
        var result = self, kept: [DiverObservation?] = observations, added: [DiverObservation] = [], removed: [DiverObservation] = []
        for item in chosen where !observations.contains(where: { $0.kind == item.kind && $0.isPresent == item.isPresent }) {
            if case .group(let id) = item.kind, item.isPresent {
                // "Crab" written and "crustacean" chosen: the narrower one says both.
                let written = observations.indices.filter { position in if case .group(let own) = observations[position].kind { return observations[position].isPresent && MarineGroups.relation(id, own) != .other }; return false }
                if written.contains(where: { if case .group(let own) = observations[$0].kind { return MarineGroups.relation(id, own) == .covers }; return false }) { continue }
                let against = written.filter { if case .group(let own) = observations[$0].kind { return MarineGroups.relation(id, own) == .excludes }; return false }.compactMap { kept[$0] }
                if !against.isEmpty {
                    result.conflicts.append(ObservationConflict(described: against.map(Self.words).joined(separator: " and "), answered: Self.words(item), source: Self.choicesSource, isSettled: false))
                    kept = kept.map { value in value.flatMap { against.contains($0) ? nil : $0 } }
                    removed += against; result.subjectGroups = []
                }
                let broader = written.filter { if case .group(let own) = observations[$0].kind { return MarineGroups.relation(id, own) == .refines }; return false }
                for index in broader { kept[index] = nil }
                added.append(item); continue
            }
            let same = observations.indices.filter { (observations[$0].isPresent || item.isPresent) && Self.isSameSubject(observations[$0].kind, item.kind) }
            func agrees(_ item: DiverObservation) -> (Int, DiverObservation)? {
                for index in same { if let old = kept[index], case .agrees(let combined) = Self.relation(old, item) { return (index, combined) } }
                return nil
            }
            if let (index, combined) = agrees(item) { kept[index] = combined; continue }
            let partners = chosen.filter { Self.isSameSubject($0.kind, item.kind) }, against = same.compactMap { kept[$0] }
            if !against.isEmpty, !partners.contains(where: { agrees($0) != nil }) {
                result.conflicts.append(ObservationConflict(described: against.map(Self.words).joined(separator: " and "), answered: partners.map(Self.words).joined(separator: " and "), source: Self.choicesSource, isSettled: false))
                for index in same { kept[index] = nil }
                removed += against
            }
            added.append(item)
        }
        result.observations = kept.compactMap { $0 } + added
        let remaining = result.observations
        func words(_ items: [DiverObservation]) -> Set<String> { Set(items.filter(\.isPresent).flatMap { $0.phrase.lowercased().split(separator: " ").map(String.init) }) }
        result.withdrawnWords.formUnion(words(removed).subtracting(words(remaining)))
        if addsWording { added.forEach { result.say($0) } }
        return result
    }

    private mutating func add(_ item: SupplementaryObservation) {
        let new = item.observation
        if observations.contains(where: { $0.kind == new.kind && $0.isPresent == new.isPresent }) { return }
        // Several things ruled out ("not black, not white") are all kept.
        let same = observations.indices.filter { (observations[$0].isPresent || new.isPresent) && Self.isSameSubject(observations[$0].kind, new.kind) }
        guard !same.isEmpty else { observations.append(new); say(new); return }

        var agreed: (index: Int, combined: DiverObservation)? = nil
        for index in same { if case .agrees(let combined) = Self.relation(observations[index], new) { agreed = (index, combined); break } }
        if let agreed {
            if observations[agreed.index] != agreed.combined { say(new) }
            observations[agreed.index] = agreed.combined
            return
        }
        conflicts.append(ObservationConflict(described: same.map { Self.words(observations[$0]) }.joined(separator: " and "), answered: Self.words(new), source: item.source, isSettled: false))
        let position = same[0]
        withdraw(same.map { observations[$0] }, for: [new])
        for index in same.reversed() { observations.remove(at: index) }
        observations.insert(new, at: position)
    }

    /// The diver corrects what they first wrote: everything said about the topic goes, and the
    /// answer takes its place. A correction to "Not sure" only takes it away.
    func correcting(_ topic: RefinementTopic, to answers: [DiverObservation]) -> ParsedDescription {
        var result = self
        let wrong = observations.filter { topic.covers($0.kind) }
        result.observations.removeAll { topic.covers($0.kind) }
        if topic == .animal { result.subjectGroups = [] }
        result.withdraw(wrong, for: answers)
        result.observations += answers
        let answered = answers.isEmpty ? "not sure" : answers.map(Self.words).joined(separator: ", ")
        if !wrong.isEmpty { result.conflicts.append(ObservationConflict(described: wrong.map(Self.words).joined(separator: " and "), answered: answered, source: topic.title.lowercased(), isSettled: true)) }
        return result
    }

    /// Records describe colours, markings and parts in words much like these. A size, a general
    /// shape or "on the reef" is in so many that the words would only add noise.
    private mutating func say(_ item: DiverObservation) {
        let isTelling = switch item.kind { case .color, .pattern, .feature, .habitat("anemone"): true; default: false }
        if item.isPresent, isTelling, !item.phrase.isEmpty { laterPhrases.append(item.phrase) }
    }

    /// "Yellow tail", later "black tail": the word "yellow" no longer finds yellow animals.
    private mutating func withdraw(_ old: [DiverObservation], for new: [DiverObservation]) {
        func words(_ items: [DiverObservation]) -> Set<String> { Set(items.filter(\.isPresent).flatMap { $0.phrase.lowercased().split(separator: " ").map(String.init) }) }
        // "Blue fish with a blue tail", corrected to a black tail, is still a blue fish.
        withdrawnWords.formUnion(words(old).subtracting(words(observations.filter { !old.contains($0) })))
        new.forEach { say($0) }
    }

    private enum Relation { case agrees(DiverObservation), conflicts }

    private static func words(_ item: DiverObservation) -> String { (item.isPresent ? "" : "no ") + item.phrase }

    private static let company: Set<String> = ["schooling", "solitary", "pairs"]

    /// Whether two observations are about one thing, of which only one can be so.
    private static func isSameSubject(_ a: DiverObservation.Kind, _ b: DiverObservation.Kind) -> Bool {
        switch (a, b) {
        case (.color(_, let first, let firstEdge), .color(_, let second, let secondEdge)): first == second && firstEdge == secondEdge
        case (.pattern(let first, _, _, _, _), .pattern(let second, _, _, _, _)): first == second || Set([first, second]) == [.spots, .eyespot]
        case (.shape, .shape), (.size, .size), (.depth, .depth): true
        case (.feature(let first), .feature(let second)): first == second || [RefinementTopic.tailShapes, RefinementTopic.discShapes, RefinementTopic.secondDorsals, RefinementTopic.shellKinds, RefinementTopic.armCounts, RefinementTopic.armShapes, RefinementTopic.tentacleShapes, [.longTail, .shortTail]].contains { $0.contains(first) && $0.contains(second) }
        case (.group(let first), .group(let second)): MarineGroups.byID[first]?.isBroad == true && MarineGroups.byID[second]?.isBroad == true
        case (.behavior(let first), .behavior(let second)): company.contains(first) && company.contains(second)
        default: false
        }
    }

    private static func relation(_ old: DiverObservation, _ new: DiverObservation) -> Relation {
        switch (old.kind, new.kind) {
        case (.color(let a, _, _), .color(let b, _, _)):
            guard old.isPresent, new.isPresent else { return old.isPresent == new.isPresent || b.fit(a.main) < 0.75 ? .agrees(old.isPresent ? old : new) : .conflicts }
            return b.fit(a.main) >= 0.5 ? .agrees(old) : .conflicts
        case (.pattern(let kind, let colors, let region, let orientation, let count), .pattern(_, let newColors, let newRegion, let newOrientation, let newCount)):
            guard old.isPresent == new.isPresent else {
                // "No white stripes" and "stripes" are both possible.
                return (old.isPresent ? newColors : colors).isEmpty && (old.isPresent ? newRegion : region) == nil ? .conflicts : .agrees(old.isPresent ? old : new)
            }
            guard new.isPresent else { return .agrees(old) }
            if let orientation, let newOrientation, orientation != newOrientation { return .conflicts }
            if let count, let newCount, !count.overlaps(newCount) { return .conflicts }
            if let a = colors.first, let b = newColors.first, b.fit(a.main) < 0.5 { return .conflicts }
            if let region, let newRegion, region.overlap(newRegion) == 0 { return .conflicts }
            var combined = old
            let phrase = new.phrase.count > old.phrase.count ? new.phrase : old.phrase
            combined = DiverObservation(kind: .pattern(kind, colors: colors.isEmpty ? newColors : colors, region: region ?? newRegion, orientation: orientation ?? newOrientation, count: count ?? newCount),
                                        isPresent: true, certainty: max(old.certainty, new.certainty), phrase: phrase)
            return .agrees(combined)
        case (.shape(let a), .shape(let b)):
            guard old.isPresent == new.isPresent else { return a == b ? .conflicts : .agrees(old.isPresent ? old : new) }
            return max(a.fit(b), b.fit(a)) >= 0.4 ? .agrees(old) : .conflicts
        case (.size(let a), .size(let b)): return overlaps(a, b) ? .agrees(a.basis == .word ? new : old) : .conflicts
        case (.depth(let a), .depth(let b)): return overlaps(a, b) ? .agrees(a.basis == .word ? new : old) : .conflicts
        case (.feature(let a), .feature(let b)):
            guard old.isPresent == new.isPresent else { return a == b ? .conflicts : .agrees(old.isPresent ? old : new) }
            return a == b || Set([a, b]) == [.forkedTail, .crescentTail] || !new.isPresent ? .agrees(old) : .conflicts
        default: return .conflicts
        }
    }

    private static func overlaps(_ a: MeasuredRange, _ b: MeasuredRange) -> Bool { a.lower <= b.upper * 1.15 && b.lower <= a.upper * 1.15 }
}

/// A search's answers, turned into evidence from scratch every time: the same description and
/// answers always give the same reading, whatever was changed or removed in between.
enum RefinementReader {
    struct Reading: Sendable {
        let parsed: ParsedDescription
        /// Topics no longer asked, because the diver answered them, said "Not sure" or added the detail.
        let settled: Set<RefinementTopic>
        /// The description alone, for correcting it.
        let described: ParsedDescription
        /// Answers that no longer make sense, because an earlier one changed: kept, and not used.
        let setAside: Set<RefinementTopic>
        /// The reading before the first follow-up answer, and after each one that was used, in order.
        var before = ParsedDescription()
        var steps: [Step] = []

        struct Step: Sendable {
            let topic: RefinementTopic
            let parsed: ParsedDescription
            /// Position of the choice in the topic's list; nil for "Something else".
            var choice: Int?
            /// It puts the description right, so it counts as if it had been written that way.
            let isCorrection: Bool
        }
        /// An answer added something the description didn't say.
        var hasAnswers: Bool {
            var last = before
            for step in steps { if !step.isCorrection, step.parsed != last { return true }; last = step.parsed }
            return false
        }
    }

    static func read(_ described: ParsedDescription, _ refinement: SearchRefinement?, parser: MarineObservationParser, ignoresEmptyNo: Bool = false, visualAddsWording: Bool = false) -> Reading {
        guard let refinement, !refinement.isEmpty else { return Reading(parsed: described, settled: [], described: described, setAside: [], before: described) }
        var settled = Set<RefinementTopic>(), items: [SupplementaryObservation] = []
        for dimension in SearchRefinement.Dimension.allCases {
            guard let answer = refinement.answers[dimension] else { continue }
            settled.formUnion(topics(of: dimension, answer))
            for phrase in phrases(of: dimension, answer) {
                var found = parser.parse(phrase).observations
                if dimension == .habitat {
                    // A place, never the animal: "anemone" alone could be either.
                    found.removeAll { if case .habitat = $0.kind { return false }; return true }
                    if found.isEmpty { found = [DiverObservation(kind: .habitat(phrase), isPresent: true, phrase: phrase)] }
                }
                items += found.map { SupplementaryObservation(observation: $0, source: RefinementQuestions.title(dimension).lowercased()) }
            }
        }
        // What was chosen first, then the details and answers given after seeing the matches.
        let chosen = refinement.visual.map { described.adding(chosen: $0.observations, addsWording: visualAddsWording) } ?? described
        settled.formUnion(refinement.visual?.settled ?? [])
        var parsed = chosen.adding(items), setAside = Set<RefinementTopic>(), waiting = refinement.guided
        let before = parsed
        var steps: [Reading.Step] = []
        // An answer can depend on another given after it (its question changed place), so go
        // round until nothing more applies.
        var isMoving = true
        while isMoving {
            isMoving = false
            for answer in waiting {
                guard let topic = answer.refinementTopic else { continue }
                guard topic.applies(to: parsed) else { continue }
                var observations = topic.observations(for: answer.response, offered: answer.offered)
                if ignoresEmptyNo, topic.noSaysNothing, observations.allSatisfy({ !$0.isPresent }) { observations = [] }
                parsed = answer.isCorrection ? parsed.correcting(topic, to: observations)
                    : parsed.adding(observations.map { SupplementaryObservation(observation: $0, source: topic.title.lowercased()) })
                if !observations.isEmpty || answer.isCorrection {
                    var choice: Int?
                    if case .option(let key) = answer.response { choice = topic.choices.firstIndex { $0.key == key } }
                    steps.append(.init(topic: topic, parsed: parsed, choice: choice, isCorrection: answer.isCorrection))
                }
                waiting.removeAll { $0 == answer }; isMoving = true
                break
            }
        }
        settled.formUnion(refinement.guided.compactMap(\.refinementTopic))
        setAside = Set(waiting.compactMap(\.refinementTopic))
        return Reading(parsed: parsed, settled: settled, described: described, setAside: setAside, before: before, steps: steps)
    }

    /// The words of an "Add Details" answer, one observation each. None for "Not sure".
    private static func phrases(of dimension: SearchRefinement.Dimension, _ answer: SearchRefinement.Answer) -> [String] {
        switch answer {
        case .notSure, .noneObserved: []
        case .values(let keys): keys.compactMap { key in RefinementQuestions.options[dimension]?.first { $0.key == key }?.phrase }
        case .measured(let value, let unit): ["about \(DiveForm.format(value)) \(unit.parserWord) long"]
        case .sizeBand(let band): [band.rawValue]
        }
    }

    static func topics(of dimension: SearchRefinement.Dimension, _ answer: SearchRefinement.Answer) -> Set<RefinementTopic> {
        switch dimension {
        case .bodyShape: [.shape]
        case .markings: answer == .noneObserved || answer == .notSure ? [.markings, .spines] : [.markings]
        case .size: [.size]
        case .habitat: [.place]
        case .behavior: [.activity, .company]
        }
    }
}
