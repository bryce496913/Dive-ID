import Foundation

/// What a follow-up answer counts for.
///
/// On its own, "tall body" speaks for every species recorded as tall, and leaves one whose record
/// is silent behind all of them, though nothing says it isn't tall. So an answer is compared with
/// what it does for the *likely* species whose records do say: only what sets one apart from those
/// counts. If they are all tall, the answer tells nothing, and the silent one keeps its place.
/// A silent record therefore gains nothing and loses nothing.
struct AnswerWeighing: Sendable {
    /// Compares each answer with the likely species. Off, answers count as a described clue does (CC-007).
    var comparesWithLikely = true
    /// A record that says nothing about the question can't count against its species.
    var ignoresSilence = true
    /// A record that gives the answer given can't count against its species either. A torpedo-shaped
    /// fish is "long" to the question, gets little for it from the evidence, which has a word for
    /// each, and so would fall behind the slender ones.
    var sparesAgreement = true
    /// Whether a match on another form, or on a colour of no stated part, is compared like the rest.
    var comparesWithOtherLooks = true
    /// The most one answer can count for or against a species, so one mistake can be made good.
    var most = 1.6, least = -1.2
    /// Never lets an answer rest on a tail recorded as "truncate" (`tailIsDoubtful`).
    var mindsDoubtfulTails = true
    /// See `IdentificationRefinementService.temperature`.
    var temperature = 1.5

    /// Of a record's several values, a third or more: one that lists five colours agrees with none in particular.
    static let agreeingShare = 0.3

    static let asDescribed = AnswerWeighing(comparesWithLikely: false, ignoresSilence: false, sparesAgreement: false, comparesWithOtherLooks: false, most: .infinity, least: -.infinity, mindsDoubtfulTails: false)

    /// For each species, what the answers count for here less what they count for on their own.
    /// Empty when nothing changes. Worked out from the description and the answers every time.
    func balance(_ reading: RefinementReader.Reading, ranker: SpeciesEvidenceRanker, index: SpeciesProfileIndex, catalogue: String, store: AnswerTotalsStore = .shared) async throws -> [Double] {
        guard comparesWithLikely || ignoresSilence || sparesAgreement || most < .infinity || least > -.infinity || mindsDoubtfulTails, reading.hasAnswers else { return [] }
        var previous = try await store.totals(reading.before, catalogue: catalogue, ranker: ranker, index: index), standing = previous
        var balance = [Double](repeating: 0, count: previous.count)
        for step in reading.steps {
            let next = try await store.totals(step.parsed, catalogue: catalogue, ranker: ranker, index: index)
            guard !step.isCorrection else {
                for position in next.indices { standing[position] += next[position] - previous[position] }
                previous = next
                continue
            }
            let readings = index.profiles.map { TopicReading(step.topic, $0) }
            let best = standing.max() ?? 0
            var weight = 0.0, likelihood = 0.0
            if comparesWithLikely {
                for position in next.indices where readings[position].trust > 0 && best - standing[position] < temperature * 6 {
                    let part = exp((standing[position] - best) / temperature) * readings[position].say
                    weight += part; likelihood += part * exp(max(-4, min(4, next[position] - previous[position])))
                }
            }
            let usual = weight > 0 ? log(likelihood / weight) : 0
            for position in next.indices {
                let change = next[position] - previous[position], own = readings[position]
                // A record without a word on this for the usual look, that gained all the same, was
                // compared on its juvenile or on colours of no stated part. It wasn't silent, and
                // keeping all of it would put it before the records that do say so.
                let gained = comparesWithOtherLooks && own.trust == 0 && own.isSuited && change > 0.2
                var value = change - usual * (gained ? 1 : own.say)
                if own.trust == 0, ignoresSilence { value = max(0, value) }
                if sparesAgreement, let choice = step.choice, own.isRecorded, own.shares[choice] >= Self.agreeingShare { value = max(0, value) }
                if own.isDoubtful, mindsDoubtfulTails { value = min(max(0, value), 0.3) }
                value = min(most, max(least, value))
                balance[position] += value - change
                standing[position] += value
            }
            previous = next
        }
        return balance
    }
}

private extension TopicReading {
    /// How far a record takes part in the comparison: fully when it says something, partly when a
    /// trait is only not mentioned, not at all when it is silent.
    var say: Double { min(1, trust * 2) }
}

/// The latest scorings of one catalogue, so that a fifth answer costs as much as the first: the
/// steps before it were already worked out. Kept in memory only, a few at a time.
actor AnswerTotalsStore {
    static let shared = AnswerTotalsStore()
    private let capacity: Int
    private var kept: [(catalogue: String, parsed: ParsedDescription, totals: [Double])] = []

    init(capacity: Int = 24) { self.capacity = capacity }

    func totals(_ parsed: ParsedDescription, catalogue: String, ranker: SpeciesEvidenceRanker, index: SpeciesProfileIndex) async throws -> [Double] {
        if let position = kept.firstIndex(where: { $0.catalogue == catalogue && $0.parsed == parsed }) {
            let found = kept.remove(at: position)
            kept.append(found)
            return found.totals
        }
        // Off this actor, so that one search never waits for another's.
        let totals = try await Self.score(parsed, ranker: ranker, index: index)
        if kept.count >= capacity { kept.removeFirst() }
        kept.append((catalogue, parsed, totals))
        return totals
    }

    private nonisolated static func score(_ parsed: ParsedDescription, ranker: SpeciesEvidenceRanker, index: SpeciesProfileIndex) async throws -> [Double] { try ranker.totals(parsed, index: index) }
}
