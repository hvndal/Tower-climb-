import FactumCore

/// At most one notification a day, and only after real movement has been read for today.
///
/// Health cannot be read while the phone is locked, so there is no repeating alarm: the app calls
/// this after it has read today's data (when open, or in a background wake with the phone
/// unlocked). A locked phone reads nothing, which arrives here as 0 metres and schedules nothing.
/// The result is one notification for today only.
public struct NotificationDecider: NotificationDeciding, Sendable {
    public static let minimumMetres: Double = 100
    /// Above this the app asks "Is that right?" first, so it does not announce a recap.
    public static let implausibleMetres: Double = 150_000
    /// Lines written per language.
    public static let variantCount = 8

    public init() {}

    public func decide(_ context: NotificationContext) -> NotificationDecision {
        let settings = context.settings
        guard settings.notificationsEnabled, !settings.recapsPaused,
              !context.alreadyScheduledToday, !context.openedRecapToday,
              context.todayMetres >= Self.minimumMetres, context.todayMetres <= Self.implausibleMetres
        else { return .none }

        let time = settings.notificationTime
        if let now = context.now, (now.hour, now.minute) >= (time.hour, time.minute) { return .none }

        // On the week's last day the week replaces the day.
        let recap: RecapType = context.calendar.isLastDayOfWeek(context.today) ? .week : .day
        let number = settings.installSeed &+ UInt64(bitPattern: Int64(context.today.dayNumber))
        return .schedule(recap: recap, time: time, variant: Int(number % UInt64(Self.variantCount)))
    }
}
