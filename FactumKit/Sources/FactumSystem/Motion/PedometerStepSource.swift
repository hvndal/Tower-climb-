#if os(iOS) || os(watchOS)
import CoreMotion
import FactumCore
import Foundation

/// Distance estimated from steps, for runs without GPS.
public actor PedometerStepSource: StepDistanceSource {
    private let pedometer = CMPedometer()
    private var continuation: AsyncStream<StepDistanceSample>.Continuation?

    public init() {}

    public func updates(from start: Date) -> AsyncStream<StepDistanceSample> {
        stop()
        let (stream, continuation) = AsyncStream<StepDistanceSample>.makeStream()
        guard CMPedometer.isDistanceAvailable() else {
            continuation.finish()
            return stream
        }
        self.continuation = continuation
        // Called on the pedometer's own queue, so it must not be tied to this actor.
        pedometer.startUpdates(from: start) { @Sendable data, _ in
            guard let data, let distance = data.distance else { return }
            continuation.yield(StepDistanceSample(metres: distance.doubleValue, timestamp: data.endDate))
        }
        return stream
    }

    public func stop() {
        guard continuation != nil else { return }
        pedometer.stopUpdates()
        continuation?.finish()
        continuation = nil
    }
}
#endif
