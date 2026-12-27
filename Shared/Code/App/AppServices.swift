import FactumContent
import FactumCore
import FactumSystem
import Foundation

/// The adapters behind the app model. `make` picks the real ones, or fakes for demo mode and the
/// simulated run. Tests and previews may build their own.
struct AppServices {
    var health: any HealthDataSource
    var location: any LocationSource
    var steps: any StepDistanceSource
    var recorder: any WorkoutRecording
    var store: any FactumStore
    var entitlements: any EntitlementSource
    var notifications: any NotificationScheduling
    var localState: any LocalStateStoring
    var catalog: any ContentCatalog
    var photos: PhotoManifest?
    var shared = SharedStore()
    var now: @Sendable () -> Date = { Date() }

    static func catalog() -> any ContentCatalog {
        if let bundled = try? BundledCatalog.load(), !bundled.comparisons.isEmpty { return bundled }
        return ExampleCatalog()
    }

    /// Everything in memory and made up. No permissions are asked.
    static func demo(options: LaunchOptions) -> AppServices {
        AppServices(
            health: DemoHealthDataSource(),
            location: SimulatedLocationSource(timeScale: options.timeScale),
            steps: NoStepDistanceSource(),
            recorder: NoopWorkoutRecorder(),
            store: InMemoryFactumStore(),
            entitlements: DemoEntitlementSource(options.forcePro ? Entitlement(plan: .yearly) : .free),
            notifications: RecordingNotificationScheduler(),
            localState: MemoryLocalStateStore(),
            catalog: catalog(),
            photos: try? PhotoManifest.load())
    }

    /// `onNotificationTap` runs when the person taps a recap notification, with when it was delivered.
    static func make(
        options: LaunchOptions, onNotificationTap: @escaping @Sendable (RecapType, Date) -> Void
    ) -> AppServices {
        if options.isDemo { return demo(options: options) }
        var services = demo(options: options)
        #if os(iOS) || os(watchOS)
        let health = HealthKitDataSource()
        services.health = health
        services.location = CoreLocationSource()
        services.steps = PedometerStepSource()
        services.recorder = HealthWorkoutRecorder(store: health.store)
        if let store = (try? SwiftDataStore.open()) ?? (try? SwiftDataStore.inMemory()) {
            services.store = store
        }
        services.entitlements = StoreKitEntitlementSource()
        services.localState = DefaultsLocalStateStore()
        #if os(iOS)
        services.notifications = SystemNotificationScheduler(onTap: onNotificationTap)
        #endif
        #endif
        if options.simulatedRun {
            services.location = SimulatedLocationSource(timeScale: options.timeScale)
            services.steps = NoStepDistanceSource()
            services.recorder = NoopWorkoutRecorder()
        }
        if options.forcePro { services.entitlements = DemoEntitlementSource(Entitlement(plan: .yearly)) }
        return services
    }
}
