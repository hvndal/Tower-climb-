import AppIntents
import FactumCore
import Foundation

struct WhatDidIDoTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.today.title"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let summary = SharedStore().todaySummary, summary.metres > 0 else {
            return .result(dialog: IntentDialog("intent.today.nothing"))
        }
        let distance = Measurement(value: summary.metres, unit: UnitLength.meters)
            .formatted(.measurement(width: .wide, usage: .road))
        let sentence = L10n.string("intent.today.distance", distance)
        return .result(dialog: IntentDialog(stringLiteral: sentence))
    }
}

struct StartRunIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.startRun.title"
    static let supportedModes: IntentModes = .foreground

    func perform() async throws -> some IntentResult {
        SharedStore().setPendingAction(.startRun)
        return .result()
    }
}

struct ShowDayIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.showDay.title"
    static let supportedModes: IntentModes = .foreground

    func perform() async throws -> some IntentResult {
        SharedStore().setPendingAction(.showDay)
        return .result()
    }
}

struct ShowWeekIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.showWeek.title"
    static let supportedModes: IntentModes = .foreground

    func perform() async throws -> some IntentResult {
        SharedStore().setPendingAction(.showWeek)
        return .result()
    }
}
