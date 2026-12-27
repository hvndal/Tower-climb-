import FactumCore
import FactumRun
import Foundation
import Observation

/// A recorder whose workout the system can end by itself, for example when another app starts one.
public protocol InterruptibleWorkoutRecording: WorkoutRecording {
    /// Called when the workout ended without being asked to. What it had collected is kept.
    func setInterruptionHandler(_ handler: @escaping @Sendable () async -> Void) async
}

/// The live run as the screens see it. It joins `RunTracker` to location, steps and the workout
/// recorder. Screens call `pause`, `resume`, `end` and `discard`, and read `state`.
///
/// Location is only on between `start` (or a recovery) and `end` or `discard`.
@MainActor @Observable
public final class RunController {
    /// Nil when no run has been started.
    public private(set) var state: RunState?
    /// The counted GPS points so far, for the map.
    public private(set) var route: [RoutePoint] = []
    /// Set when a run has just ended, for the finish screen. Cleared by `dismissSummary`.
    public private(set) var finished: RunRecord?
    public private(set) var locationAuthorization: LocationAuthorization = .notDetermined
    public private(set) var isPreciseLocationOff = false
    /// False when the workout could not be started, so the run will not be saved to Health.
    public private(set) var isWorkoutRecording = false
    /// Goes up with every event, for `.sensoryFeedback(trigger:)`. The event is `lastEvent`.
    public private(set) var eventCount = 0
    public private(set) var lastEvent: RunEvent?

    /// Set by the app model: sounds, the Live Activity and saving.
    @ObservationIgnored public var onEvent: (@MainActor (RunEvent, RunState) -> Void)?
    /// Called after every change of `state`, and about once a second while running.
    @ObservationIgnored public var onChange: (@MainActor (RunState) -> Void)?
    /// Called once per run when it ends, before `end` returns. The saved run is cleared only after
    /// this returns.
    @ObservationIgnored public var onFinish: (@MainActor (RunRecord) async -> Void)?
    /// Saves the run in progress for crash recovery; nil means there is none.
    @ObservationIgnored public var persist: (@MainActor (RunState?) -> Void)?

    @ObservationIgnored private let location: any LocationSource
    @ObservationIgnored private let steps: any StepDistanceSource
    @ObservationIgnored private let recorder: any WorkoutRecording
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var tracker: RunTracker?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var routeSent = 0
    @ObservationIgnored private var latestSample: Date?
    @ObservationIgnored private var ticks = 0
    @ObservationIgnored private var isStarting = false
    /// The last run is still being saved.
    @ObservationIgnored private var isEnding = false

    public init(
        location: any LocationSource, steps: any StepDistanceSource, recorder: any WorkoutRecording,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.location = location
        self.steps = steps
        self.recorder = recorder
        self.now = now
    }

    /// A run is running or paused.
    public var isActive: Bool { state?.phase == .running || state?.phase == .paused }

    /// Starts a run over `chain`. Asks for When In Use location the first time. Does nothing when a
    /// run is already going or the last one is still being saved.
    public func start(chain: [ChainLink], activity: RunActivity, targetFeatID: String? = nil) async {
        guard !isActive, !isStarting, !isEnding else { return }
        isStarting = true
        defer { isStarting = false }

        var authorization = await location.authorization()
        if authorization == .notDetermined { authorization = await location.requestWhenInUseAuthorization() }
        locationAuthorization = authorization

        reset()
        await watchForInterruptions()
        // Before the clock starts: the first run may show the Health sheet here.
        do {
            try await recorder.start(activity, at: now())
            isWorkoutRecording = true
        } catch {
            isWorkoutRecording = false
        }
        let startDate = now()
        var tracker = RunTracker(
            chain: chain, activity: activity, targetFeatID: targetFeatID, usesGPS: authorization.allowsUpdates)
        let events = tracker.start(at: startDate)
        self.tracker = tracker
        publish(events)
        await startSensors(from: startDate)
        // Ended while the sensors were still coming on.
        if !isActive { await stopSensors() }
    }

    public func pause() async {
        guard var tracker else { return }
        let events = tracker.pause(at: moment())
        guard !events.isEmpty else { return }
        self.tracker = tracker
        publish(events)
        // The recorder first: a quick Resume must not overtake it.
        await recorder.pause()
        await flushRoute()
    }

    public func resume() async {
        guard var tracker else { return }
        let events = tracker.resume(at: moment())
        guard !events.isEmpty else { return }
        self.tracker = tracker
        publish(events)
        await recorder.resume()
    }

    /// Ends the run, stops location, saves the workout and returns the record.
    @discardableResult
    public func end() async -> RunRecord? {
        guard var tracker, isActive, !isEnding else { return nil }
        let endDate = moment()
        let events = tracker.end(at: endDate)
        self.tracker = tracker
        guard case .ended(let record)? = events.last else { return nil }
        isEnding = true
        defer { isEnding = false }
        // Location goes off first, before anything that could take a while.
        await stopSensors()
        publish(events)
        // Saved as ended until the record is stored, so a crash while saving loses nothing.
        persist?(tracker.state)
        await onFinish?(record)
        persist?(nil)
        await flushRoute()
        try? await recorder.end(at: endDate)
        isWorkoutRecording = false
        finished = record
        return record
    }

    /// Ends the run and keeps nothing.
    public func discard() async {
        guard tracker != nil, isActive, !isEnding else { return }
        await stopSensors()
        await recorder.discard()
        persist?(nil)
        reset()
    }

    /// The finish screen was closed.
    public func dismissSummary() {
        guard !isActive, !isEnding else { return }
        reset()
    }

    /// Call once at launch with the run saved before a crash, if any. Carries the run on when the
    /// workout session survived. Otherwise, or when it had already ended, what was saved is kept as a
    /// finished run. Returns true when a run is running again.
    @discardableResult
    public func recover(saved: RunState?) async -> Bool {
        guard !isActive, !isStarting, !isEnding else { return false }
        isStarting = true
        defer { isStarting = false }
        await watchForInterruptions()
        let survivingActivity = await recorder.recover()
        guard let saved, saved.phase != .ready else {
            // A session with nothing saved about it: close it so it is not left running.
            if survivingActivity != nil { try? await recorder.end(at: now()) }
            persist?(nil)
            return false
        }
        guard survivingActivity != nil, saved.phase != .ended else {
            let endedAt = saved.startedAt?.addingTimeInterval(saved.elapsed)
            if saved.metres >= 10, let started = saved.startedAt, let endedAt {
                await onFinish?(
                    RunRecord(
                        id: saved.id, activity: saved.activity, startedAt: started, endedAt: endedAt,
                        movingSeconds: saved.elapsed, metres: saved.metres, hits: saved.hits, route: []))
            }
            persist?(nil)
            if survivingActivity != nil { try? await recorder.end(at: endedAt ?? now()) }
            return false
        }
        locationAuthorization = await location.authorization()
        reset()
        let tracker = RunTracker(restoring: saved, usesGPS: locationAuthorization.allowsUpdates)
        self.tracker = tracker
        state = tracker.state
        isWorkoutRecording = true
        onChange?(tracker.state)
        await startSensors(from: saved.startedAt ?? now())
        return true
    }

    /// Advances time. Runs by itself once a second; tests call it.
    public func tick() {
        guard var tracker, isActive else { return }
        _ = tracker.tick(at: now())
        self.tracker = tracker
        state = tracker.state
        onChange?(tracker.state)
        ticks += 1
        if ticks % 5 == 0 {
            persist?(tracker.state)
            Task { await self.flushRoute() }
        }
    }

    // MARK: Recorder

    private func watchForInterruptions() async {
        guard let recorder = recorder as? any InterruptibleWorkoutRecording else { return }
        await recorder.setInterruptionHandler { [weak self] in await self?.workoutInterrupted() }
    }

    /// The system ended the workout. The run goes on, but no more of it is recorded.
    private func workoutInterrupted() {
        isWorkoutRecording = false
    }

    // MARK: Sensors

    private func startSensors(from date: Date) async {
        if state?.usesGPS == true {
            let samples = await location.updates()
            tasks.append(
                Task { [weak self] in
                    for await sample in samples {
                        guard let self, !Task.isCancelled else { return }
                        self.consume(sample)
                    }
                })
        }
        let stepSamples = await steps.updates(from: date)
        tasks.append(
            Task { [weak self] in
                for await sample in stepSamples {
                    guard let self, !Task.isCancelled else { return }
                    self.consume(sample)
                }
            })
        tasks.append(
            Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    guard let self, !Task.isCancelled else { return }
                    self.tick()
                }
            })
    }

    private func stopSensors() async {
        for task in tasks { task.cancel() }
        tasks = []
        await location.stop()
        await steps.stop()
    }

    private func consume(_ sample: LocationSample) {
        guard var tracker, isActive else { return }
        latestSample = sample.timestamp
        let events = tracker.add(sample)
        self.tracker = tracker
        if tracker.isPreciseLocationOff != isPreciseLocationOff { isPreciseLocationOff = tracker.isPreciseLocationOff }
        publish(events)
        if tracker.routeSamples.count - routeSent >= 5 { Task { await self.flushRoute() } }
    }

    private func consume(_ sample: StepDistanceSample) {
        guard var tracker, isActive else { return }
        let events = tracker.add(sample)
        self.tracker = tracker
        publish(events)
    }

    private func flushRoute() async {
        guard let samples = tracker?.routeSamples, samples.count > routeSent else { return }
        let fresh = Array(samples[routeSent...])
        routeSent = samples.count
        await recorder.addRoute(fresh)
    }

    // MARK: State

    /// The wall clock, or the latest sample if a simulated source runs ahead of it.
    private func moment() -> Date { max(now(), latestSample ?? .distantPast) }

    private func publish(_ events: [RunEvent]) {
        guard let tracker else { return }
        state = tracker.state
        if tracker.routeSamples.count != route.count {
            route = tracker.routeSamples.map { RoutePoint(latitude: $0.latitude, longitude: $0.longitude) }
        }
        for event in events {
            lastEvent = event
            eventCount += 1
            onEvent?(event, tracker.state)
        }
        if !events.isEmpty, isActive { persist?(tracker.state) }
        onChange?(tracker.state)
    }

    private func reset() {
        state = nil
        route = []
        finished = nil
        isPreciseLocationOff = false
        lastEvent = nil
        tracker = nil
        routeSent = 0
        latestSample = nil
        ticks = 0
    }
}
