import FactumContent
import FactumCore
import Testing

@testable import Factum

@MainActor
@Suite struct AppSmokeTests {
    @Test func demoEnvironmentHasAnExampleDay() async throws {
        let environment = AppEnvironment(options: LaunchOptions(arguments: ["-factum.demo"]))
        let snapshot = try await environment.health.snapshot(for: .day(environment.today), calendar: environment.calendar)
        #expect(environment.isExample)
        #expect(snapshot.walkingRunningMetres == 5200)
    }

    @Test func bundledCatalogLoadsInTheApp() throws {
        _ = try BundledCatalog.load()
    }

    @Test func stringCatalogIsBundled() {
        #expect(L10n.string("tab.today") != "tab.today")
    }
}
