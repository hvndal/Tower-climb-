import Foundation

// Number words for the count inside a comparison sentence.
//
// English: the phrase replaces "{n} times" as a whole ("twice", "ten times", "12 times"), or just
// "{n}" where it counts a thing ("two", "ten", "12").
//
// Every other language: `%2$@` is ONLY the number. The translator writes the counter or the word
// for "times" after it ("%2$@mal", "%2$@바퀴", "%2$@圈", "%2$@周分", "%2$@ vezes"). The phraser
// looks at what follows to choose the right form and spacing.

/// What a phraser knows about the place the number goes into.
public struct CountContext: Sendable {
    /// Already rounded if the sentence says "about".
    public var count: Int
    /// The English source says "{n} times" rather than counting a thing.
    public var countsTimes: Bool
    /// Text of the shown sentence just before and just after the number.
    public var before: Substring
    public var after: Substring
    /// Locale for digits and grouping.
    public var locale: Locale

    public init(count: Int, countsTimes: Bool, before: Substring = "", after: Substring = "", locale: Locale) {
        self.count = count
        self.countsTimes = countsTimes
        self.before = before
        self.after = after
        self.locale = locale
    }

    /// The count in the locale's digits, with grouping.
    public var digits: String { count.formatted(.number.locale(locale)) }
}

public protocol CountPhrasing: Sendable {
    func phrase(_ context: CountContext) -> String
}

/// Digits only: the safe default for a language without its own entry in `CountPhrasers`.
public struct DigitPhraser: CountPhrasing {
    public init() {}
    public func phrase(_ context: CountContext) -> String { context.digits }
}

/// Words for small counts, digits above the last word. `words[0]` is the word for 2.
public struct WordTablePhraser: CountPhrasing {
    public var words: [String]

    public init(_ words: [String]) {
        self.words = words
    }

    public func word(_ count: Int) -> String? {
        let index = count - 2
        return words.indices.contains(index) ? words[index] : nil
    }

    public func phrase(_ context: CountContext) -> String {
        word(context.count) ?? context.digits
    }
}

/// "twice", "three times" ... "ten times", "12 times"; "two" ... "ten", "12" where a thing is counted.
public struct EnglishPhraser: CountPhrasing {
    private let table = WordTablePhraser(["two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"])

    public init() {}

    public func phrase(_ context: CountContext) -> String {
        guard context.countsTimes else { return table.phrase(context) }
        return context.count == 2 ? "twice" : "\(table.phrase(context)) times"
    }
}

/// German writes one word up to twelve (zweimal, zehnmal), then 13-mal.
public struct GermanPhraser: CountPhrasing {
    private let table = WordTablePhraser([
        "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf", "zwölf",
    ])

    public init() {}

    public func phrase(_ context: CountContext) -> String {
        if let word = table.word(context.count) { return word }
        return context.after.hasPrefix("mal") ? "\(context.digits)-" : context.digits
    }
}

/// Korean: native numbers up to ten with a space before the counter (두 바퀴), digits above with
/// no space (11바퀴). Write the counter straight after `%2$@`.
public struct KoreanPhraser: CountPhrasing {
    private let table = WordTablePhraser(["두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉", "열"])

    public init() {}

    public func phrase(_ context: CountContext) -> String {
        guard let word = table.word(context.count) else { return context.digits }
        let needsSpace = context.after.unicodeScalars.first.map { (0xAC00...0xD7A3).contains($0.value) } ?? false
        return needsSpace ? word + " " : word
    }
}

/// Chinese: 兩 (not 二) before a measure word, Chinese numerals to ten, digits above, with a space
/// between digits and Chinese characters.
public struct ChinesePhraser: CountPhrasing {
    private let table: WordTablePhraser

    public init(simplified: Bool) {
        table = WordTablePhraser([simplified ? "两" : "兩", "三", "四", "五", "六", "七", "八", "九", "十"])
    }

    public func phrase(_ context: CountContext) -> String {
        if let word = table.word(context.count) { return word }
        var text = context.digits
        if context.before.last.map(Self.isHan) == true { text = " " + text }
        if context.after.first.map(Self.isHan) == true { text += " " }
        return text
    }

    private static func isHan(_ character: Character) -> Bool {
        character.unicodeScalars.first.map { (0x3400...0x9FFF).contains($0.value) } ?? false
    }
}

/// Portuguese: "duas" before a feminine noun.
public struct PortuguesePhraser: CountPhrasing {
    private let table = WordTablePhraser(["dois", "três", "quatro", "cinco", "seis", "sete", "oito", "nove", "dez"])
    /// Masculine plurals that end like feminine ones.
    private static let masculineInAs: Set<String> = ["dias", "mapas", "planetas", "gimbaps"]

    public init() {}

    public func phrase(_ context: CountContext) -> String {
        guard context.count == 2 else { return table.phrase(context) }
        let next = context.after.drop { $0 == " " }.prefix { $0.isLetter }.lowercased()
        let feminine = next == "vezes" || (next.hasSuffix("as") && !Self.masculineInAs.contains(next))
        return feminine ? "duas" : "dois"
    }
}

/// The table of phrasers by language. To add a language, add a case here: a `WordTablePhraser`
/// if its number words never change, or a new `CountPhrasing` type if they do.
/// Languages without a case use digits, and their catalog plural forms can spell out "two".
public enum CountPhrasers {
    /// `language` is a catalog language code such as "en-GB", "zh-Hant" or "pt-BR".
    public static func phraser(for language: String) -> any CountPhrasing {
        let parts = language.replacingOccurrences(of: "_", with: "-").split(separator: "-").map(String.init)
        switch parts.first?.lowercased() {
        case "en": return EnglishPhraser()
        case "de": return GermanPhraser()
        case "ko": return KoreanPhraser()
        case "zh":
            let traditional = parts.contains("Hant") || (!parts.contains("Hans") && parts.contains { ["TW", "HK", "MO"].contains($0) })
            return ChinesePhraser(simplified: !traditional)
        case "pt": return PortuguesePhraser()
        case "fr": return WordTablePhraser(["deux", "trois", "quatre", "cinq", "six", "sept", "huit", "neuf", "dix"])
        case "es": return WordTablePhraser(["dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve", "diez"])
        case "it": return WordTablePhraser(["due", "tre", "quattro", "cinque", "sei", "sette", "otto", "nove", "dieci"])
        case "nl": return WordTablePhraser(["twee", "drie", "vier", "vijf", "zes", "zeven", "acht", "negen", "tien"])
        case "sv": return WordTablePhraser(["två", "tre", "fyra", "fem", "sex", "sju", "åtta", "nio", "tio"])
        case "nb", "no": return WordTablePhraser(["to", "tre", "fire", "fem", "seks", "sju", "åtte", "ni", "ti"])
        case "da": return WordTablePhraser(["to", "tre", "fire", "fem", "seks", "syv", "otte", "ni", "ti"])
        // Japanese always uses digits (3周分).
        default: return DigitPhraser()
        }
    }
}
