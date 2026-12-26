import Foundation

/// The app group values that widgets, complications and intents read.
public struct SharedStore: Sendable {
    public static let appGroup = "group.app.factum.shared"

    /// Nil uses the standard defaults (tests).
    public let suiteName: String?

    public init(suiteName: String? = SharedStore.appGroup) {
        self.suiteName = suiteName
    }

    private var defaults: UserDefaults { suiteName.flatMap { UserDefaults(suiteName: $0) } ?? .standard }

    private enum Key {
        static let today = "today.summary"
        static let pendingAction = "pending.action"
    }

    public var todaySummary: TodaySummary? {
        defaults.data(forKey: Key.today).flatMap { try? JSONDecoder().decode(TodaySummary.self, from: $0) }
    }

    public func setTodaySummary(_ summary: TodaySummary?) {
        guard let summary, let data = try? JSONEncoder().encode(summary) else {
            defaults.removeObject(forKey: Key.today)
            return
        }
        defaults.set(data, forKey: Key.today)
    }

    /// What an intent or widget asked the app to open.
    public enum PendingAction: String, Sendable {
        case showDay, showWeek, startRun
    }

    public func setPendingAction(_ action: PendingAction) {
        defaults.set(action.rawValue, forKey: Key.pendingAction)
    }

    public func takePendingAction() -> PendingAction? {
        guard let raw = defaults.string(forKey: Key.pendingAction) else { return nil }
        defaults.removeObject(forKey: Key.pendingAction)
        return PendingAction(rawValue: raw)
    }
}
