import FactumContent
import FactumCore
import Foundation
import Observation

/// Where the apps get their data. Views and features depend only on the FactumCore protocols.
@MainActor @Observable
final class AppEnvironment {
    let options: LaunchOptions
    /// True while the labelled example day is shown ("Not now" in onboarding, or `-factum.demo`).
    private(set) var isExample: Bool
    private(set) var health: any HealthDataSource
    let location: any LocationSource
    let store: any FactumStore
    let entitlements: any EntitlementSource
    let catalog: any ContentCatalog
    let shared = SharedStore()
    var calendar: CalendarContext
    var today: DayStamp

    init(options: LaunchOptions = .current) {
        let calendar = CalendarContext(calendar: .current)
        self.options = options
        self.calendar = calendar
        self.isExample = options.isDemo
        self.today = options.today ?? (options.isDemo ? ExampleData.today : calendar.day(of: Date()))

        // The system adapter owner replaces the non demo branches with the FactumSystem adapters,
        // and the in memory store with the SwiftData one.
        self.health = options.isDemo ? FakeHealthDataSource() : UnavailableHealthDataSource()
        self.location = options.isDemo || options.simulatedRun
            ? SimulatedLocationSource(timeScale: options.timeScale)
            : SimulatedLocationSource(authorization: .denied)
        self.store = InMemoryFactumStore(settings: UserSettings(
            installSeed: options.seed ?? UInt64.random(in: .min ... .max),
            onboardingDone: options.skipOnboarding
        ))
        self.entitlements = FakeEntitlementSource(options.forcePro ? Entitlement(plan: .yearly) : .free)

        let bundled = try? BundledCatalog.load()
        if let bundled, !bundled.comparisons.isEmpty {
            self.catalog = bundled
        } else {
            self.catalog = ExampleCatalog()
        }
    }

    func showExampleDay() {
        isExample = true
        health = FakeHealthDataSource()
        today = ExampleData.today
    }
}
