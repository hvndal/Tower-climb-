import AppIntents
import FactumCore
import Foundation

extension Notification.Name {
    /// Posted on the main thread after an intent stored a `SharedStore.PendingAction`, for when the
    /// app is already in front and its scene phase does not change.
    static let factumPendingAction = Notification.Name("tech.mander.factum.pendingAction")
}

/// "What did I do today in Factum": today's distance and the stored sentence. It reads only what the
/// app stored, so it opens nothing and queries no Health data.
struct WhatDidIDoTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.today.title"
    static let description = IntentDescription("intent.today.description")
    /// The answer is health data: a locked device asks to be unlocked first.
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let answer = Self.answer(TodayContent.load())
        return .result(dialog: IntentDialog("\(answer)"))
    }

    static func answer(_ content: TodayContent, locale: Locale = .current) -> String {
        guard let summary = content.summary else { return L10n.string("intent.today.nothing") }
        // Made up data is never read out as the person's own.
        if summary.isExample { return L10n.string("intent.today.example") }
        guard summary.metres > 0 else { return content.headline ?? L10n.string("intent.today.nothing") }
        let distance = spokenDistance(summary.metres, units: summary.units ?? .automatic, locale: locale)
        guard let headline = content.headline else { return L10n.string("intent.today.distance", distance) }
        return L10n.string("intent.today.sentence", distance, headline)
    }

    /// "5.2 kilometres" or "3.2 miles": the unit in full, rounded down like every distance shown.
    private static func spokenDistance(_ metres: Double, units: UnitsPreference, locale: Locale) -> String {
        let miles = FactumFormat.usesMiles(units, locale: locale)
        // Short distances are whole metres or feet, as on screen.
        if miles ? metres < 160.9344 : metres < 1000 {
            return FactumFormat.countdown(metres.rounded(.down), units: units, locale: locale, spoken: true)
        }
        let value = Measurement(value: miles ? metres / 1609.344 : metres / 1000, unit: miles ? UnitLength.miles : .kilometers)
        let number = FloatingPointFormatStyle<Double>(locale: locale)
            .precision(.fractionLength(0...1))
            .rounded(rule: .down)
        return value.formatted(.measurement(width: .wide, usage: .asProvided, numberFormatStyle: number).locale(locale))
    }
}

// The three below open the app. Each runs first and is brought forward afterwards, so the action
// is already stored when the app looks for it.

struct StartRunIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.startRun.title"
    static let description = IntentDescription("intent.startRun.description")
    static let supportedModes: IntentModes = [.background, .foreground(.deferred)]

    @MainActor
    func perform() async throws -> some IntentResult {
        ask(.startRun)
        return .result()
    }
}

struct ShowDayIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.showDay.title"
    static let description = IntentDescription("intent.showDay.description")
    static let supportedModes: IntentModes = [.background, .foreground(.deferred)]

    @MainActor
    func perform() async throws -> some IntentResult {
        ask(.showDay)
        return .result()
    }
}

struct ShowWeekIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.showWeek.title"
    static let description = IntentDescription("intent.showWeek.description")
    static let supportedModes: IntentModes = [.background, .foreground(.deferred)]

    @MainActor
    func perform() async throws -> some IntentResult {
        ask(.showWeek)
        return .result()
    }
}

@MainActor
private func ask(_ action: SharedStore.PendingAction) {
    SharedStore().setPendingAction(action)
    NotificationCenter.default.post(name: .factumPendingAction, object: nil)
}
