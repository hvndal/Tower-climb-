import FactumCore
import Foundation

/// What opening a recap gives.
public enum RecapOutcome: Hashable, Sendable {
    /// `hasUpdate`: the recap was final, and Health now has different numbers (late Watch data).
    case recap(Recap, hasUpdate: Bool)
    /// Nothing to recap; see the reason (never worded as "you did not move").
    case unavailable(RecapAvailability)
    /// Over 150 km in a day. The recap holds only the number until the person says it is right.
    case needsConfirmation(Recap, metres: Double)
    /// "Pause recaps" is on.
    case paused
    /// Needs Pro.
    case locked(ProFeature)

    public var recap: Recap? {
        switch self {
        case .recap(let recap, _), .needsConfirmation(let recap, _): recap
        case .unavailable, .paused, .locked: nil
        }
    }
}

/// Builds recaps through `RecapAssembler` and keeps the deck history and stored recaps right.
/// Calls are run one at a time.
public actor RecapService {
    public struct Request: Sendable {
        public var type: RecapType
        /// Read from Health for the whole period, with the wheelchair and time zone flags set.
        public var snapshot: ActivitySnapshot
        public var today: DayStamp
        public var calendar: CalendarContext
        public var installSeed: UInt64
        public var region: String?
        public var confirmedBigNumber: Bool
        public var now: Date

        public init(
            type: RecapType, snapshot: ActivitySnapshot, today: DayStamp, calendar: CalendarContext,
            installSeed: UInt64, region: String? = nil, confirmedBigNumber: Bool = false, now: Date
        ) {
            self.type = type
            self.snapshot = snapshot
            self.today = today
            self.calendar = calendar
            self.installSeed = installSeed
            self.region = region
            self.confirmedBigNumber = confirmedBigNumber
            self.now = now
        }
    }

    private let store: any FactumStore
    private let catalog: any ContentCatalog
    private let gate = SerialGate()
    private let assembler = RecapAssembler()

    public init(store: any FactumStore, catalog: any ContentCatalog) {
        self.store = store
        self.catalog = catalog
    }

    public static func period(_ type: RecapType, containing day: DayStamp, calendar: CalendarContext) -> ActivityPeriod {
        switch type {
        case .day: .day(day)
        case .week: .week(containing: day, calendar: calendar)
        case .month: .month(containing: day)
        }
    }

    /// Opens (and if needed builds and stores) the recap. This draws from the surprise deck, so
    /// call it only when the person is looking.
    public func open(_ request: Request) async -> RecapOutcome {
        await gate.run { await self.build(request) }
    }

    /// The "Updated" version of a final recap. It is shown, never stored over the saved one.
    public func updated(_ stored: Recap, request: Request) async -> Recap? {
        await gate.run { await self.rebuild(stored, request: request) }
    }

    private func build(_ request: Request) async -> RecapOutcome {
        let snapshot = request.snapshot
        let type = request.type
        let id = Recap.id(type: type, first: snapshot.period.first)
        let existing = try? await store.recap(id: id)
        if let existing, existing.isFinal {
            return .recap(existing, hasUpdate: assembler.hasNewerData(than: existing, snapshot: snapshot))
        }

        var history = (try? await store.deckHistory()) ?? DeckHistory()
        let availability = assembler.availability(of: snapshot, type: type, calendar: request.calendar, history: history)
        var needsConfirmation: Double?
        switch availability {
        case .noData, .tooLittle, .notEnoughDays: return .unavailable(availability)
        case .needsConfirmation(let metres): needsConfirmation = request.confirmedBigNumber ? nil : metres
        case .ready: break
        }

        let isOver = snapshot.period.last < request.today
        let recapRequest = RecapRequest(
            type: type, snapshot: snapshot, calendar: request.calendar, installSeed: request.installSeed,
            region: request.region, existing: existing, isFinal: isOver && needsConfirmation == nil,
            now: request.now, confirmedBigNumber: request.confirmedBigNumber)
        guard let recap = assembler.recap(recapRequest, catalog: catalog, history: &history) else {
            return .unavailable(availability)
        }
        try? await store.save(history)
        try? await store.save(recap)
        if let needsConfirmation { return .needsConfirmation(recap, metres: needsConfirmation) }
        return .recap(recap, hasUpdate: false)
    }

    private func rebuild(_ stored: Recap, request: Request) async -> Recap? {
        var history = (try? await store.deckHistory()) ?? DeckHistory()
        let recapRequest = RecapRequest(
            type: stored.type, snapshot: request.snapshot, calendar: request.calendar, installSeed: request.installSeed,
            region: request.region, now: request.now, confirmedBigNumber: request.confirmedBigNumber)
        // The history is not saved: the stored recap, and what it dealt, stay as they were.
        return assembler.updated(stored, request: recapRequest, catalog: catalog, history: &history)
    }

    /// The stored landmark of `recap`'s main card, judged again against newer figures without
    /// drawing anything. Nil when it is no longer true. Used for widgets in the background.
    public nonisolated func refreshedMainResult(of recap: Recap, metres: Double) -> FactumCore.ComparisonResult? {
        guard let old = recap.card(.forComparison)?.payload.comparisonResult,
            let comparison = catalog.comparison(id: old.comparisonID)
        else { return nil }
        let covered = LengthRange(personMetres: metres)
        let verdict = ComparisonEvaluator().verdict(for: comparison, covered: covered)
        return verdict.isTrue ? FactumCore.ComparisonResult(comparison: comparison, verdict: verdict, covered: covered) : nil
    }
}
