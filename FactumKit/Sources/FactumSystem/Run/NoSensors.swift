import FactumCore
import Foundation

/// No motion data: demo mode, the simulated run, and devices without a pedometer.
public struct NoStepDistanceSource: StepDistanceSource {
    public init() {}
    public func updates(from start: Date) async -> AsyncStream<StepDistanceSample> { AsyncStream { $0.finish() } }
    public func stop() async {}
}

/// Records nothing. Demo mode, the simulated run and tests. It remembers what it was asked so tests
/// can check it.
public actor NoopWorkoutRecorder: WorkoutRecording {
    public private(set) var isRecording = false
    public private(set) var isPaused = false
    public private(set) var routeSampleCount = 0
    public private(set) var savedCount = 0
    public private(set) var discardedCount = 0
    private var recoverable: RunActivity?

    public init(recoverable: RunActivity? = nil) {
        self.recoverable = recoverable
    }

    public func start(_ activity: RunActivity, at date: Date) {
        isRecording = true
        isPaused = false
        routeSampleCount = 0
    }

    public func pause() { isPaused = true }
    public func resume() { isPaused = false }
    public func addRoute(_ samples: [LocationSample]) { routeSampleCount += samples.count }

    public func end(at date: Date) {
        if isRecording { savedCount += 1 }
        isRecording = false
    }

    public func discard() {
        if isRecording { discardedCount += 1 }
        isRecording = false
    }

    public func recover() -> RunActivity? {
        defer { recoverable = nil }
        if recoverable != nil { isRecording = true }
        return recoverable
    }
}
