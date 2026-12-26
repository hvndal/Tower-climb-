import FactumCore
import Foundation

enum Fixtures {
    static let calendar = CalendarContext()
    /// Tuesday 22 December 2026.
    static let today = ExampleData.today
    static let yesterday = today.adding(days: -1)

    static func date(_ day: DayStamp, hour: Int) -> Date {
        day.startDate(timeZone: .gmt).addingTimeInterval(Double(hour) * 3600)
    }
}
