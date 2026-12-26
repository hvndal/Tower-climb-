/// Runs async work one piece at a time, in the order it was asked for.
///
/// An actor alone is not enough: it lets a second call start while the first one is waiting on the
/// store, and two recaps built at once would both draw from the same surprise deck.
public actor SerialGate {
    private var tail: Task<Void, Never>?

    public init() {}

    public func run<Value: Sendable>(_ work: @escaping @Sendable () async -> Value) async -> Value {
        let previous = tail
        let task = Task {
            await previous?.value
            return await work()
        }
        tail = Task { _ = await task.value }
        return await task.value
    }
}
