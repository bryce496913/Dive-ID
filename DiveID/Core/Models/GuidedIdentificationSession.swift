import Foundation

/// One search's follow-up questions: what was asked and answered, the results it started
/// from and the results now. A value with no clock, task or screen, so the same description
/// and answers always lead to the same place.
///
/// The description never changes and answers are never added to its text. Every update is
/// worked out again from the description and the answers in force, so changing or removing one
/// leaves nothing behind.
struct GuidedIdentificationSession: Sendable {
    /// Questions asked before stopping on its own. The diver can always go on.
    static let questionLimit = 5
    /// "Not sure" this many times running, and the questions stop.
    static let notSureLimit = 3

    struct Results: Sendable {
        var matches: [IdentificationMatch]
        var assessment: IdentificationAssessment?
        var guidance: RefinementGuidance
    }

    /// What one update did, for the diagnostics panel and tests.
    struct Step: Sendable {
        let topic: RefinementTopic?
        let response: RefinementAnswer?
        let leaderBefore: String?
        let leaderAfter: String?
        let confidenceBefore: Double
        let confidenceAfter: Double
        let matchCount: Int
    }

    /// "Add Details" answers and visual choices of this search. Fixed: changing them starts a new search.
    let details: SearchRefinement
    let limit: Int
    private(set) var answers: [GuidedAnswer]
    /// The results without any follow-up answer; nil when the search was opened with some.
    private(set) var original: Results?
    private(set) var current: Results
    private(set) var steps: [Step] = []
    /// Answers were given that `current` doesn't show yet. No question can be answered meanwhile.
    private(set) var isUpdating = false
    /// Why the first match changed with the last answer.
    private(set) var changeNote: String?
    private(set) var isDismissed = false
    /// An earlier answer, or something in the description, is being changed.
    private(set) var editing: RefinementQuestion?
    private var isCorrecting = false
    private var answering: RefinementQuestion?
    /// Answers given before the diver last chose to go on; the limits count from there.
    private var countedFrom = 0
    private var wantsMore = false
    private var latest: (topic: RefinementTopic, response: RefinementAnswer)?

    init(refinement: SearchRefinement?, results: Results, limit: Int = questionLimit) {
        details = SearchRefinement(answers: refinement?.answers ?? [:], visual: refinement?.visual)
        answers = refinement?.guided ?? []
        current = results
        original = answers.isEmpty ? results : nil
        countedFrom = answers.count
        self.limit = limit
    }

    /// What the search runs on, beside the unchanged description.
    var refinement: SearchRefinement? {
        var value = details
        value.guided = answers
        return value.isEmpty ? nil : value
    }
    /// What is kept with a saved match: only the answers in force.
    var recordedRefinement: SearchRefinement? {
        var value = details
        value.guided = answers.filter { !isSetAside($0) }
        return value.isEmpty ? nil : value
    }

    // MARK: The question

    /// The question to show now, if any.
    var question: RefinementQuestion? { editing ?? (stop == nil ? current.guidance.question : nil) }

    /// What the card shows: while the results update, still the question just answered, so
    /// nothing moves under the diver's finger.
    var displayedQuestion: RefinementQuestion? { isUpdating ? answering : question }

    /// Why no question is shown; nil while one is.
    var stop: RefinementStop? {
        if current.guidance.stop == .named || current.guidance.stop == .outsideCatalogue { return current.guidance.stop }
        if isDismissed { return .dismissed }
        guard current.guidance.question != nil else { return current.guidance.stop ?? .noUsefulQuestion }
        let counted = answers.dropFirst(countedFrom)
        if counted.count >= limit { return .limitReached }
        if counted.count >= Self.notSureLimit, counted.suffix(Self.notSureLimit).allSatisfy({ $0.response == .notSure }) { return .repeatedNotSure }
        return wantsMore ? nil : current.guidance.stop
    }

    /// There is another useful question, if the diver wants one.
    var canContinue: Bool { !isUpdating && editing == nil && stop != nil && current.guidance.question != nil && stop != .named }

    /// Nothing to ask, say or correct: the card stays away (a species searched for by name).
    var hasSomethingToShow: Bool { displayedQuestion != nil || canContinue || !answers.isEmpty || stop.flatMap(AppCopy.guidedStop) != nil && !current.matches.isEmpty }

    func isSetAside(_ answer: GuidedAnswer) -> Bool { answer.refinementTopic.map(current.guidance.setAside.contains) ?? false }

    /// What the description says that can be corrected. Something corrected is an answer already.
    var correctable: [(topic: RefinementTopic, phrase: String)] {
        guard current.guidance.stop != .named, current.guidance.stop != .outsideCatalogue else { return [] }
        return RefinementTopic.correctable(in: current.guidance.described).filter { item in !answers.contains { $0.refinementTopic == item.topic } }
    }

    // MARK: Answering

    /// Records an answer to the question shown. False when it is for another question, or one
    /// is already being worked on: a second tap never answers the next question.
    mutating func answer(_ response: RefinementAnswer, to topic: RefinementTopic) -> Bool {
        guard !isUpdating, let question, question.topic == topic else { return false }
        if case .option(let key) = response, !question.offered.contains(key) { return false }
        if response == .somethingElse, let more = question.more {
            // Not an answer yet: the other choices come first.
            editing = more
            return false
        }
        let position = answers.firstIndex { $0.refinementTopic == topic }
        let answer = GuidedAnswer(topic, response, offered: question.declined + question.offered, isCorrection: position.map { answers[$0].isCorrection } ?? isCorrecting)
        editing = nil; isCorrecting = false
        if let position {
            guard answers[position] != answer else { return false }
            answers[position] = answer
        } else { answers.append(answer) }
        latest = (topic, response); answering = question
        isUpdating = true
        return true
    }

    /// Opens an answered question again, with the same choices.
    mutating func change(_ topic: RefinementTopic) {
        guard !isUpdating, let answer = answers.first(where: { $0.refinementTopic == topic }) else { return }
        editing = RefinementQuestion(topic: topic, offered: answer.offered.isEmpty ? topic.choices.map(\.key) : answer.offered, offersSomethingElse: !topic.isExhaustive)
        isCorrecting = answer.isCorrection
    }

    /// Opens a question about something the description already says, to correct it.
    mutating func correct(_ topic: RefinementTopic) {
        guard !isUpdating, correctable.contains(where: { $0.topic == topic }) else { return }
        editing = RefinementQuestion(topic: topic, offered: topic.choices.map(\.key), offersSomethingElse: false)
        isCorrecting = true
    }

    /// Whether the question shown is about an earlier answer or the description, not a new one.
    var isChanging: Bool { editing.map { question in isCorrecting || answers.contains { $0.refinementTopic == question.topic } } ?? false }

    mutating func stopEditing() { editing = nil; isCorrecting = false }

    /// True when the results need working out again.
    mutating func remove(_ topic: RefinementTopic) -> Bool {
        guard !isUpdating, let position = answers.firstIndex(where: { $0.refinementTopic == topic }) else { return false }
        answers.remove(at: position)
        if position < countedFrom { countedFrom -= 1 }
        return changedAnswers()
    }

    /// Back to the results of the description (and any added details) alone.
    mutating func clear() -> Bool {
        guard !isUpdating, !answers.isEmpty else { return false }
        answers = []; countedFrom = 0; wantsMore = false; isDismissed = false
        return changedAnswers()
    }

    private mutating func changedAnswers() -> Bool {
        stopEditing()
        latest = nil; answering = nil; changeNote = nil
        if answers.isEmpty, let original { show(original); return false }
        isUpdating = true
        return true
    }

    /// Puts the questions away. Answers and results stay as they are.
    mutating func dismiss() { stopEditing(); isDismissed = true }

    /// Shows questions again, or goes on after they stopped.
    mutating func resume() {
        guard current.guidance.question != nil else { return }
        isDismissed = false; wantsMore = true; countedFrom = answers.count
    }

    // MARK: Results

    /// Takes the results for `refinement`. False when the answers have changed since.
    mutating func update(_ results: Results, for refinement: SearchRefinement?) -> Bool {
        guard refinement == self.refinement else { return false }
        changeNote = Self.note(from: current.matches, to: results.matches)
        show(results)
        return true
    }

    private mutating func show(_ results: Results) {
        steps.append(Step(topic: latest?.topic, response: latest?.response, leaderBefore: current.matches.first?.species.commonName, leaderAfter: results.matches.first?.species.commonName,
                          confidenceBefore: current.matches.first?.score ?? 0, confidenceAfter: results.matches.first?.score ?? 0, matchCount: results.matches.count))
        current = results
        if answers.isEmpty { original = results }
        isUpdating = false; latest = nil; answering = nil
    }

    /// Why another species is first now, in what the records say about the answer. Nil when the
    /// first match is the same, or the evidence gives no plain reason.
    static func note(from before: [IdentificationMatch], to after: [IdentificationMatch]) -> String? {
        guard let old = before.first, let new = after.first, old.species.id != new.species.id, let evidence = new.evidence else { return nil }
        let known = Set(before.first { $0.species.id == new.species.id }?.evidence?.matched ?? old.evidence?.matched ?? [])
        let gained = evidence.matched.first { !known.contains($0) }
        let lost = after.first { $0.species.id == old.species.id }?.evidence?.conflicts.first { !(old.evidence?.conflicts.contains($0) ?? false) }
        switch (gained, lost) {
        case (let gained?, let lost?): return "\(new.species.commonName) is first now: it fits “\(gained)”, and \(old.species.commonName) doesn’t fit “\(lost)”."
        case (let gained?, nil): return "\(new.species.commonName) is first now: it fits “\(gained)”."
        case (nil, let lost?): return "\(new.species.commonName) is first now: \(old.species.commonName) doesn’t fit “\(lost)”."
        case (nil, nil): return nil
        }
    }
}
