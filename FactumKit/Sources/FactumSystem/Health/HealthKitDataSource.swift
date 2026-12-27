#if os(iOS) || os(watchOS)
import FactumCore
import Foundation
import HealthKit

/// Health, read with statistics queries only. They merge the iPhone and the Watch, so the same
/// steps are never counted twice.
public actor HealthKitDataSource: BackgroundHealthSource, WheelchairAwareHealthSource {
    /// One store for the whole app; the workout recorder shares it.
    public nonisolated let store: HKHealthStore
    private var override: Bool?
    private var handler: (@Sendable () async -> Void)?
    private var continuations: [UUID: AsyncStream<Void>.Continuation] = [:]
    private var observer: HKObserverQuery?

    public init(store: HKHealthStore = HKHealthStore()) {
        self.store = store
    }

    public nonisolated var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// The quantities behind the numbers. No calories, weight or heart rate.
    private static let quantities: [HKQuantityTypeIdentifier] = [
        .stepCount, .distanceWalkingRunning, .flightsClimbed, .distanceCycling, .distanceSwimming,
        .distanceWheelchair, .pushCount,
    ]

    public static var readTypes: Set<HKObjectType> {
        var types = Set<HKObjectType>(quantities.map { HKQuantityType($0) })
        types.insert(HKCharacteristicType(.wheelchairUse))
        return types
    }

    /// What a run saves: the workout, its route, and the distance the system measures during it.
    public static var shareTypes: Set<HKSampleType> {
        [
            HKObjectType.workoutType(), HKSeriesType.workoutRoute(),
            HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceWheelchair),
        ]
    }

    // MARK: Authorization

    public func authorizationRequestNeeded() async -> Bool {
        guard isAvailable else { return false }
        let status = try? await store.statusForAuthorizationRequest(toShare: Self.shareTypes, read: Self.readTypes)
        return status == .shouldRequest
    }

    public func requestAuthorization() async throws {
        guard isAvailable else { return }
        try await store.requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes)
        // An observer started before permission has already stopped with an error.
        stopObserving()
        if handler != nil || !continuations.isEmpty { await startObserving() }
    }

    // MARK: Wheelchair

    public func setWheelchairOverride(_ usesWheelchair: Bool?) { override = usesWheelchair }

    public func usesWheelchair() -> Bool {
        if let override { return override }
        guard isAvailable else { return false }
        return (try? store.wheelchairUse().wheelchairUse) == .yes
    }

    // MARK: Reading

    public func snapshot(for period: ActivityPeriod, calendar: CalendarContext) async throws -> ActivitySnapshot {
        let wheelchair = usesWheelchair()
        guard isAvailable else { return ActivitySnapshot(period: period, usesWheelchair: wheelchair) }
        let zone = calendar.timeZone
        let start = period.first.startDate(timeZone: zone)
        let end = period.last.adding(days: 1).startDate(timeZone: zone)

        var readings = HealthReadings()
        readings.walkingRunningMetres = try await daily(.distanceWalkingRunning, .meter(), start, end, zone)
        readings.wheelchairMetres = try await daily(.distanceWheelchair, .meter(), start, end, zone)
        readings.steps = try await daily(.stepCount, .count(), start, end, zone)
        readings.flights = try await daily(.flightsClimbed, .count(), start, end, zone)
        readings.pushes = try await daily(.pushCount, .count(), start, end, zone)
        readings.cyclingMetres = try await daily(.distanceCycling, .meter(), start, end, zone)
        readings.swimmingMetres = try await daily(.distanceSwimming, .meter(), start, end, zone)
        // A year of hours is not needed by anything.
        if period.kind != .year {
            let distance: HKQuantityTypeIdentifier = wheelchair ? .distanceWheelchair : .distanceWalkingRunning
            readings.hourMetres = try await hourly(distance, .meter(), start, end, zone)
            if !wheelchair { readings.hourSteps = try await hourly(.stepCount, .count(), start, end, zone) }
        }
        return HealthSnapshotBuilder.snapshot(period: period, readings: readings, usesWheelchair: wheelchair)
    }

    public func bestRecentDay(endingOn end: DayStamp, days: Int, calendar: CalendarContext) async throws -> ActivitySnapshot? {
        guard isAvailable, days > 0 else { return nil }
        let zone = calendar.timeZone
        let first = end.adding(days: 1 - days)
        let type: HKQuantityTypeIdentifier = usesWheelchair() ? .distanceWheelchair : .distanceWalkingRunning
        let totals = try await daily(
            type, .meter(), first.startDate(timeZone: zone), end.adding(days: 1).startDate(timeZone: zone), zone)
        guard let best = HealthSnapshotBuilder.bestDay(totals) else { return nil }
        return try await snapshot(for: .day(best), calendar: calendar)
    }

    private func statistics(
        _ identifier: HKQuantityTypeIdentifier, every interval: DateComponents, _ start: Date, _ end: Date
    ) async throws -> [HKStatistics] {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(identifier), predicate: predicate),
            options: .cumulativeSum, anchorDate: start, intervalComponents: interval)
        do {
            let result = try await query.result(for: store)
            // Samples that cross midnight also make an interval outside the range.
            return result.statistics().filter { $0.startDate >= start && $0.startDate < end }
        } catch let error as HKError where error.code == .errorNoData || error.code == .errorAuthorizationNotDetermined {
            return []
        }
    }

    private func daily(
        _ identifier: HKQuantityTypeIdentifier, _ unit: HKUnit, _ start: Date, _ end: Date, _ zone: TimeZone
    ) async throws -> [DayStamp: Double] {
        var totals: [DayStamp: Double] = [:]
        for item in try await statistics(identifier, every: DateComponents(day: 1), start, end) {
            // The middle of the interval, so an hour of clock change cannot move it to another day.
            let day = DayStamp(date: item.startDate.addingTimeInterval(12 * 3600), timeZone: zone)
            totals[day, default: 0] += item.sumQuantity()?.doubleValue(for: unit) ?? 0
        }
        return totals
    }

    private func hourly(
        _ identifier: HKQuantityTypeIdentifier, _ unit: HKUnit, _ start: Date, _ end: Date, _ zone: TimeZone
    ) async throws -> [Int: Double] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        var totals: [Int: Double] = [:]
        for item in try await statistics(identifier, every: DateComponents(hour: 1), start, end) {
            let hour = calendar.component(.hour, from: item.startDate)
            totals[hour, default: 0] += item.sumQuantity()?.doubleValue(for: unit) ?? 0
        }
        return totals
    }

    // MARK: Changes and background delivery

    public func setUpdateHandler(_ handler: @escaping @Sendable () async -> Void) async {
        self.handler = handler
        await startObserving()
    }

    public func changes() async -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        guard isAvailable else {
            continuation.finish()
            return stream
        }
        let id = UUID()
        continuations[id] = continuation
        continuation.onTermination = { @Sendable [weak self] _ in
            Task { await self?.remove(id) }
        }
        await startObserving()
        return stream
    }

    private func remove(_ id: UUID) { continuations[id] = nil }

    public func restartUpdates() async {
        if handler != nil || !continuations.isEmpty { await startObserving() }
    }

    private func startObserving() async {
        guard isAvailable, observer == nil else { return }
        let descriptors = Self.quantities.map { HKQueryDescriptor(sampleType: HKQuantityType($0), predicate: nil) }
        // The data source lives as long as the app, so the query may hold on to it.
        let query = HKObserverQuery(queryDescriptors: descriptors) { @Sendable _, _, completion, error in
            let done = Completion(completion)
            let failed = error != nil
            Task {
                await self.dataChanged(failed: failed)
                done.call()
            }
        }
        observer = query
        store.execute(query)
        for identifier in Self.quantities {
            // Steps and distance are delivered at most hourly, whatever is asked.
            try? await store.enableBackgroundDelivery(for: HKQuantityType(identifier), frequency: .hourly)
        }
    }

    private func stopObserving() {
        if let observer { store.stop(observer) }
        observer = nil
    }

    private func dataChanged(failed: Bool) async {
        // Failing means no permission yet (the query is dead) or a locked phone (nothing to read).
        if failed {
            stopObserving()
            return
        }
        for continuation in continuations.values { continuation.yield() }
        await handler?()
    }
}

/// HealthKit's completion handler, carried into a task. It is called exactly once.
private struct Completion: @unchecked Sendable {
    let call: () -> Void

    init(_ call: @escaping () -> Void) { self.call = call }
}
#endif
