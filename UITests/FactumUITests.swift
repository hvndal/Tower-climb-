import XCTest

final class FactumUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-factum.demo", "-factum.skipOnboarding", "-factum.reset", "-factum.today", "2026-12-22", "-factum.seed", "1"]
        app.launch()
        return app
    }

    @MainActor
    private func attachScreenshot(_ name: String, of app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testDemoTodayAndTabs() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["today.distance"].waitForExistence(timeout: 30))
        attachScreenshot("01-today", of: app)

        app.tabBars.buttons["Go"].tap()
        XCTAssertTrue(app.buttons["go.start"].waitForExistence(timeout: 10))
        attachScreenshot("02-go", of: app)

        app.tabBars.buttons["Collection"].tap()
        XCTAssertTrue(app.staticTexts["collection.empty"].waitForExistence(timeout: 10))
        attachScreenshot("03-collection", of: app)
    }
}
