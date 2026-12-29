import Foundation

extension Array where Element: Sendable {
    /// `map` over the processor's cores, in the same order. It waits for the result, so call it
    /// off the main thread. Each part is one run of the array, handed over whole.
    func concurrentMap<Result: Sendable>(_ transform: @Sendable (Element) -> Result) -> [Result] {
        concurrentChunks { $0.map(transform) }
    }

    func concurrentChunks<Result: Sendable>(parts: Int = Swift.min(ProcessInfo.processInfo.activeProcessorCount, 6), _ transform: @Sendable (ArraySlice<Element>) -> [Result]) -> [Result] {
        // More parts than cores, so a slow core holds up less.
        let size = Swift.max(64, (count + parts * 2 - 1) / Swift.max(parts * 2, 1))
        guard parts > 1, count > size else { return transform(self[...]) }
        let results = PartResults<[Result]>(count: (count + size - 1) / size)
        DispatchQueue.concurrentPerform(iterations: results.count) { part in
            results.set(transform(self[(part * size)..<Swift.min(count, (part + 1) * size)]), at: part)
        }
        return results.all.flatMap { $0 }
    }
}

private final class PartResults<Value>: @unchecked Sendable {
    let count: Int
    private var values: [Value?]
    private let lock = NSLock()

    init(count: Int) { self.count = count; values = Array(repeating: nil, count: count) }
    func set(_ value: Value, at index: Int) { lock.withLock { values[index] = value } }
    var all: [Value] { lock.withLock { values.compactMap { $0 } } }
}
