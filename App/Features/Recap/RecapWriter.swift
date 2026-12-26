// The words on each recap card. Every line is one whole stored sentence; the only variables are
// names, numbers, dates and counts. No SwiftUI here, so it can be checked anywhere.

import FactumCore
import Foundation

/// The big number of card 1, and the parts of its sentence around it.
struct RecapHero: Equatable, Sendable {
    var before: String
    var value: Double
    var decimals: Int
    var unit: String?
    var after: String

    /// The number as it stands at `current`, while it counts up and when it has arrived.
    static func text(_ current: Double, decimals: Int, locale: Locale = .current) -> String {
        current.formatted(.number.precision(.fractionLength(0...decimals)).rounded(rule: .down).locale(locale))
    }
}

/// One of the three small numbers of the weekly share card.
struct RecapTotal: Hashable, Sendable {
    var value: String
    var label: String
}

struct RecapWords: Equatable, Sendable {
    /// Small text at the top left.
    var header: String
    /// The whole sentence. On a number card the number is in it.
    var headline: String
    /// The part of `headline` drawn in lime.
    var lime: String?
    var detail: String?
    /// "Figures as of ...", for numbers that can change.
    var footnote: String?
    var hero: RecapHero?
    var totals: [RecapTotal] = []

    /// The one sentence VoiceOver reads for the card.
    var spoken: String {
        ([headline, detail, footnote].compactMap(\.self) + totals.map { "\($0.value) \($0.label)." })
            .joined(separator: " ")
            .replacingOccurrences(of: "\n", with: " ")
    }
}

@MainActor
struct RecapWriter {
    var recap: Recap
    var settings: UserSettings
    var calendar: CalendarContext
    var moment: RecapMoment
    var row: (String) -> Comparison?
    var sentence: (FactumCore.ComparisonResult, LineVoice) -> String?
    /// Days with data, when this is the very first week and it is short.
    var firstDays: Int? = nil
    var locale: Locale = .current
    var bundle: Bundle = .main

    func words(for page: RecapPage) -> RecapWords {
        switch page.content {
        case .number(let summary): number(summary)
        case .comparison(let result): comparison(result, kind: page.kind ?? .forComparison)
        case .activity(let result): activity(result)
        case .busiestHour(let hour, let metres, _): busiestHour(hour, metres: metres)
        case .bestDay(let days, let metres, let share): bestDay(days, metres: metres, share: share)
        case .moverType(let type, let portion): moverType(type, portion: portion)
        case .share(let result): share(result)
        }
    }

    // MARK: Card 1

    private var variationNumber: Int {
        RecapAssembler.periodNumber(recap.type, first: recap.period.first, calendar: calendar)
    }

    private func variant(of count: Int, salt: UInt64) -> Int {
        1 + LineVariation.index(installSeed: settings.installSeed, periodNumber: variationNumber, salt: salt, count: count)
    }

    private var name: String? {
        let trimmed = settings.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    /// The opener with `RecapStory.numberMarker` where the distance goes.
    private func opener() -> String {
        let marker = RecapStory.numberMarker
        if recap.type == .week, let firstDays {
            let key = recap.number.usesWheelchair ? "recap.opener.week.first.wheels" : "recap.opener.week.first"
            return L10n.string(key, Int64(firstDays), count(firstDays), marker, bundle: bundle, locale: locale)
        }
        let soFar = moment == .soFar
        let stem: String
        let variants: Int
        switch recap.type {
        case .day:
            if moment == .earlier {
                let weekday = weekday(recap.period.first)
                if let name {
                    return L10n.string("recap.opener.day.earlier.named.1", name, marker, weekday, bundle: bundle, locale: locale)
                }
                return L10n.string("recap.opener.day.earlier.anon.1", marker, weekday, bundle: bundle, locale: locale)
            }
            stem = soFar ? "day.sofar" : moment == .yesterday ? "day.yesterday" : "day.today"
            variants = moment == .current ? 8 : 2
        case .week:
            stem = soFar ? "week.sofar" : "week.done"
            variants = soFar ? 1 : 2
        case .month:
            stem = soFar ? "month.sofar" : "month.done"
            variants = 1
        }
        let index = variant(of: variants, salt: 1)
        if let name {
            return L10n.string("recap.opener.\(stem).named.\(index)", name, marker, bundle: bundle, locale: locale)
        }
        return L10n.string("recap.opener.\(stem).anon.\(index)", marker, bundle: bundle, locale: locale)
    }

    private func number(_ summary: NumberSummary) -> RecapWords {
        let shown = distance(summary.metres)
        let split = RecapStory.split(number: shown)
        let template = opener()
        let parts = RecapStory.split(headline: template)
        let value = numberValue(summary.metres)
        let hero = RecapHero(
            before: parts.before, value: value.value, decimals: value.decimals,
            unit: split.unit.map { $0 + parts.punctuation } ?? (parts.punctuation.isEmpty ? nil : parts.punctuation),
            after: parts.after)
        return RecapWords(
            header: periodTitle, headline: template.replacingOccurrences(of: RecapStory.numberMarker, with: shown),
            lime: nil, detail: numberDetail(summary), footnote: nil, hero: hero)
    }

    /// The number without its unit, in the unit `FactumFormat.distance` picks.
    private func numberValue(_ metres: Double) -> (value: Double, decimals: Int) {
        let value = max(0, metres)
        if FactumFormat.usesMiles(settings.units, locale: locale) {
            let miles = value / 1609.344
            return miles < 0.1 ? (value / 0.3048, 0) : (miles, 1)
        }
        return value < 1000 ? (value, 0) : (value / 1000, 1)
    }

    private func numberDetail(_ summary: NumberSummary) -> String {
        let weekOver = recap.type == .week && moment != .soFar
        if summary.usesWheelchair {
            let pushes = summary.wheelchairPushes
            guard pushes > 0 else { return L10n.string("recap.number.wheels", bundle: bundle, locale: locale) }
            let key = weekOver ? "recap.number.week.pushes" : "recap.number.pushes"
            return L10n.string(key, Int64(pushes), count(pushes), bundle: bundle, locale: locale)
        }
        let steps = summary.steps
        let flights = summary.flights
        if steps > 0, flights > 0 {
            let key = weekOver ? "recap.number.week.both" : "recap.number.both"
            return L10n.string(key, Int64(flights), count(steps), count(flights), bundle: bundle, locale: locale)
        }
        if steps > 0 {
            let key = weekOver ? "recap.number.week.steps" : "recap.number.steps"
            return L10n.string(key, Int64(steps), count(steps), bundle: bundle, locale: locale)
        }
        // Never "0 flights".
        if flights > 0 {
            return L10n.string("recap.number.flights", Int64(flights), count(flights), bundle: bundle, locale: locale)
        }
        return L10n.string("recap.number.foot", bundle: bundle, locale: locale)
    }

    // MARK: Comparisons

    private func comparison(_ result: FactumCore.ComparisonResult, kind: RecapCardKind) -> RecapWords {
        let header: String
        switch kind {
        case .twist: header = L10n.string("recap.header.twist", bundle: bundle, locale: locale)
        case .climb: header = L10n.string("recap.header.climb", bundle: bundle, locale: locale)
        case .oddOne: header = L10n.string("recap.header.odd", bundle: bundle, locale: locale)
        default: header = L10n.string("recap.bridge.\(variant(of: 6, salt: 2))", bundle: bundle, locale: locale)
        }
        let row = row(result.comparisonID)
        var words = RecapWords(header: header, headline: sentence(result, .you) ?? "")
        words.lime = lime(in: words.headline, id: result.comparisonID)
        words.footnote = row?.asOf.map { L10n.string("recap.as_of", asOfText($0), bundle: bundle, locale: locale) }

        let climbs = kind == .twist || kind == .climb
        let passed = result.verdict.count == 1
            && (result.verdict.kind == .moreThan || (result.verdict.kind == .times && result.covered.least > result.size))

        if kind == .twist, result.comparisonID == "colosseum_height",
            recap.card(.forComparison)?.payload.comparisonResult?.comparisonID == "colosseum_lap",
            result.verdict.count == 1, result.verdict.kind == .about || result.verdict.kind == .times {
            // "Its" is the Colosseum of the card before.
            let form = result.verdict.kind == .about ? "about" : "full"
            words.headline = L10n.string("recap.twist.colosseum.\(form)", bundle: bundle, locale: locale)
            words.lime = L10n.string("recap.twist.colosseum.\(form).lime", bundle: bundle, locale: locale)
        }

        if climbs {
            let flights = recap.number.flights
            let height = height(result.covered.least.metres)
            if passed, result.comparisonID == "golden_gate_tower_height" || result.comparisonID == "tokyo_tower_height" {
                let key = "recap.climb.topped.\(result.comparisonID)"
                words.headline = L10n.string("\(key)", bundle: bundle, locale: locale)
                words.lime = L10n.string("\(key).lime", bundle: bundle, locale: locale)
                words.detail = L10n.string(
                    "\(key).detail", Int64(flights), count(flights), height, self.height(result.size.metres),
                    bundle: bundle, locale: locale)
            } else {
                words.detail = L10n.string(
                    "recap.climb.detail", Int64(flights), count(flights), height, bundle: bundle, locale: locale)
            }
            return words
        }

        if passed, result.comparisonID == "zoo_elephant_day" || result.comparisonID == "zoo_elephant_week" {
            let wheels = recap.number.usesWheelchair ? ".wheels" : ""
            words.headline = L10n.string("recap.odd.elephant\(wheels)", bundle: bundle, locale: locale)
            words.lime = L10n.string("recap.odd.elephant\(wheels).lime", bundle: bundle, locale: locale)
            let extra = distance(result.covered.least.metres - result.size.metres)
            let period = result.comparisonID == "zoo_elephant_week" ? "week" : "day"
            words.detail = L10n.string(
                "recap.odd.elephant.\(period)", extra, distance(result.size.metres), bundle: bundle, locale: locale)
            return words
        }

        guard let row else { return words }
        let drawing = RecapStory.drawing(for: row, result: result)
        if result.verdict.kind == .almost, case .around = drawing, result.verdict.count > 1 {
            let whole = result.verdict.count - 1
            words.detail = capitalized(
                L10n.string("recap.laps.almost", Int64(whole), countWord(whole), bundle: bundle, locale: locale))
        } else if result.verdict.kind == .almost, case .towards = drawing {
            words.detail = L10n.string(
                "recap.towards.percent", percent(RecapStory.fraction(result)), bundle: bundle, locale: locale)
        } else {
            words.detail = rowDetail(row)
        }
        return words
    }

    /// The row's own short line. Nil when it has none in this language.
    func rowDetail(_ row: Comparison) -> String? {
        let key = ComparisonKeys.detail(row.id)
        let missing = "\u{F001}"
        let text = bundle.localizedString(forKey: key, value: missing, table: nil)
        if text != missing, text != key { return text }
        let english = (bundle.preferredLocalizations.first ?? "en").hasPrefix("en")
        return english && !row.detail.isEmpty ? row.detail : nil
    }

    private func lime(in text: String, id: String) -> String? {
        let key = "recap.lime.\(id)"
        let missing = "\u{F001}"
        let stored = bundle.localizedString(forKey: key, value: missing, table: nil)
        var names: [String] = []
        if stored != missing, stored != key { names.append(stored) }
        if let subject = row(id)?.subject { names.append(subject) }
        return RecapStory.lime(in: text, names: names)
    }

    private func activity(_ result: FactumCore.ComparisonResult) -> RecapWords {
        let swim = row(result.comparisonID)?.metric == .swim
        let header = swim
            ? L10n.string("recap.header.swim", bundle: bundle, locale: locale)
            : L10n.string("recap.header.ride", bundle: bundle, locale: locale)
        let headline = sentence(result, .you) ?? ""
        let moved = distance(result.covered.least.metres)
        let detail = swim
            ? L10n.string("recap.activity.swim", moved, bundle: bundle, locale: locale)
            : L10n.string("recap.activity.ride", moved, bundle: bundle, locale: locale)
        return RecapWords(header: header, headline: headline, lime: lime(in: headline, id: result.comparisonID), detail: detail)
    }

    // MARK: The other cards

    private func busiestHour(_ hour: Int, metres: Double) -> RecapWords {
        let time = hourName(hour)
        var words = RecapWords(
            header: L10n.string("recap.header.hours", bundle: bundle, locale: locale),
            headline: L10n.string("recap.hour.headline", time, bundle: bundle, locale: locale),
            lime: L10n.string("recap.hour.lime", time, bundle: bundle, locale: locale))
        let inHour = distance(metres)
        words.detail = L10n.string("recap.hour.detail", inHour, bundle: bundle, locale: locale)
        // The same hour against card 2's place: "On its own, almost four laps."
        guard let main = recap.card(.forComparison)?.payload.comparisonResult, let row = row(main.comparisonID),
            row.kind == "around"
        else { return words }
        let verdict = ComparisonEvaluator().verdict(for: row, covered: LengthRange(personMetres: metres))
        guard verdict.count > 1 else { return words }
        let laps = Int64(verdict.count)
        let word = countWord(verdict.count)
        switch verdict.kind {
        case .almost:
            words.detail = L10n.string("recap.hour.almost", laps, inHour, word, bundle: bundle, locale: locale)
        case .times:
            words.detail = L10n.string("recap.hour.times", laps, inHour, word, bundle: bundle, locale: locale)
        case .moreThan:
            words.detail = L10n.string("recap.hour.more", laps, inHour, word, bundle: bundle, locale: locale)
        case .about, .none:
            break
        }
        return words
    }

    private func bestDay(_ days: [DayStamp], metres: Double, share: Double) -> RecapWords {
        let header = L10n.string("recap.header.best", bundle: bundle, locale: locale)
        let first = weekday(days[0])
        if days.count > 1 {
            let second = weekday(days[1])
            let headline = L10n.string("recap.best.two", first, second, bundle: bundle, locale: locale)
            var lime: String? = first
            if let start = headline.range(of: first), let end = headline.range(of: second),
                start.lowerBound < end.upperBound {
                lime = String(headline[start.lowerBound..<end.upperBound])
            }
            return RecapWords(
                header: header, headline: headline, lime: lime,
                detail: L10n.string("recap.best.detail.two", distance(metres), bundle: bundle, locale: locale))
        }
        return RecapWords(
            header: header, headline: L10n.string("recap.best.one", first, bundle: bundle, locale: locale), lime: first,
            detail: L10n.string("recap.best.detail", distance(metres), percent(share), bundle: bundle, locale: locale))
    }

    private func moverType(_ type: MoverType, portion: Double?) -> RecapWords {
        let key = "recap.type.\(type.rawValue)"
        return RecapWords(
            header: L10n.string("recap.header.type", bundle: bundle, locale: locale),
            headline: L10n.string("\(key).headline", bundle: bundle, locale: locale),
            lime: L10n.string("\(key).lime", bundle: bundle, locale: locale),
            detail: portion.map { L10n.string("\(key).detail", percent($0), bundle: bundle, locale: locale) })
    }

    // MARK: The last card

    private func share(_ result: FactumCore.ComparisonResult?) -> RecapWords {
        let moved = distance(recap.number.metres)
        var words = RecapWords(header: periodTitle, headline: "")
        if let result, let text = sentence(result, .me) {
            words.headline = text
            words.lime = lime(in: text, id: result.comparisonID)
        } else {
            words.headline = L10n.string("recap.share.moved", moved, bundle: bundle, locale: locale)
        }
        // The share card carries the whole date: "Tuesday 22 December".
        if recap.type == .day { words.header = longDay(recap.period.first) }
        let wheels = recap.number.usesWheelchair
        switch recap.type {
        case .day:
            switch moment {
            case .soFar, .current:
                words.detail = wheels
                    ? L10n.string("recap.share.wheels.today", moved, bundle: bundle, locale: locale)
                    : L10n.string("recap.share.foot.today", moved, bundle: bundle, locale: locale)
            case .yesterday:
                words.detail = wheels
                    ? L10n.string("recap.share.wheels.yesterday", moved, bundle: bundle, locale: locale)
                    : L10n.string("recap.share.foot.yesterday", moved, bundle: bundle, locale: locale)
            case .earlier:
                let day = weekday(recap.period.first)
                words.detail = wheels
                    ? L10n.string("recap.share.wheels.day", moved, day, bundle: bundle, locale: locale)
                    : L10n.string("recap.share.foot.day", moved, day, bundle: bundle, locale: locale)
            }
        case .week:
            words.totals = totals(moved: moved)
        case .month:
            if moment == .soFar || moment == .current {
                words.detail = wheels
                    ? L10n.string("recap.share.wheels.month", moved, bundle: bundle, locale: locale)
                    : L10n.string("recap.share.foot.month", moved, bundle: bundle, locale: locale)
            } else {
                words.detail = wheels
                    ? L10n.string("recap.share.wheels.past", moved, bundle: bundle, locale: locale)
                    : L10n.string("recap.share.foot.past", moved, bundle: bundle, locale: locale)
            }
        }
        return words
    }

    private func totals(moved: String) -> [RecapTotal] {
        let number = recap.number
        let label = number.usesWheelchair
            ? L10n.string("recap.share.total.distance", bundle: bundle, locale: locale)
            : L10n.string("recap.share.total.foot", bundle: bundle, locale: locale)
        var totals = [RecapTotal(value: moved, label: label)]
        if number.usesWheelchair, number.wheelchairPushes > 0 {
            totals.append(RecapTotal(
                value: count(number.wheelchairPushes),
                label: L10n.string("recap.share.total.pushes", Int64(number.wheelchairPushes), bundle: bundle, locale: locale)))
        } else if !number.usesWheelchair, number.flights > 0 {
            totals.append(RecapTotal(
                value: count(number.flights),
                label: L10n.string("recap.share.total.flights", Int64(number.flights), bundle: bundle, locale: locale)))
        }
        if case .bestDay(let days, _, _)? = recap.card(.bestDay)?.payload, let day = days.first {
            totals.append(RecapTotal(
                value: shortWeekday(day), label: L10n.string("recap.share.total.bestday", bundle: bundle, locale: locale)))
        }
        return totals
    }

    // MARK: System formatters

    func distance(_ metres: Double) -> String {
        FactumFormat.distance(metres, units: settings.units, locale: locale)
    }

    private func height(_ metres: Double) -> String {
        FactumFormat.height(metres, units: settings.units, locale: locale)
    }

    private func count(_ value: Int) -> String {
        FactumFormat.count(value, locale: locale)
    }

    /// "four" or "12", following the language of the sentence.
    private func countWord(_ value: Int) -> String {
        let language = bundle.preferredLocalizations.first ?? locale.identifier
        return CountPhrasers.phraser(for: language)
            .phrase(CountContext(count: value, countsTimes: false, locale: locale))
    }

    private func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased(with: locale) + text.dropFirst()
    }

    private func percent(_ share: Double) -> String {
        min(max(share, 0), 1)
            .formatted(.percent.precision(.fractionLength(0)).rounded(rule: .down).locale(locale))
    }

    private func date(_ day: DayStamp) -> Date {
        day.startDate(timeZone: calendar.timeZone).addingTimeInterval(43_200)
    }

    private var dateStyle: Date.FormatStyle {
        var style = Date.FormatStyle()
        style.locale = locale
        style.timeZone = calendar.timeZone
        return style
    }

    func weekday(_ day: DayStamp) -> String { date(day).formatted(dateStyle.weekday(.wide)) }

    func shortWeekday(_ day: DayStamp) -> String { date(day).formatted(dateStyle.weekday(.abbreviated)) }

    private func longDay(_ day: DayStamp) -> String {
        date(day).formatted(dateStyle.weekday(.wide).day().month(.wide))
    }

    /// "Tuesday", "14 to 20 December" or "December".
    var periodTitle: String {
        switch recap.type {
        case .day:
            return moment == .earlier ? longDay(recap.period.first) : weekday(recap.period.first)
        case .week:
            var style = Date.IntervalFormatStyle()
            style.locale = locale
            style.timeZone = calendar.timeZone
            return (date(recap.period.first)..<date(recap.period.last)).formatted(style.day().month(.wide))
        case .month:
            return date(recap.period.first).formatted(dateStyle.month(.wide))
        }
    }

    /// "6 pm", or "18:00" on a 24 hour clock, from the system's clock style.
    func hourName(_ hour: Int) -> String {
        var style = Date.FormatStyle()
        style.locale = locale
        style.timeZone = .gmt
        let date = Date(timeIntervalSinceReferenceDate: Double(hour) * 3600)
        let short = date.formatted(style.hour())
        // A bare "18" does not read as a time.
        return short.allSatisfy(\.isNumber) ? date.formatted(style.hour().minute()) : short
    }

    /// The content stores "August 2026" or "2025".
    private func asOfText(_ stored: String) -> String {
        let parts = stored.split(separator: " ")
        let months = [
            "january", "february", "march", "april", "may", "june", "july", "august", "september", "october",
            "november", "december",
        ]
        guard parts.count == 2, let month = months.firstIndex(of: parts[0].lowercased()), let year = Int(parts[1])
        else { return stored }
        let day = DayStamp(year: year, month: month + 1, day: 15)
        return date(day).formatted(dateStyle.month(.wide).year())
    }
}
