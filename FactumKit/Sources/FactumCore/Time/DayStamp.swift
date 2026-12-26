import Foundation

/// A calendar day with no time or time zone. The engine never reads a clock: callers pass days in.
public struct DayStamp: Hashable, Sendable, Comparable, Codable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Days since 1 January 2001, which is day 0. This is the "day number" of the recap deck.
    public var dayNumber: Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468 - Self.epochOffset
    }

    /// Days between 1 January 1970 and 1 January 2001.
    private static let epochOffset = 11_323

    public init(dayNumber: Int) {
        let z = dayNumber + Self.epochOffset + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let y = yoe + era * 400
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        self.init(year: m <= 2 ? y + 1 : y, month: m, day: d)
    }

    /// The Gregorian day that `date` falls on in `timeZone`.
    public init(date: Date, timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 2001, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    /// Parses "YYYY-MM-DD".
    public init?(iso: String) {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    /// Midnight at the start of this day in `timeZone`.
    public func startDate(timeZone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
            ?? Date(timeIntervalSinceReferenceDate: Double(dayNumber) * 86_400)
    }

    /// 1 = Sunday ... 7 = Saturday, matching `Calendar`.
    public var weekday: Int {
        // 1 January 2001 was a Monday.
        (((dayNumber + 1) % 7) + 7) % 7 + 1
    }

    /// Months counted from January 2001 as 0.
    public var monthNumber: Int { (year - 2001) * 12 + (month - 1) }

    public func adding(days: Int) -> DayStamp { DayStamp(dayNumber: dayNumber + days) }

    public static func < (lhs: DayStamp, rhs: DayStamp) -> Bool { lhs.dayNumber < rhs.dayNumber }

    public var description: String {
        func pad(_ value: Int, _ width: Int) -> String {
            let text = String(value)
            return String(repeating: "0", count: max(0, width - text.count)) + text
        }
        return "\(pad(year, 4))-\(pad(month, 2))-\(pad(day, 2))"
    }
}

public struct TimeOfDay: Hashable, Sendable, Codable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }
}

/// The parts of the person's calendar that the engine needs.
public struct CalendarContext: Hashable, Sendable, Codable {
    /// 1 = Sunday ... 7 = Saturday.
    public var firstWeekday: Int
    /// Weekday numbers (same numbering) that count as the weekend.
    public var weekendDays: Set<Int>
    public var timeZoneIdentifier: String

    public init(firstWeekday: Int = 2, weekendDays: Set<Int> = [1, 7], timeZoneIdentifier: String = "GMT") {
        self.firstWeekday = firstWeekday
        self.weekendDays = weekendDays
        self.timeZoneIdentifier = timeZoneIdentifier
    }

    public init(calendar: Calendar) {
        var weekend: Set<Int> = []
        // 4 January 2026 is a Sunday.
        for offset in 0..<7 {
            let day = DayStamp(year: 2026, month: 1, day: 4).adding(days: offset)
            let noon = day.startDate(timeZone: calendar.timeZone).addingTimeInterval(43_200)
            if calendar.isDateInWeekend(noon) { weekend.insert(day.weekday) }
        }
        self.init(
            firstWeekday: calendar.firstWeekday,
            weekendDays: weekend.isEmpty ? [1, 7] : weekend,
            timeZoneIdentifier: calendar.timeZone.identifier
        )
    }

    public var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .gmt }

    public func day(of date: Date) -> DayStamp { DayStamp(date: date, timeZone: timeZone) }

    public func weekStart(containing day: DayStamp) -> DayStamp {
        day.adding(days: -((day.weekday - firstWeekday + 7) % 7))
    }

    public func isLastDayOfWeek(_ day: DayStamp) -> Bool {
        weekStart(containing: day).adding(days: 6) == day
    }

    /// Day number of the week's first day divided by 7, rounded down.
    public func weekNumber(containing day: DayStamp) -> Int {
        let first = weekStart(containing: day).dayNumber
        return first >= 0 ? first / 7 : (first - 6) / 7
    }
}

public enum PeriodKind: String, Hashable, Sendable, Codable, CaseIterable {
    case day, week, month, year, run
}

/// A closed range of days.
public struct ActivityPeriod: Hashable, Sendable, Codable {
    public var kind: PeriodKind
    public var first: DayStamp
    public var last: DayStamp

    public init(kind: PeriodKind, first: DayStamp, last: DayStamp) {
        self.kind = kind
        self.first = first
        self.last = last
    }

    public static func day(_ day: DayStamp) -> ActivityPeriod { ActivityPeriod(kind: .day, first: day, last: day) }

    public static func week(containing day: DayStamp, calendar: CalendarContext) -> ActivityPeriod {
        let first = calendar.weekStart(containing: day)
        return ActivityPeriod(kind: .week, first: first, last: first.adding(days: 6))
    }

    public static func month(containing day: DayStamp) -> ActivityPeriod {
        let first = DayStamp(year: day.year, month: day.month, day: 1)
        let next = day.month == 12
            ? DayStamp(year: day.year + 1, month: 1, day: 1)
            : DayStamp(year: day.year, month: day.month + 1, day: 1)
        return ActivityPeriod(kind: .month, first: first, last: next.adding(days: -1))
    }

    public static func year(containing day: DayStamp) -> ActivityPeriod {
        ActivityPeriod(
            kind: .year,
            first: DayStamp(year: day.year, month: 1, day: 1),
            last: DayStamp(year: day.year, month: 12, day: 31)
        )
    }

    public var dayCount: Int { last.dayNumber - first.dayNumber + 1 }
    public func contains(_ day: DayStamp) -> Bool { day >= first && day <= last }
    public var days: [DayStamp] { (0..<max(0, dayCount)).map { first.adding(days: $0) } }
}
