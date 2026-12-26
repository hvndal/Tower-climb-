import Foundation

/// The links the App Store asks an app with subscriptions to show.
enum ProLegalLinks {
    /// Apple's standard licence agreement, used when an app has no terms of its own.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// The hosted privacy policy, once there is one. Until then the app shows its own privacy page.
    static let privacyPolicy: URL? = nil
}
