import Foundation

/// Picks and fills the one whole stored sentence for a verdict. Nothing is ever assembled from
/// pieces: the only variable is the count.
public enum ComparisonText {
    /// The count to print. A line that says "about" shows two significant figures above 999
    /// (14,857 pizzas become "about 15,000"); the stored result keeps the exact count.
    public static func displayedCount(_ count: Int, comparison: Comparison, form: LineForm) -> Int {
        guard count > 999, comparison.lines[form]?.lowercased().contains("about {n}") == true else { return count }
        var scale = 1
        while count / scale >= 100 { scale *= 10 }
        return (count + scale / 2) / scale * scale
    }

    private static func countsTimes(_ comparison: Comparison, _ form: LineForm) -> Bool {
        comparison.lines[form]?.contains("{n} times") == true
    }

    /// The finished English sentence from the source line, in the "you" voice. Used by tests, demo
    /// mode and as the fallback when the catalog has no entry. Nil when the row has no such line.
    public static func english(_ comparison: Comparison, verdict: Verdict, locale: Locale = Locale(identifier: "en_US")) -> String? {
        guard let form = verdict.lineForm, let line = comparison.lines[form], !line.isEmpty else { return nil }
        let times = countsTimes(comparison, form)
        let token = times ? "{n} times" : "{n}"
        guard line.contains(token) else { return line }
        let context = CountContext(
            count: displayedCount(verdict.count, comparison: comparison, form: form), countsTimes: times, locale: locale)
        return line.replacingOccurrences(of: token, with: EnglishPhraser().phrase(context))
    }

    /// Fills a catalog pattern of a counted sentence (`%2$@` is the number, see `CountPhrasing`).
    /// The pattern may be a plural entry: it is formatted once with a marker, and the number words
    /// are then chosen from the text around the marker.
    public static func fill(
        pattern: String, count: Int, shownCount: Int, countsTimes: Bool, language: String, locale: Locale
    ) -> String {
        let marker = "\u{F000}"
        // A plural entry ("%#@count@") is only understood by the system formatter and must be handed
        // to it untouched. A plain entry is filled here, so the unused count argument does not matter.
        let formatted =
            pattern.contains("%#@") || pattern.contains("%1$")
            ? String(format: pattern, locale: locale, arguments: [Int64(count), marker])
            : pattern.replacingOccurrences(of: "%2$@", with: marker)
                .replacingOccurrences(of: "%@", with: marker)
                .replacingOccurrences(of: "%%", with: "%")
        let pieces = formatted.components(separatedBy: marker)
        guard pieces.count > 1 else { return formatted }
        let phraser = CountPhrasers.phraser(for: language)
        var text = pieces[0]
        for piece in pieces.dropFirst() {
            let context = CountContext(
                count: shownCount, countsTimes: countsTimes, before: Substring(text), after: Substring(piece), locale: locale)
            text += phraser.phrase(context) + piece
        }
        return text
    }

    /// The stored sentence for a result in the language the app is running in.
    ///
    /// `comparison` is the catalog row for `result.comparisonID`. Returns the English source line if
    /// the catalog lacks the key ("you" voice only), and nil if there is nothing true to say.
    public static func sentence(
        for result: ComparisonResult, comparison: Comparison, voice: LineVoice = .you,
        bundle: Bundle = .main, locale: Locale = .current
    ) -> String? {
        guard let form = result.verdict.lineForm else { return nil }
        let key = ComparisonKeys.line(comparison.id, form, voice)
        let missing = "\u{F001}"
        let pattern = bundle.localizedString(forKey: key, value: missing, table: nil)
        guard pattern != missing, pattern != key else {
            return voice == .you ? english(comparison, verdict: result.verdict) : nil
        }
        guard result.verdict.count > 1 else { return pattern }
        // The words must match the language of the sentence, which may not be the device's.
        let language = bundle.preferredLocalizations.first ?? locale.identifier
        let numberLocale = language.prefix(2) == locale.identifier.prefix(2) ? locale : Locale(identifier: language)
        return fill(
            pattern: pattern, count: result.verdict.count,
            shownCount: displayedCount(result.verdict.count, comparison: comparison, form: form),
            countsTimes: countsTimes(comparison, form), language: language, locale: numberLocale)
    }
}

/// Which of the written openers, bridges and closing lines to use, so they vary from day to day
/// but stay the same when a recap is reopened.
public enum LineVariation {
    /// 0 ..< `count`. Consecutive periods never give the same index when `count` is over 1.
    /// `salt` separates openers, bridges and closers.
    public static func index(installSeed: UInt64, periodNumber: Int, salt: UInt64, count: Int) -> Int {
        guard count > 1 else { return 0 }
        let sum = installSeed &+ UInt64(bitPattern: Int64(periodNumber)) &+ salt
        return Int(sum % UInt64(count))
    }
}
