import FactumCore
import Foundation

/// The live run. A value with no clock of its own: time comes from samples and from the dates
/// passed in, and only ever moves forward, so the simulated source can run faster than real time.
///
/// Distance comes from GPS. If there is no GPS, or it gives nothing usable for `gpsTimeout`
/// seconds (or precise location is off), step distance takes over until GPS is back. The same
/// metres are never counted from both.
public struct RunTracker: RunTracking, Sendable {
    public enum DistanceSource: Hashable, Sendable {
        case gps, steps
    }

    public private(set) var state: RunState
    public private(set) var source: DistanceSource
    /// The counted GPS points, in order, for the map and `WorkoutRecording.addRoute`.
    public private(set) var routeSamples: [LocationSample] = []
    /// GPS says precise location is switched off.
    public private(set) var isPreciseLocationOff = false

    /// Standing still: moving time is not counted.
    public var isStationary: Bool { autoPause && source == .gps && filter.isStationary }

    private let configuredForGPS: Bool
    private let gpsTimeout: TimeInterval
    private let autoPause: Bool
    private var filter: GPSDistanceFilter
    /// The latest time seen from any call.
    private var clock: Date?
    private var lastUsableGPS: Date?
    private var lastStepTotal: Double = 0
    /// Step metres seen since GPS last gave a usable point, counted only if GPS is given up on.
    private var pendingStepMetres: Double = 0
    private var sawStepWhilePaused = false
    private var needsStepBaseline = false
    private var announced: Set<String> = []
    private var shownHit: (featID: String, until: Date)?

    public init(
        chain: [ChainLink], activity: RunActivity = .run, targetFeatID: String? = nil, usesGPS: Bool = true,
        id: UUID = UUID(), autoPause: Bool = true, gpsTimeout: TimeInterval = 30,
        filter: GPSDistanceFilter = GPSDistanceFilter()
    ) {
        let ordered = chain.sorted { $0.metres < $1.metres }
        state = RunState(id: id, activity: activity, chain: ordered, targetFeatID: targetFeatID, usesGPS: usesGPS)
        configuredForGPS = usesGPS
        source = usesGPS ? .gps : .steps
        self.autoPause = autoPause
        self.gpsTimeout = gpsTimeout
        self.filter = filter
    }

    /// Carries on a run that was saved before a crash or relaunch. Hits already made stay made.
    /// The route from before is not restored; the workout keeps it. `usesGPS` says whether
    /// location is allowed now: the saved `state.usesGPS` only says where distance last came from.
    public init(restoring saved: RunState, usesGPS: Bool = true, autoPause: Bool = true, gpsTimeout: TimeInterval = 30) {
        self.init(
            chain: saved.chain, activity: saved.activity, targetFeatID: saved.targetFeatID,
            usesGPS: usesGPS, id: saved.id, autoPause: autoPause, gpsTimeout: gpsTimeout
        )
        state = saved
        state.usesGPS = usesGPS
        state.display = .cruising
        needsStepBaseline = true
        if let next = saved.next, next.metres - saved.metres <= RunRules.soCloseMetres {
            announced.insert(next.featID)
        }
        updateDisplay(at: saved.startedAt ?? .distantPast)
    }

    public mutating func start(at date: Date) -> [RunEvent] {
        guard state.phase == .ready else { return [] }
        state.phase = .running
        state.startedAt = date
        clock = date
        filter.notBefore = date
        return [.started] + check(at: date, location: nil)
    }

    public mutating func add(_ sample: LocationSample) -> [RunEvent] {
        guard configuredForGPS, state.phase == .running || state.phase == .paused else { return [] }
        advance(to: sample.timestamp)
        guard state.phase == .running else { return [] }

        let metres = filter.add(sample)
        switch filter.lastRejection {
        case .reducedAccuracy:
            isPreciseLocationOff = true
            return []
        case .some:
            return []
        case nil:
            break
        }
        isPreciseLocationOff = false
        lastUsableGPS = sample.timestamp
        pendingStepMetres = 0
        source = .gps
        state.usesGPS = true
        state.metres += metres
        if filter.movedAnchor { routeSamples.append(sample) }
        return check(at: sample.timestamp, location: RoutePoint(latitude: sample.latitude, longitude: sample.longitude))
    }

    public mutating func add(_ sample: StepDistanceSample) -> [RunEvent] {
        guard state.phase == .running || state.phase == .paused, sample.metres.isFinite else { return [] }
        advance(to: sample.timestamp)
        // A first total that arrives after GPS has been measuring includes ground already counted.
        let onlySetsBase = needsStepBaseline || (source == .gps && lastStepTotal == 0 && state.metres > 0)
        let delta = onlySetsBase ? 0 : max(0, sample.metres - lastStepTotal)
        needsStepBaseline = false
        lastStepTotal = max(lastStepTotal, sample.metres)
        guard state.phase == .running else {
            sawStepWhilePaused = true
            return []
        }

        if source == .gps {
            pendingStepMetres += delta
            let heard = lastUsableGPS ?? state.startedAt ?? sample.timestamp
            guard isPreciseLocationOff || sample.timestamp.timeIntervalSince(heard) > gpsTimeout else { return [] }
            source = .steps
            state.usesGPS = false
            state.metres += pendingStepMetres
            pendingStepMetres = 0
            // The next GPS point must not count the ground the steps already counted.
            filter.breakSegment()
        } else {
            state.usesGPS = false
            state.metres += delta
        }
        return check(at: sample.timestamp, location: nil)
    }

    public mutating func tick(at date: Date) -> [RunEvent] {
        guard state.phase == .running || state.phase == .paused else { return [] }
        advance(to: date)
        updateDisplay(at: max(date, clock ?? date))
        return []
    }

    public mutating func pause(at date: Date) -> [RunEvent] {
        guard state.phase == .running else { return [] }
        advance(to: date)
        state.phase = .paused
        sawStepWhilePaused = false
        return [.paused]
    }

    public mutating func resume(at date: Date) -> [RunEvent] {
        guard state.phase == .paused else { return [] }
        clock = max(clock ?? date, date)
        state.phase = .running
        filter.breakSegment()
        filter.notBefore = date
        pendingStepMetres = 0
        lastUsableGPS = date
        // With no step sample during the pause, the next total still includes the paused steps.
        if !sawStepWhilePaused, lastStepTotal > 0 { needsStepBaseline = true }
        return [.resumed]
    }

    public mutating func end(at date: Date) -> [RunEvent] {
        guard state.phase == .running || state.phase == .paused else { return [] }
        advance(to: date)
        state.phase = .ended
        state.display = .cruising
        shownHit = nil
        let started = state.startedAt ?? date
        let record = RunRecord(
            id: state.id, activity: state.activity, startedAt: started, endedAt: max(date, started),
            movingSeconds: state.elapsed, metres: state.metres, hits: state.hits,
            route: routeSamples.map { RoutePoint(latitude: $0.latitude, longitude: $0.longitude) }
        )
        return [.ended(record)]
    }

    private mutating func advance(to date: Date) {
        guard let last = clock else {
            clock = date
            return
        }
        guard date > last else { return }
        if state.phase == .running, !isStationary { state.elapsed += date.timeIntervalSince(last) }
        clock = date
    }

    /// Emits hits and the countdown for the distance now covered. A hit needs all of the distance.
    private mutating func check(at date: Date, location: RoutePoint?) -> [RunEvent] {
        var events: [RunEvent] = []
        while let next = state.next {
            if state.metres >= next.metres {
                let hit = RunHit(featID: next.featID, metres: next.metres, elapsed: state.elapsed, date: date, location: location)
                state.hits.append(hit)
                announced.insert(next.featID)
                shownHit = (next.featID, date.addingTimeInterval(RunRules.hitDisplaySeconds))
                events.append(.hit(hit))
                continue
            }
            let remaining = next.metres - state.metres
            if remaining <= RunRules.soCloseMetres, announced.insert(next.featID).inserted {
                events.append(.countdownEntered(featID: next.featID, remainingMetres: remaining))
            }
            break
        }
        updateDisplay(at: date)
        return events
    }

    private mutating func updateDisplay(at date: Date) {
        if let shownHit {
            if date < shownHit.until {
                state.display = .hit(featID: shownHit.featID)
                return
            }
            self.shownHit = nil
        }
        if let next = state.next, next.metres - state.metres <= RunRules.soCloseMetres {
            state.display = .soClose(featID: next.featID, remainingMetres: next.metres - state.metres)
        } else {
            state.display = .cruising
        }
    }
}
