import XCTest

/// Screenshots in German, Finnish, Japanese, Arabic, Hindi and Punjabi. Each test is skipped until
/// that language is complete (then it is in the generated catalog). The build workflow runs these on
/// the small iPhone only, where text has the least room and right to left matters most.
final class LanguageScreenshotTests: FactumUITestCase {
    func testGerman() throws { try tour("de", "de_DE") }
    func testFinnish() throws { try tour("fi", "fi_FI") }
    func testJapanese() throws { try tour("ja", "ja_JP") }
    func testArabic() throws { try tour("ar", "ar_AE") }
    func testHindi() throws { try tour("hi", "hi_IN") }
    func testPunjabi() throws { try tour("pa", "pa_IN") }

    private func tour(_ code: String, _ locale: String) throws {
        guard let catalog = StringCatalog.load() else {
            return XCTFail("Shared/Resources/Localizable.xcstrings not readable; run scripts/build_strings.py")
        }
        try XCTSkipUnless(catalog.languages.contains(code), "\(code) is not complete yet")
        language = code

        launch(onboarding: true, history: false, locale: locale)
        if require("onboarding.connect", timeout: 30) {
            // The words and buttons fade in.
            wait(2)
            shot("01-onboarding")
            assertNoEnglish("onboarding")
            auditText("01-onboarding")
        }

        launch(locale: locale)
        settleToday()
        shot("08-today")
        assertNoEnglish("today")
        auditText("08-today")
        if tap("today.openDay") {
            walkRecap(label: "day", number: 10)
            assertNoEnglish("share card")
            tap("recap.close")
        }
        if tap("today.openWeek") {
            walkRecap(label: "week", number: 20)
            tap("recap.close")
        }
        tapTab("tab.collection")
        if require("collection.item") {
            shot("51-collection")
            assertNoEnglish("collection")
        }
        if openSettings() {
            shot("60-settings")
            assertNoEnglish("settings")
            auditText("60-settings")
            if tap("settings.pro"), require("paywall.screen") {
                wait(2)
                shot("70-paywall")
                assertNoEnglish("paywall")
                auditText("70-paywall")
            }
        }

        // As far as the first hit: the countdown and the celebration are the long sentences.
        launch(history: false, locale: locale, extra: ["-factum.simulatedRun", "-factum.timeScale", "20"])
        settleToday()
        tapTab("tab.go")
        guard require("go.start") else { return }
        shot("40-go-start")
        tap("go.start")
        guard require("go.distance") else { return }
        if require("go.countdown", timeout: 60) {
            shot("42-so-close")
            assertNoEnglish("live run")
            auditText("42-so-close")
        }
        if require("go.hit", timeout: 60) {
            wait(1.2)
            shot("43-hit")
        }
        if tap("go.pause") { shot("44-paused") }
        element("go.end").press(forDuration: 3)
        if require("go.summary", timeout: 30) {
            wait(2)
            shot("45-finish")
            assertNoEnglish("finish")
        }
    }
}
