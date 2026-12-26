import FactumCore
import FactumRun
import Foundation

public enum NotificationPermission: String, Hashable, Sendable {
    case notDetermined, denied, authorized
}

/// One local notification, ready to hand to the system.
public struct LocalNotice: Hashable, Sendable {
    public var id: String
    public var body: String
    public var fireAt: DateComponents
    /// Set on recap notifications, so a tap opens the right recap.
    public var recap: RecapType?

    public init(id: String, body: String, fireAt: DateComponents, recap: RecapType? = nil) {
        self.id = id
        self.body = body
        self.fireAt = fireAt
        self.recap = recap
    }
}

public protocol NotificationScheduling: Sendable {
    func permission() async -> NotificationPermission
    /// Shows the system prompt the first time.
    func requestPermission() async -> Bool
    func schedule(_ notice: LocalNotice) async
    func cancel(_ ids: [String]) async
}

/// Does nothing but remember. Demo mode, tests, and the Watch (iPhone notifications mirror there).
public actor RecordingNotificationScheduler: NotificationScheduling {
    public private(set) var pending: [String: LocalNotice] = [:]
    private var status: NotificationPermission
    private let grants: Bool

    public init(status: NotificationPermission = .notDetermined, grants: Bool = true) {
        self.status = status
        self.grants = grants
    }

    public func permission() -> NotificationPermission { status }

    public func requestPermission() -> Bool {
        if status == .notDetermined { status = grants ? .authorized : .denied }
        return status == .authorized
    }

    public func schedule(_ notice: LocalNotice) { pending[notice.id] = notice }
    public func cancel(_ ids: [String]) { for id in ids { pending[id] = nil } }
}

public enum NoticeID {
    public static let recap = "factum.recap"
    public static let trial = "factum.trial"
}

/// Turns a `NotificationDecider` answer into at most one pending notification.
public struct RecapNotificationPlanner: Sendable {
    public static let trialReminderDays = 2

    private let decider: any NotificationDeciding

    public init(decider: any NotificationDeciding = NotificationDecider()) {
        self.decider = decider
    }

    /// The body is one of the written lines for today: "notify.day.0" ... "notify.week.7". They hold
    /// no numbers and give nothing away.
    public static func bodyKey(recap: RecapType, variant: Int) -> String {
        "notify.\(recap == .week ? "week" : "day").\(variant)"
    }

    /// Tonight's notice, or nil when there must be none. `body` turns a key into text.
    public func notice(_ context: NotificationContext, body: (String) -> String) -> LocalNotice? {
        guard case .schedule(let recap, let time, let variant) = decider.decide(context) else { return nil }
        let day = context.today
        return LocalNotice(
            id: NoticeID.recap, body: body(Self.bodyKey(recap: recap, variant: variant)),
            fireAt: DateComponents(year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute),
            recap: recap)
    }

    /// The reminder two days before a free trial ends, or nil when it would already be late.
    public static func trialNotice(_ entitlement: Entitlement, now: Date, timeZone: TimeZone, body: String) -> LocalNotice? {
        guard entitlement.isTrial, let ends = entitlement.expiresAt else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let fire = calendar.date(byAdding: .day, value: -trialReminderDays, to: ends), fire > now else { return nil }
        return LocalNotice(
            id: NoticeID.trial, body: body,
            fireAt: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire))
    }
}
