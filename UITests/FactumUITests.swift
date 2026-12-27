import XCTest

/// Drives every screen in demo mode and keeps a screenshot of each. Run on a large and a small
/// iPhone by the build workflow, at the default text size here and at the largest below.
class ScreenshotTests: FactumUITestCase {
    func testOnboardingAndFirstReveal() {
        launch(onboarding: true, history: false)
        guard require("onboarding.connect", timeout: 30), require("onboarding.notNow") else { return }
        shot("01-onboarding")
        auditText("01-onboarding")
        tap("onboarding.connect")
        wait(1.5)
        shot("02-first-reveal")

        // Whatever onboarding shows next, move on until the app itself is there.
        for step in 0..<12 {
            if element("today.distance").exists, !element("today.reveal").exists,
                !element("onboarding.continue").exists, !element("onboarding.notifications.skip").exists {
                break
            }
            if element("onboarding.notifications.skip").exists {
                shot("03-onboarding-notifications")
                tap("onboarding.notifications.skip")
            } else if element("onboarding.continue").exists {
                shot("03-onboarding-step-\(step)")
                tap("onboarding.continue")
            } else {
                tap(x: 0.5, y: 0.4)
            }
            wait(1.5)
        }
        require("today.distance")
        shot("04-after-onboarding")
    }

    func testNotNowOpensTheExampleDay() {
        launch(onboarding: true, history: false)
        guard require("onboarding.notNow", timeout: 30) else { return }
        tap("onboarding.notNow")
        settleToday()
        require("today.exampleLabel")
        shot("05-not-now-example-day")
    }

    func testTodayRevealAndRest() {
        launch(history: false)
        if element("today.reveal").waitForExistence(timeout: 40) {
            // The button is there while the day still loads. The words are not.
            require("today.headline", timeout: 30)
            shot("06-reveal-number")
            wait(2)
            // By itself at the default size; large text waits for a tap.
            if textSize == .largest, element("today.reveal").exists { element("today.reveal").tap() }
            wait(1)
            shot("07-reveal-comparison")
            finishReveal()
        } else {
            XCTFail("the reveal did not play (\"today.reveal\")")
        }
        guard require("today.distance") else { return }
        require("today.headline")
        require("today.exampleLabel")
        wait(1)
        shot("08-today")
        auditText("08-today")
        app.swipeUp()
        wait(1)
        shot("09-today-story")
        if tap("today.addWidget") {
            require("widgetguide", timeout: 5)
            wait(1)
            shot("10-widget-guide")
        }
    }

    func testYourDayCards() {
        launch()
        settleToday()
        guard tap("today.openDay") else { return }
        let seen = walkRecap(label: "day", number: 10)
        assertCards(seen, ["yourNumber", "forComparison", "detail", "twist", "share"])
        for identifier in ["share.share", "share.all", "share.myPhoto", "share.save", "share.edit"] {
            require(identifier, timeout: 5)
        }
        auditText("14-day-share")
        tap("recap.close")
        require("today.distance")
    }

    func testYourWeekCards() {
        launch()
        settleToday()
        guard tap("today.openWeek") else { return }
        let seen = walkRecap(label: "week", number: 20)
        assertCards(seen, ["yourWeek", "forComparison", "bestDay", "climb", "yourType", "oddOne", "share"])
    }

    /// The simulated 5.36 km run, 20 times faster than life: about 100 seconds. It passes the
    /// feats at 1.0, 1.9, 2.7, 3.4 and 5.3 km.
    func testSimulatedRunToFinish() {
        launch(history: false, extra: ["-factum.simulatedRun", "-factum.timeScale", "20"])
        settleToday()
        tapTab("tab.go")
        guard require("go.start") else { return }
        shot("40-go-start")
        auditText("40-go-start")
        tap("go.start")
        guard require("go.distance") else { return }
        shot("41-cruising")

        var hits = 0
        var countdowns = 0
        var inHit = false
        var inCountdown = false
        // Screenshots at the largest text are slow enough to eat minutes of this.
        let deadline = Date().addingTimeInterval(320)
        while hits < 5, Date() < deadline {
            let countdown = element("go.countdown").exists
            if countdown, !inCountdown {
                countdowns += 1
                // The number flips over first.
                wait(0.8)
                shot("42-so-close-\(countdowns)")
            }
            inCountdown = countdown
            let hit = element("go.hit").exists
            if hit, !inHit {
                hits += 1
                // The photo lights up first.
                wait(1.2)
                shot("43-hit-\(hits)")
            }
            inHit = hit
            wait(0.3)
        }
        XCTAssertEqual(
            hits, 5,
            "hit screens seen (\"go.hit\" must stay 4 seconds of wall time), countdowns seen: \(countdowns)")
        XCTAssertGreaterThanOrEqual(countdowns, 4, "\"go.countdown\" was not seen before each feat")

        // Pausing is only safe now: a paused run loses the simulated metres.
        if tap("go.pause") {
            wait(1)
            shot("44-paused")
        }
        guard require("go.end") else { return }
        element("go.end").press(forDuration: 3)
        guard require("go.summary", timeout: 30) else { return }
        wait(3)
        shot("45-finish")
        auditText("45-finish")
        if require("go.summary.headline", timeout: 5) {
            let headline = element("go.summary.headline").label
            XCTAssertTrue(
                headline.localizedCaseInsensitiveContains("five") || headline.contains("5"),
                "finish headline does not say five feats: \(headline)")
        }
        app.swipeUp()
        wait(1)
        shot("46-finish-scrolled")
        if tap("go.summary.done") {
            tapTab("tab.collection")
            require("collection.item")
            shot("47-collection-after-run")
        }
    }

    /// Demo mode counts its own reveal as the person's, so the Collection is only empty for someone
    /// who said "Not now": nothing of the example day is theirs.
    func testEmptyCollection() {
        launch(onboarding: true, history: false, demo: false)
        guard require("onboarding.notNow", timeout: 30) else { return }
        tap("onboarding.notNow")
        settleToday()
        tapTab("tab.collection")
        require("collection.empty")
        shot("50-collection-empty")
    }

    func testCollectionAndDetail() {
        launch()
        settleToday()
        tapTab("tab.collection")
        guard require("collection.item") else { return }
        shot("51-collection")
        auditText("51-collection")
        app.swipeUp()
        wait(1)
        shot("52-collection-scrolled")
        app.swipeDown()
        wait(1)
        if tap("collection.item") {
            require("collection.detail")
            wait(1)
            shot("53-collection-detail")
        }
    }

    func testSettings() {
        launch()
        settleToday()
        guard openSettings() else { return }
        shot("60-settings")
        auditText("60-settings")
        for page in 1...4 {
            app.swipeUp()
            wait(0.5)
            shot("\(60 + page)-settings-\(page)")
        }
    }

    func testPaywall() {
        launch()
        settleToday()
        guard openSettings(), tap("settings.pro"), require("paywall.screen") else { return }
        wait(2)
        shot("70-paywall")
        auditText("70-paywall")
        // Visible at once, not after scrolling or a delay.
        XCTAssertTrue(element("paywall.close").isHittable, "the close button must be visible at once")
        app.swipeUp()
        wait(0.5)
        shot("71-paywall-scrolled")
        for identifier in ["paywall.plan.yearly", "paywall.restore"] {
            XCTAssertTrue(element(identifier).exists || scroll(to: identifier) != nil, "no \"\(identifier)\"")
        }
        if element("paywall.close").isHittable { tap("paywall.close") }
    }
}

/// The same flows at the largest accessibility text size.
final class LargestTextScreenshotTests: ScreenshotTests {
    override var textSize: TextSize { .largest }
}
