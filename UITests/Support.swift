import UIKit
import XCTest

// Helpers shared by the UI tests. Identifiers are listed in IDENTIFIERS.md.

enum TextSize: String {
    case standard = "default"
    case largest = "largest"

    /// Launch arguments that set the app's Dynamic Type size.
    @MainActor var arguments: [String] {
        switch self {
        case .standard: []
        case .largest:
            ["-UIPreferredContentSizeCategoryName", UIContentSizeCategory.accessibilityExtraExtraExtraLarge.rawValue]
        }
    }
}

/// The generated string catalog, read from the checkout (the simulator shares the Mac's files).
/// It holds a language only when `scripts/build_strings.py` found it complete.
struct StringCatalog {
    /// key, then language, then the text. Plural entries are left out.
    let strings: [String: [String: String]]
    let languages: Set<String>

    static func load() -> StringCatalog? {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appendingPathComponent("Shared/Resources/Localizable.xcstrings")
        guard let data = try? Data(contentsOf: file),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let entries = json["strings"] as? [String: Any]
        else { return nil }
        var strings: [String: [String: String]] = [:]
        var languages: Set<String> = []
        for (key, entry) in entries {
            guard let localizations = (entry as? [String: Any])?["localizations"] as? [String: Any] else { continue }
            languages.formUnion(localizations.keys)
            var values: [String: String] = [:]
            for (language, localization) in localizations {
                let unit = (localization as? [String: Any])?["stringUnit"] as? [String: Any]
                values[language] = unit?["value"] as? String
            }
            strings[key] = values
        }
        return StringCatalog(strings: strings, languages: languages)
    }

    /// English texts that must not appear while the app runs in `language`: whole strings with no
    /// placeholders whose translation differs.
    func englishOnly(for language: String) -> Set<String> {
        var result: Set<String> = []
        for values in strings.values {
            guard let english = values["en"], let translated = values[language], english != translated,
                english.count > 3, !english.contains("%")
            else { continue }
            result.insert(english)
        }
        // A word that is also some other key's translation is not left over English.
        for values in strings.values {
            if let translated = values[language] { result.remove(translated) }
        }
        return result
    }
}

@MainActor
class FactumUITestCase: XCTestCase {
    private(set) var app: XCUIApplication!
    /// Overridden by the largest text run.
    var textSize: TextSize { .standard }
    var language = "en"
    private let catalog = StringCatalog.load()

    /// Today of the design images, so the screenshots are the same every run.
    private static let fixedArguments = [
        "-factum.today", "2026-12-22", "-factum.seed", "1", "-factum.holdStories",
    ]

    // MARK: Launching

    /// - Parameters:
    ///   - onboarding: start at the welcome screen.
    ///   - history: keep the demo's past runs and Collection; false gives an empty app.
    ///   - demo: false runs on the real adapters, which ask for nothing until something is tapped.
    func launch(
        onboarding: Bool = false, history: Bool = true, demo: Bool = true, locale: String = "en_US",
        extra: [String] = []
    ) {
        continueAfterFailure = true
        app?.terminate()
        app = XCUIApplication()
        // The system's own "-key value" pairs go first so they are read as pairs.
        var arguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        arguments += textSize.arguments
        if demo { arguments.append("-factum.demo") }
        arguments += Self.fixedArguments
        if !onboarding { arguments.append("-factum.skipOnboarding") }
        if !history { arguments.append("-factum.reset") }
        app.launchArguments = arguments + extra
        app.launch()
    }

    // MARK: Finding and tapping

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @discardableResult
    func require(
        _ identifier: String, timeout: TimeInterval = 20, file: StaticString = #filePath, line: UInt = #line
    ) -> Bool {
        let found = element(identifier).waitForExistence(timeout: timeout)
        if !found { XCTFail("\"\(identifier)\" not on screen (see UITests/IDENTIFIERS.md)", file: file, line: line) }
        return found
    }

    /// Scrolls until the element can be tapped. Lazy lists only create it once it is near.
    func scroll(to identifier: String, swipes: Int = 8) -> XCUIElement? {
        let target = element(identifier)
        _ = target.waitForExistence(timeout: 5)
        for _ in 0..<swipes {
            if target.exists, target.isHittable { return target }
            app.swipeUp()
        }
        return target.exists && target.isHittable ? target : nil
    }

    @discardableResult
    func tap(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        guard let target = scroll(to: identifier) else {
            XCTFail("cannot tap \"\(identifier)\" (see UITests/IDENTIFIERS.md)", file: file, line: line)
            return false
        }
        target.tap()
        return true
    }

    func tap(x: Double, y: Double) {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
    }

    func wait(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    /// By the tab bar's label in the running language, else by identifier.
    func tapTab(_ key: String, file: StaticString = #filePath, line: UInt = #line) {
        let english = ["tab.today": "Today", "tab.collection": "Collection", "tab.go": "Go"]
        let title = catalog?.strings[key]?[language] ?? english[key] ?? key
        for candidate in [app.tabBars.buttons[title].firstMatch, app.buttons[title].firstMatch, element(key)]
        where candidate.waitForExistence(timeout: 5) && candidate.isHittable {
            candidate.tap()
            return
        }
        XCTFail("no tab \"\(title)\"", file: file, line: line)
    }

    // MARK: Common steps

    /// The reveal plays on the first open of a launch. Taps through it and leaves Today at rest.
    /// At accessibility text sizes it only moves on when tapped.
    func settleToday() {
        // There from the first frame of the reveal.
        require("today.distance", timeout: 40)
        finishReveal()
    }

    func finishReveal() {
        let reveal = element("today.reveal")
        for _ in 0..<6 where reveal.exists {
            // By position: asking the element anything fails if the reveal ends in between.
            tap(x: 0.5, y: 0.4)
            wait(1.5)
        }
        XCTAssertFalse(reveal.exists, "the reveal does not end")
    }

    func openSettings() -> Bool {
        if !element("settings.open").waitForExistence(timeout: 3) { tapTab("tab.collection") }
        guard tap("settings.open") else { return false }
        return require("settings.form")
    }

    // MARK: Recap

    /// The card on screen. Its identifier is `recap.card.<RecapCardKind>`; a player that only says
    /// `recap.card` is told apart by the sentence it reads out.
    private func currentCard() -> (key: String, kind: String?)? {
        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'recap.card'")).firstMatch
        guard card.exists else { return nil }
        let identifier = card.identifier
        let kind = identifier.hasPrefix("recap.card.") ? String(identifier.dropFirst("recap.card.".count)) : nil
        return (kind ?? card.label, kind)
    }

    private func dismissNamePrompt(shotName: String?) {
        let skip = element("recap.name.skip")
        guard skip.exists else { return }
        if let shotName { shot(shotName) }
        skip.tap()
        wait(1)
    }

    /// Taps to the next card. In right to left languages forward is on the left.
    private func nextCard(after key: String) {
        let rightToLeft = ["ar", "he", "ur"].contains(language)
        tap(x: rightToLeft ? 0.1 : 0.9, y: 0.45)
        wait(0.7)
        // A slow simulator can swallow a tap made during the transition.
        if currentCard()?.key == key { tap(x: rightToLeft ? 0.1 : 0.9, y: 0.45) }
        // A card's words are not there until its drawing has landed.
        _ = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'recap.card' OR identifier == 'recap.name.skip'"))
            .firstMatch.waitForExistence(timeout: 10)
    }

    /// Goes through the open recap up to the share card, or `limit` cards. Screenshots each as
    /// `<number>-<label>-<name>` when `label` is given. Returns the names of the cards seen: the
    /// card kind, or "card1", "card2" and "share" when the player does not say the kind.
    @discardableResult
    func walkRecap(label: String?, number: Int = 0, limit: Int = 10) -> [String] {
        var seen: [String] = []
        var keys: Set<String> = []
        let first = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'recap.card' OR identifier == 'recap.name.skip'"))
            .firstMatch
        guard first.waitForExistence(timeout: 20) else {
            XCTFail("no recap card on screen (see UITests/IDENTIFIERS.md)")
            return seen
        }
        var repeats = 0
        while seen.count < limit, repeats < 3 {
            dismissNamePrompt(shotName: label.map { "\(number)-\($0)-name" })
            guard let card = currentCard() else { break }
            let isLast = element("share.share").exists
            if keys.contains(card.key) {
                repeats += 1
            } else {
                repeats = 0
                keys.insert(card.key)
                let name = card.kind ?? (isLast ? "share" : "card\(seen.count + 1)")
                seen.append(name)
                if let label {
                    // The drawing races and stops before the headline lands. The card moves on by
                    // itself after four seconds or more, so no longer than this.
                    wait(1.5)
                    shot("\(number + seen.count)-\(label)-\(name)")
                }
            }
            if isLast || seen.count >= limit { break }
            nextCard(after: card.key)
        }
        return seen
    }

    /// Compares by kind when the player says it, else by the number of cards.
    func assertCards(_ seen: [String], _ expected: [String], file: StaticString = #filePath, line: UInt = #line) {
        if seen.contains(where: { $0.hasPrefix("card") }) {
            XCTAssertEqual(seen.count, expected.count, "cards: \(seen)", file: file, line: line)
            XCTAssertEqual(seen.last, expected.last, "cards: \(seen)", file: file, line: line)
        } else {
            XCTAssertEqual(seen, expected, file: file, line: line)
        }
    }

    // MARK: Attachments

    func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(language)-\(textSize.rawValue)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func note(_ text: String, name: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = "\(language)-\(textSize.rawValue)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: Checks

    /// Records clipped text and Dynamic Type findings beside the screenshots. It does not fail the
    /// test: the audit reports false positives on text over photos, so a person reads the list.
    func auditText(_ screen: String) {
        var findings: [String] = []
        do {
            try app.performAccessibilityAudit(for: [.textClipped, .dynamicType]) { issue in
                findings.append("\(issue.compactDescription): \(issue.element?.label ?? "")")
                return true
            }
        } catch {
            findings.append("audit did not run: \(error)")
        }
        if !findings.isEmpty { note(findings.joined(separator: "\n"), name: "\(screen)-audit") }
    }

    /// Fails when a text that has a translation is still on screen in English.
    func assertNoEnglish(_ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let catalog, language != "en" else { return }
        let english = catalog.englishOnly(for: language)
        guard let root = try? app.snapshot() else { return }
        var left: Set<String> = []
        var queue: [any XCUIElementSnapshot] = [root]
        while let node = queue.popLast() {
            if english.contains(node.label) { left.insert(node.label) }
            queue.append(contentsOf: node.children)
        }
        XCTAssertTrue(left.isEmpty, "English on \(screen) in \(language): \(left.sorted())", file: file, line: line)
    }
}
