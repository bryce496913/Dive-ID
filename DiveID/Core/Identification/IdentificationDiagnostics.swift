#if DEBUG || DIVEID_INTERNAL || SWIFT_PACKAGE
import Foundation

/// A readable account of one search, for development only: what was read, what was compared
/// and why the order is what it is. It is made on request and shown on the device; nothing
/// is stored or sent. Compiled out of Release.
enum IdentificationDiagnostics {
    static func report(_ trace: EvidenceIdentificationEngine.Trace, pack: OfflineIdentificationPack, questions: [RefinementQuestion] = [], limit: Int = 5) -> String {
        let parsed = trace.parsed
        func number(_ value: Double) -> String { String(format: "%+.2f", value) }
        var lines = ["Query: \(parsed.original)", "Normalized: \(parsed.normalized)"]
        if !parsed.corrections.isEmpty { lines.append("Corrected: " + parsed.corrections.joined(separator: ", ")) }
        lines.append("Observations:")
        lines += parsed.observations.map { "  \($0.isPresent ? "+" : "−") \(describe($0.kind))  [\($0.phrase)]\($0.certainty < 1 ? " certainty \(String(format: "%.1f", $0.certainty))" : "")" }
        if parsed.observations.isEmpty { lines.append("  none") }
        if !parsed.unobserved.isEmpty { lines.append("Not seen (ignored): " + parsed.unobserved.joined(separator: ", ")) }
        if !parsed.lifeStages.isEmpty { lines.append("Life stage: " + parsed.lifeStages.map(\.rawValue).sorted().joined(separator: ", ")) }
        if !parsed.unusedWords.isEmpty { lines.append("Unused words: " + parsed.unusedWords.joined(separator: ", ")) }
        lines.append("Information: \(String(format: "%.2f", trace.information)) (needs \(IdentificationConfidenceEvaluator.minimumInformation)); species compared: \(trace.candidateCount)")
        lines.append("Retrieval: \(trace.candidateCount == pack.profiles.count ? "every species scored" : "\(trace.candidateCount) species scored"); record wording matched \(trace.ranked.lazy.filter { $0.wording > 0 }.count)")
        lines.append("Outcome: \(trace.result.assessment?.level.rawValue ?? "none")\(trace.result.assessment?.group.map { " (\($0))" } ?? "")")
        if let standing = trace.standing { lines.append("Lead: \(number(standing.lead)) in what was described, over \(pack.profiles[standing.rival].commonName) (a good match needs \(ConfidenceRules.standard.lead))") }
        for (rank, item) in trace.ranked.prefix(limit).enumerated() {
            let record = pack.profiles[item.index]
            let confidence = rank < trace.result.candidates.count ? String(format: "%.2f", trace.result.candidates[rank].score) : "not shown"
            lines.append("\(rank + 1). \(record.commonName) (\(record.scientificName)) evidence \(number(item.evidence)) familiarity \(number(item.familiarity)) wording \(number(item.wording))\(item.answerBalance == 0 ? "" : " answers against rivals \(number(item.answerBalance))") confidence \(confidence)")
            lines += item.contributions.sorted { abs($0.value) > abs($1.value) }.map { "     \(number($0.value)) \($0.kind.rawValue): \($0.summary)\($0.source.map { " (\($0.rawValue))" } ?? "")" }
            if !item.unrecorded.isEmpty { lines.append("     unknown: " + item.unrecorded.joined(separator: ", ")) }
        }
        for question in questions {
            lines.append("Could ask: \(question.prompt) " + question.choices.map(\.label).joined(separator: " / ") + String(format: " (%.2f bits, recorded for %.0f%%)", question.value, question.known * 100))
        }
        return lines.joined(separator: "\n")
    }

    /// The questions, answers and what each did. Nothing here is logged or stored.
    static func report(_ guidance: RefinementGuidance, refinement: SearchRefinement?, session: GuidedIdentificationSession?, conflicts: [ObservationConflict]) -> String {
        var lines = ["Follow-up: \(String(format: "%.1f", guidance.plausible)) species still plausible"]
        if let question = guidance.question { lines.append("Next: \(question.topic.rawValue), worth the most") }
        if let stop = session?.stop ?? guidance.stop { lines.append("Stopped: \(stop.rawValue)") }
        for line in refinement?.visual?.choices ?? [] { lines.append("Chosen: \(line.section.title): \(line.text)\(line.isSetAside ? " (set aside)" : "")") }
        for answer in refinement?.guided ?? [] {
            lines.append("Answer: \(answer.summaryLine)\(answer.isCorrection ? " (correction)" : "")\(answer.refinementTopic.map(guidance.setAside.contains) == true ? " (set aside)" : "")")
        }
        lines += conflicts.map { "Conflict: described “\($0.described)”, answered “\($0.answered)”\($0.isSettled ? ", corrected" : ", unsettled: confidence held")" }
        // Every question weighed up, best first, and why the others weren't asked.
        func percent(_ value: Double) -> String { String(format: "%.0f%%", value * 100) }
        for item in guidance.assessments.sorted(by: { ($0.value, $1.topic.rawValue) > ($1.value, $0.topic.rawValue) }) {
            let answers = item.answers.filter { $0.chance >= 0.01 }.map { "\($0.key) \(percent($0.chance))" }.joined(separator: ", ")
            lines.append("Question \(item.topic.rawValue): \(item.topic == guidance.question?.topic ? "asked, worth most" : item.reason)")
            lines.append("     records say \(percent(item.known)) (\(item.speaking) of \(item.candidates) species), silent \(percent(item.unknown)), set aside \(percent(item.setAside)), suited \(percent(item.suited)), trusted \(percent(item.reliability))")
            if !answers.isEmpty { lines.append("     answers expected: \(answers)") }
            if item.value > 0 { lines.append(String(format: "     gain %.2f bits, first three %+.2f, repeats body %.0f%%, needs Something else %.0f%% → value %.2f", item.gain, item.lead, item.repetition * 100, item.open * 100, item.value)) }
        }
        for step in session?.steps ?? [] {
            lines.append("Step \(step.topic?.rawValue ?? "answers changed"): \(step.leaderBefore ?? "none") \(String(format: "%.2f", step.confidenceBefore)) → \(step.leaderAfter ?? "none") \(String(format: "%.2f", step.confidenceAfter)), \(step.matchCount) shown")
        }
        return lines.joined(separator: "\n")
    }

    /// What each answer changed: worked out by leaving out the later ones, in the order given.
    static func answers(_ description: String, refinement: SearchRefinement, engine: EvidenceIdentificationEngine, pack: OfflineIdentificationPack, limit: Int = 5) async throws -> String {
        var lines: [String] = [], shorter = refinement
        shorter.guided = []
        func leading(_ trace: EvidenceIdentificationEngine.Trace) -> [Int: Int] { Dictionary(uniqueKeysWithValues: trace.compared.enumerated().map { ($0.element.index, $0.offset + 1) }) }
        var before = try await engine.guidedTrace(description: description, refinement: shorter.isEmpty ? nil : shorter, pack: pack)
        for answer in refinement.guided {
            shorter.guided.append(answer)
            let after = try await engine.guidedTrace(description: description, refinement: shorter, pack: pack)
            let old = leading(before.trace), new = leading(after.trace), previous = Dictionary(uniqueKeysWithValues: before.trace.compared.map { ($0.index, $0) })
            let used = answer.refinementTopic.map { !after.guidance.setAside.contains($0) } ?? false
            lines.append("After \(answer.summaryLine)\(used ? "" : " (set aside)"): confidence \(String(format: "%.2f → %.2f", before.trace.result.candidates.first?.score ?? 0, after.trace.result.candidates.first?.score ?? 0)), next \(after.guidance.question?.topic.rawValue ?? after.guidance.stop?.rawValue ?? "none")")
            let first = after.trace.compared.prefix(limit).map(\.index), dropped = before.trace.compared.prefix(limit).map(\.index).filter { !first.contains($0) }
            let items = Dictionary(uniqueKeysWithValues: after.trace.compared.map { ($0.index, $0) })
            for index in first + dropped {
                guard let item = items[index] else { continue }
                let had = Set(previous[index]?.contributions.map(\.summary) ?? [])
                let fresh = item.contributions.filter { !had.contains($0.summary) }
                let evidence = fresh.map { "\($0.value >= 0 ? "fits" : "contradicts") \($0.summary)" } + Set(item.unrecorded).subtracting(previous[index]?.unrecorded ?? []).sorted().map { "silent on \($0)" }
                lines.append("     \(old[index].map(String.init) ?? "–") → \(new[index] ?? 0) \(pack.profiles[index].commonName) \(String(format: "%+.2f", item.total - (previous[index]?.total ?? 0)))\(evidence.isEmpty ? "" : " (" + evidence.joined(separator: "; ") + ")")")
            }
            before = after
        }
        return lines.joined(separator: "\n")
    }

    /// Runs one description and reports it, with the questions that would separate the leading species.
    static func explain(_ description: String, refinement: SearchRefinement? = nil, session: GuidedIdentificationSession? = nil, pack: OfflineIdentificationPack) async throws -> String {
        let engine = EvidenceIdentificationEngine()
        let found = try await engine.guidedTrace(description: description, refinement: refinement, pack: pack)
        var text = report(found.trace, pack: pack, questions: found.guidance.ranked) + "\n"
            + report(found.guidance, refinement: refinement, session: session, conflicts: found.trace.parsed.conflicts)
        if let refinement, !refinement.guided.isEmpty { text += "\n" + (try await answers(description, refinement: refinement, engine: engine, pack: pack)) }
        return text
    }

    static func describe(_ kind: DiverObservation.Kind) -> String {
        switch kind {
        case .color(let color, let region, let edge): "color \(color.words) on \(region.name)\(edge ? " (edge)" : "")"
        case .pattern(let kind, let colors, let region, let orientation, let count):
            "pattern \(kind) \(colors.map(\.words).joined(separator: "+")) region=\(region?.name ?? "-") orientation=\(orientation?.rawValue ?? "-") count=\(count.map { "\($0.lowerBound)-\($0.upperBound)" } ?? "-")"
        case .shape(let shape): "shape \(shape)"
        case .feature(let feature): "feature \(feature)"
        case .group(let id): "group \(id)"
        case .habitat(let habitat): "habitat \(habitat)"
        case .behavior(let behavior): "behavior \(behavior)"
        case .size(let range): "size \(String(format: "%.1f–%.1f", range.lower, range.upper)) cm (\(range.basis.rawValue))"
        case .depth(let range): "depth \(String(format: "%.0f–%.0f", range.lower, range.upper)) m"
        case .location(let places): "location \(places.sorted().joined(separator: ", "))"
        }
    }
}
#endif
