// The words and facts on one share picture. No layout here.

import FactumCore
import Foundation

struct ShareStat: Equatable, Sendable {
    var value: String
    var label: String
}

struct ShareDay: Equatable, Sendable {
    var name: String
    var valueText: String
    var metres: Double
}

/// The drawing that goes with the words.
enum ShareGraphic: Equatable, Sendable {
    case none
    /// Lap rings, on the landmark's photo where its geometry is known.
    case rings(laps: Double)
    case towards(fraction: Double, start: String, end: String)
    case across(crossings: Double, label: String)
    case rising(fraction: Double, label: String)
    case vertical(up: Bool, label: String)
    case dayBars([ShareDay])
}

struct ShareCardContent: Equatable, Sendable {
    /// Small lines above the headline: the name, the date, "Example day".
    var eyebrows: [String] = []
    var headline: String
    var highlight: String?
    var detail: String?
    var stats: [ShareStat] = []
    var graphic: ShareGraphic = .none
    var photoID: String?
    var usesWheelchair = false
}

/// What the person chose in the Edit sheet.
struct ShareOptions: Hashable, Sendable {
    var format = ShareFormat.story
    var style = ShareStyle.classic
    var showName = false
    /// Nil: flights appear where the card itself shows them (the number and the weekly poster).
    var showFlights: Bool?
    var showDate = false
    var showMark = true

    func showsFlights(on facts: ShareFacts) -> Bool {
        if let showFlights { return showFlights }
        switch facts {
        case .number, .poster: return true
        case .comparison, .bestDay: return false
        }
    }
}

struct ShareContext {
    var today: DayStamp
    var calendar: CalendarContext
    var units: UnitsPreference
    var name: String?
    /// The labelled example day of someone who has not connected Health.
    var isExample = false
    var locale = Locale.current
    /// `PhotoManifest.roles`.
    var photoRoles: [String: String] = [:]
}

enum ShareText {
    /// Nil when there is nothing that may be shown: an unknown row, a row that is never shared, or
    /// no sentence for it. `highlight` is the lime part of `sentence`, the same as on the recap card.
    static func content(
        facts: ShareFacts, recap: Recap, options: ShareOptions, context: ShareContext,
        row: Comparison?, sentence: String?, highlight: String? = nil, days: [DayTotals] = []
    ) -> ShareCardContent? {
        if let result = facts.result {
            guard let row, row.id == result.comparisonID, row.shareOK, sentence != nil else { return nil }
        }
        let period = SharePlan.period(of: recap, today: context.today)
        let number = recap.number
        let wheelchair = number.usesWheelchair
        let showsFlights = options.showsFlights(on: facts) && number.flights > 0 && !wheelchair

        var content = ShareCardContent(headline: "")
        content.usesWheelchair = wheelchair
        if options.showName, let name = context.name, !name.isEmpty { content.eyebrows.append(name) }
        if options.showDate || period == .past { content.eyebrows.append(dateText(recap.period, context)) }
        if context.isExample { content.eyebrows.append(L10n.string("share.image.example")) }

        switch facts {
        case .number:
            let distance = distanceText(number.metres, context)
            content.headline = numberHeadline(distance, period)
            content.highlight = distance
            content.detail = wheelchair
                ? L10n.string("share.image.number.detail.wheelchair") : L10n.string("share.image.number.detail.foot")
            if wheelchair, number.wheelchairPushes > 0 {
                content.stats.append(pushes(number.wheelchairPushes, context))
            }
            if !wheelchair, number.steps > 0 { content.stats.append(steps(number.steps, context)) }
            if showsFlights { content.stats.append(flights(number.flights, context)) }
            content.photoID = context.photoRoles[recap.type == .week ? "weeklyNumber" : "dailyNumber"]

        case .comparison(let result):
            guard let row, let sentence else { return nil }
            content.headline = sentence
            content.highlight = highlight
            content.photoID = row.photoID
            if row.metric == .climb {
                content.detail = flightsDetail(number.flights, period)
            } else {
                content.detail = distanceDetail(
                    distanceText(result.covered.least.metres, context), period, wheelchair: wheelchair)
                if showsFlights { content.stats.append(flights(number.flights, context)) }
            }
            content.graphic = graphic(for: result, row: row, context)

        case .bestDay(let best, let metres):
            let names = best.map { weekday($0, context, short: false) }
            guard let first = names.first else { return nil }
            content.headline = names.count > 1
                ? L10n.string("share.image.bestDay.two", first, names[1])
                : L10n.string("share.image.bestDay.one", first)
            content.highlight = first
            // With two days, lime runs from the first name to the end of the second.
            if names.count > 1, let start = content.headline.range(of: first),
                let end = content.headline.range(of: names[1]), start.lowerBound < end.upperBound {
                content.highlight = String(content.headline[start.lowerBound..<end.upperBound])
            }
            let distance = distanceText(metres, context)
            content.detail = wheelchair
                ? L10n.string("share.image.bestDay.detail.wheelchair", distance)
                : L10n.string("share.image.bestDay.detail.foot", distance)
            let bars = days.map { day in
                let value = wheelchair ? day.wheelchairMetres : day.walkingRunningMetres
                return ShareDay(
                    name: weekday(day.day, context, short: true), valueText: distanceText(value, context), metres: value)
            }
            if !bars.isEmpty { content.graphic = .dayBars(bars) }

        case .poster(let result):
            let distance = distanceText(number.metres, context)
            if result != nil, let row, let sentence {
                content.headline = sentence
                content.highlight = highlight
                content.photoID = row.photoID ?? context.photoRoles["weeklyMarathon"]
            } else {
                content.headline = numberHeadline(distance, period)
                content.highlight = distance
                content.photoID = context.photoRoles["weeklyMarathon"]
            }
            content.stats.append(
                ShareStat(
                    value: distance,
                    label: wheelchair ? L10n.string("share.image.stat.pushed") : L10n.string("share.image.stat.onFoot")))
            if showsFlights { content.stats.append(flights(number.flights, context)) }
            if wheelchair, number.wheelchairPushes > 0 {
                content.stats.append(pushes(number.wheelchairPushes, context))
            }
            if case .bestDay(let best, _, _)? = recap.card(.bestDay)?.payload, let day = best.first {
                content.stats.append(
                    ShareStat(value: weekday(day, context, short: true), label: L10n.string("share.image.stat.bestDay")))
            }
        }
        return content
    }

    // MARK: Lines

    private static func numberHeadline(_ distance: String, _ period: SharePeriod) -> String {
        switch period {
        case .today, .todaySoFar: L10n.string("share.image.number.today", distance)
        case .thisWeek: L10n.string("share.image.number.week", distance)
        case .thisMonth: L10n.string("share.image.number.month", distance)
        case .past: L10n.string("share.image.number.past", distance)
        }
    }

    private static func distanceDetail(_ distance: String, _ period: SharePeriod, wheelchair: Bool) -> String {
        if wheelchair {
            return switch period {
            case .today: L10n.string("share.image.pushed.today", distance)
            case .todaySoFar: L10n.string("share.image.pushed.soFar", distance)
            case .thisWeek: L10n.string("share.image.pushed.week", distance)
            case .thisMonth: L10n.string("share.image.pushed.month", distance)
            case .past: L10n.string("share.image.pushed.past", distance)
            }
        }
        return switch period {
        case .today: L10n.string("share.image.foot.today", distance)
        case .todaySoFar: L10n.string("share.image.foot.soFar", distance)
        case .thisWeek: L10n.string("share.image.foot.week", distance)
        case .thisMonth: L10n.string("share.image.foot.month", distance)
        case .past: L10n.string("share.image.foot.past", distance)
        }
    }

    private static func flightsDetail(_ count: Int, _ period: SharePeriod) -> String? {
        guard count > 0 else { return nil }
        return switch period {
        case .today, .todaySoFar: L10n.string("share.image.flights.today", count)
        case .thisWeek: L10n.string("share.image.flights.week", count)
        case .thisMonth: L10n.string("share.image.flights.month", count)
        case .past: L10n.string("share.image.flights.past", count)
        }
    }

    // MARK: Totals

    private static func flights(_ count: Int, _ context: ShareContext) -> ShareStat {
        ShareStat(
            value: FactumFormat.count(count, locale: context.locale), label: L10n.string("share.image.stat.flights", count))
    }

    private static func steps(_ count: Int, _ context: ShareContext) -> ShareStat {
        ShareStat(value: FactumFormat.count(count, locale: context.locale), label: L10n.string("share.image.stat.steps", count))
    }

    private static func pushes(_ count: Int, _ context: ShareContext) -> ShareStat {
        ShareStat(value: FactumFormat.count(count, locale: context.locale), label: L10n.string("share.image.stat.pushes", count))
    }

    // MARK: Drawing

    private static func graphic(for result: ComparisonResult, row: Comparison, _ context: ShareContext) -> ShareGraphic {
        guard result.size.millimetres > 0 else { return .none }
        let ratio = Double(result.covered.least.millimetres) / Double(result.size.millimetres)
        if row.metric == .climb {
            let height = FactumFormat.height(result.covered.least.metres, units: context.units, locale: context.locale)
            return .rising(fraction: min(ratio, 1), label: L10n.string("share.image.about", height))
        }
        if row.deck == .space { return .vertical(up: true, label: distanceText(result.covered.least.metres, context)) }
        if row.deck == .deep { return .vertical(up: false, label: distanceText(result.covered.least.metres, context)) }
        switch row.kind {
        case "around":
            return .rings(laps: SharePlan.laps(result))
        case "race" where result.verdict.count <= 1:
            let fraction = result.verdict.kind == .almost ? min(ratio, 0.97) : min(ratio, 1)
            return .towards(
                fraction: fraction, start: L10n.string("share.image.start"),
                end: distanceText(result.size.metres, context))
        case "race", "across", "bridge":
            return .across(crossings: SharePlan.laps(result), label: distanceText(result.size.metres, context))
        default:
            return .none
        }
    }

    // MARK: Numbers and dates

    private static func distanceText(_ metres: Double, _ context: ShareContext) -> String {
        FactumFormat.distance(metres, units: context.units, locale: context.locale)
    }

    private static func noon(_ day: DayStamp, _ context: ShareContext) -> Date {
        day.startDate(timeZone: context.calendar.timeZone).addingTimeInterval(43_200)
    }

    private static func weekday(_ day: DayStamp, _ context: ShareContext, short: Bool) -> String {
        noon(day, context).formatted(
            Date.FormatStyle(locale: context.locale, timeZone: context.calendar.timeZone)
                .weekday(short ? .abbreviated : .wide))
    }

    private static func dateText(_ period: ActivityPeriod, _ context: ShareContext) -> String {
        let day = Date.FormatStyle(locale: context.locale, timeZone: context.calendar.timeZone)
            .weekday(.wide).day().month(.wide)
        guard period.first != period.last else { return noon(period.first, context).formatted(day) }
        #if canImport(Darwin)
        var range = Date.IntervalFormatStyle().day().month(.wide)
        range.locale = context.locale
        range.timeZone = context.calendar.timeZone
        return (noon(period.first, context)..<noon(period.last, context)).formatted(range)
        #else
        // Only for building and testing away from Apple platforms.
        return "\(period.first) to \(period.last)"
        #endif
    }
}
