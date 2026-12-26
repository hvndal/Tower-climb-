import Foundation

/// How code reads text. Keys are semantic ("today.quiet.title"); English and the translator
/// note live in `Localization/en/<area>.json`, merged into the app's string catalog by
/// `scripts/build_strings.py`. Lookups use the main bundle of the app or extension, so package
/// code, app, watch and widgets all work the same way.
///
///     Text(L10n.string("tab.today"))
///     Text(L10n.string("run.remaining", distanceText, featName))
///
/// Never build a sentence from pieces: one key per whole sentence.
public enum L10n {
    public static func string(_ key: String, _ arguments: any CVarArg..., bundle: Bundle = .main, locale: Locale = .current) -> String {
        format(key, arguments: arguments, bundle: bundle, locale: locale)
    }

    public static func format(_ key: String, arguments: [any CVarArg], bundle: Bundle = .main, locale: Locale = .current) -> String {
        let pattern = bundle.localizedString(forKey: key, value: nil, table: nil)
        guard !arguments.isEmpty else { return pattern }
        return String(format: pattern, locale: locale, arguments: arguments)
    }
}

/// A key and its arguments, returned by pure logic so it never has to build text itself.
public struct TextKey: Hashable, Sendable, Codable {
    public enum Argument: Hashable, Sendable, Codable {
        /// Fills `%@` or `%1$@`.
        case string(String)
        /// Fills `%lld`; picks the plural form.
        case int(Int)
    }

    public var key: String
    public var arguments: [Argument]

    public init(_ key: String, _ arguments: [Argument] = []) {
        self.key = key
        self.arguments = arguments
    }

    public func resolved(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let values: [any CVarArg] = arguments.map { argument -> any CVarArg in
            switch argument {
            case .string(let text): text
            case .int(let number): Int64(number)
            }
        }
        return L10n.format(key, arguments: values, bundle: bundle, locale: locale)
    }
}
