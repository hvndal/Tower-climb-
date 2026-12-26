import Foundation

/// A `factum://` link, as used by In-App Events and Custom Product Pages.
///
/// - `factum://today`, `factum://go`, `factum://collection`, `factum://pro`
/// - `factum://recap` (your day), `factum://recap/week`, `factum://recap?period=month`
///
/// `go` shows the Go tab and starts nothing. Other query items (campaign names) are ignored.
public enum DeepLink: Hashable, Sendable {
    case today, go, collection, pro
    case recap(RecapType)

    public static let scheme = "factum"

    /// Nil for anything else; the app then just opens.
    public init?(_ url: URL) {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: true),
            parts.scheme?.lowercased() == Self.scheme
        else { return nil }
        // The route is the host in `factum://today`, and the path in `factum:today`.
        var segments = parts.path.split(separator: "/").map { $0.lowercased() }
        if let host = parts.host, !host.isEmpty { segments.insert(host.lowercased(), at: 0) }
        switch segments.first {
        case "today": self = .today
        case "go": self = .go
        case "collection": self = .collection
        case "pro": self = .pro
        case "recap":
            let query = parts.queryItems?.first { $0.name.lowercased() == "period" }?.value?.lowercased()
            switch segments.dropFirst().first ?? query {
            case "week": self = .recap(.week)
            case "month": self = .recap(.month)
            default: self = .recap(.day)
            }
        default: return nil
        }
    }
}
