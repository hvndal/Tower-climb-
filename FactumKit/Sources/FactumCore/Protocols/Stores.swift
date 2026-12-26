import Foundation

/// The bundled catalogue. `FactumContent` provides the real one.
public protocol ContentCatalog: Sendable {
    var version: Int { get }
    var comparisons: [Comparison] { get }
    var feats: [Feat] { get }
}

extension ContentCatalog {
    public func comparison(id: String) -> Comparison? { comparisons.first { $0.id == id } }
    public func feat(id: String) -> Feat? { feats.first { $0.id == id } }
}

/// Everything the app keeps on the device. The app implements this with SwiftData;
/// `InMemoryFactumStore` is for tests, previews and demo mode.
public protocol FactumStore: Sendable {
    func settings() async throws -> UserSettings
    func save(_ settings: UserSettings) async throws
    func deckHistory() async throws -> DeckHistory
    func save(_ history: DeckHistory) async throws
    func recap(id: String) async throws -> Recap?
    /// Newest first.
    func recaps() async throws -> [Recap]
    /// Saving over a stored final recap is ignored: a stored recap never changes.
    func save(_ recap: Recap) async throws
    /// Newest first.
    func collection() async throws -> [CollectionEntry]
    func add(_ entry: CollectionEntry) async throws
    /// Newest first.
    func runs() async throws -> [RunRecord]
    func save(_ run: RunRecord) async throws
    func deleteAll() async throws
}
