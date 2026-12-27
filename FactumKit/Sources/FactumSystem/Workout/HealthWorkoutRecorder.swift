#if os(iOS) || os(watchOS)
import CoreLocation
import FactumCore
import Foundation
import HealthKit

/// The system workout: `HKWorkoutSession` with its live builder and route. On the Watch and on
/// iPhone alike (iOS 26).
public actor HealthWorkoutRecorder: InterruptibleWorkoutRecording {
    private let store: HKHealthStore
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var route: HKWorkoutRouteBuilder?
    private var routeCount = 0
    private var usesWheelchair = false
    /// The session's delegate, which the session does not keep alive.
    private var monitor: SessionMonitor?
    private var onInterrupted: (@Sendable () async -> Void)?

    public init(store: HKHealthStore) {
        self.store = store
    }

    /// Set before `start`: wheelchair workouts have their own activity types.
    public func setUsesWheelchair(_ value: Bool) { usesWheelchair = value }

    public func setInterruptionHandler(_ handler: @escaping @Sendable () async -> Void) { onInterrupted = handler }

    public func start(_ activity: RunActivity, at date: Date) async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw CocoaError(.featureUnsupported) }
        // Shows the sheet only if the person has not been asked, for example after "Not now".
        try await store.requestAuthorization(toShare: HealthKitDataSource.shareTypes, read: HealthKitDataSource.readTypes)

        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activityType(activity)
        configuration.locationType = .outdoor
        let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
        attach(session, configuration: configuration)
        session.startActivity(with: date)
        do {
            try await builder?.beginCollection(at: date)
        } catch {
            session.end()
            clear()
            throw error
        }
    }

    public func pause() { session?.pause() }
    public func resume() { session?.resume() }

    public func addRoute(_ samples: [LocationSample]) async {
        guard let route, !samples.isEmpty else { return }
        let locations = samples.map { sample in
            CLLocation(
                coordinate: CLLocationCoordinate2D(latitude: sample.latitude, longitude: sample.longitude),
                altitude: sample.altitude ?? 0, horizontalAccuracy: sample.horizontalAccuracy,
                // Negative means the altitude is not valid.
                verticalAccuracy: sample.altitude == nil ? -1 : sample.horizontalAccuracy,
                timestamp: sample.timestamp)
        }
        do {
            try await route.insertRouteData(locations)
            routeCount += locations.count
        } catch {
            // The run goes on; only the map in Health is shorter.
        }
    }

    public func end(at date: Date) async throws {
        guard let session, let builder else { return }
        let route = self.route
        let hasRoute = routeCount > 0
        // Cleared first: a new run must not see this one.
        clear()
        session.stopActivity(with: date)
        // The builder is ended once the session has stopped.
        var waited = 0
        while session.state != .stopped, session.state != .ended, waited < 30 {
            try? await Task.sleep(for: .milliseconds(100))
            waited += 1
        }
        defer { session.end() }
        try await builder.endCollection(at: date)
        // Nil means saved, but the sample cannot be read back because the device is locked.
        let workout = try await builder.finishWorkout()
        if let workout, let route, hasRoute {
            // Fails harmlessly if finishing the workout already saved the route.
            _ = try? await route.finishRoute(with: workout, metadata: nil)
        }
    }

    public func discard() {
        builder?.discardWorkout()
        session?.end()
        clear()
    }

    public func recover() async -> RunActivity? {
        guard HKHealthStore.isHealthDataAvailable(),
            let recovered = try? await store.recoverActiveWorkoutSession()
        else { return nil }
        let configuration = recovered.workoutConfiguration
        attach(recovered, configuration: configuration)
        switch configuration.activityType {
        case .walking, .wheelchairWalkPace: return .walk
        default: return .run
        }
    }

    private func attach(_ session: HKWorkoutSession, configuration: HKWorkoutConfiguration) {
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
        let id = ObjectIdentifier(session)
        let monitor = SessionMonitor { [weak self] date in
            Task { await self?.sessionEnded(id, at: date) }
        }
        session.delegate = monitor
        self.monitor = monitor
        self.session = session
        self.builder = builder
        route = builder.seriesBuilder(for: HKSeriesType.workoutRoute()) as? HKWorkoutRouteBuilder
        routeCount = 0
    }

    /// The system ended the session, or it failed. Our own `end` and `discard` let go of the session
    /// first, so they do not come here.
    private func sessionEnded(_ id: ObjectIdentifier, at date: Date) async {
        guard let session, ObjectIdentifier(session) == id else { return }
        if let onInterrupted { Task { await onInterrupted() } }
        // Saves what was collected up to now.
        try? await end(at: date)
    }

    private func clear() {
        monitor = nil
        session = nil
        builder = nil
        route = nil
        routeCount = 0
    }

    private func activityType(_ activity: RunActivity) -> HKWorkoutActivityType {
        switch activity {
        case .run: usesWheelchair ? .wheelchairRunPace : .running
        case .walk: usesWheelchair ? .wheelchairWalkPace : .walking
        }
    }
}

/// Listens to the workout session, which calls its delegate on a queue of its own.
private final class SessionMonitor: NSObject, HKWorkoutSessionDelegate, Sendable {
    private let onEnd: @Sendable (Date) -> Void

    init(onEnd: @escaping @Sendable (Date) -> Void) {
        self.onEnd = onEnd
        super.init()
    }

    func workoutSession(
        _ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState, date: Date
    ) {
        if toState == .stopped || toState == .ended { onEnd(date) }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {
        onEnd(Date())
    }
}
#endif
