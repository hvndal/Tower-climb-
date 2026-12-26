import AppIntents

/// Siri phrases. Each first phrase is the key in `Localization/en/shortcuts.json`; keep the two
/// lists identical so translations are picked up.
struct FactumShortcuts: AppShortcutsProvider {
    static let shortcutTileColor = ShortcutTileColor.lime

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: WhatDidIDoTodayIntent(),
            phrases: ["What did I do today in \(.applicationName)"],
            shortTitle: "intent.today.title",
            systemImageName: "sun.max"
        )
        AppShortcut(
            intent: StartRunIntent(),
            phrases: ["Start a run in \(.applicationName)"],
            shortTitle: "intent.startRun.title",
            systemImageName: "figure.run"
        )
        AppShortcut(
            intent: ShowDayIntent(),
            phrases: ["Show my day in \(.applicationName)"],
            shortTitle: "intent.showDay.title",
            systemImageName: "calendar"
        )
        AppShortcut(
            intent: ShowWeekIntent(),
            phrases: ["Show my week in \(.applicationName)"],
            shortTitle: "intent.showWeek.title",
            systemImageName: "calendar.badge.clock"
        )
    }
}
