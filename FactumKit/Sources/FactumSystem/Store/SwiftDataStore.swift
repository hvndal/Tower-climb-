#if os(iOS) || os(watchOS)
import FactumCore
import Foundation
import SwiftData

/// One stored value. Everything is kept as the JSON of its FactumCore type, with the few fields
/// that are searched or sorted on next to it, so the schema does not change when a model gains a
/// field.
@Model
final class StoredItem {
    @Attribute(.unique) var key: String
    var group: String
    var order: Double
    var isFinal: Bool
    var payload: Data

    init(key: String, group: String, order: Double, isFinal: Bool, payload: Data) {
        self.key = key
        self.group = group
        self.order = order
        self.isFinal = isFinal
        self.payload = payload
    }
}

/// `FactumStore` on SwiftData.
///
/// Everything lives in one folder that is left out of backups, because it holds health data. Route
/// coordinates are not in the database: each run's route is its own file in that folder. Nothing is
/// ever synced to iCloud.
public actor SwiftDataStore: ModelActor, FactumStore {
    public nonisolated let modelExecutor: any ModelExecutor
    public nonisolated let modelContainer: ModelContainer
    private let routes: URL?

    private enum Group {
        static let settings = "settings"
        static let history = "history"
        static let recap = "recap"
        static let entry = "entry"
        static let run = "run"
    }

    private init(container: ModelContainer, routes: URL?) {
        modelContainer = container
        modelExecutor = DefaultSerialModelExecutor(modelContext: ModelContext(container))
        self.routes = routes
    }

    /// The app's store. `folder` defaults to Application Support/Factum.
    public static func open(folder: URL? = nil) throws -> SwiftDataStore {
        let manager = FileManager.default
        var root = try folder
            ?? manager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("Factum", isDirectory: true)
        let routes = root.appendingPathComponent("routes", isDirectory: true)
        try manager.createDirectory(at: routes, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try root.setResourceValues(values)
        let configuration = ModelConfiguration(url: root.appendingPathComponent("factum.store"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: StoredItem.self, configurations: configuration)
        return SwiftDataStore(container: container, routes: routes)
    }

    /// Nothing on disk. Used when the store cannot be opened, so the app still runs.
    public static func inMemory() throws -> SwiftDataStore {
        let container = try ModelContainer(
            for: StoredItem.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        return SwiftDataStore(container: container, routes: nil)
    }

    // MARK: FactumStore

    public func settings() throws -> UserSettings {
        try value(UserSettings.self, key: Group.settings) ?? UserSettings()
    }

    public func save(_ settings: UserSettings) throws {
        try put(settings, key: Group.settings, group: Group.settings)
    }

    public func deckHistory() throws -> DeckHistory {
        try value(DeckHistory.self, key: Group.history) ?? DeckHistory()
    }

    public func save(_ history: DeckHistory) throws {
        try put(history, key: Group.history, group: Group.history)
    }

    public func recap(id: String) throws -> Recap? {
        try value(Recap.self, key: "\(Group.recap).\(id)")
    }

    public func recaps() throws -> [Recap] {
        try values(Recap.self, group: Group.recap)
    }

    public func save(_ recap: Recap) throws {
        let key = "\(Group.recap).\(recap.id)"
        if try item(key)?.isFinal == true { return }
        try put(recap, key: key, group: Group.recap, order: Double(recap.period.first.dayNumber), isFinal: recap.isFinal)
    }

    public func collection() throws -> [CollectionEntry] {
        try values(CollectionEntry.self, group: Group.entry)
    }

    public func add(_ entry: CollectionEntry) throws {
        try put(entry, key: "\(Group.entry).\(entry.id.uuidString)", group: Group.entry, order: Double(entry.day.dayNumber))
    }

    public func runs() throws -> [RunRecord] {
        try values(RunRecord.self, group: Group.run).map { run in
            var run = run
            if let url = routeURL(run.id), let data = try? Data(contentsOf: url),
                let route = try? JSONDecoder().decode([RoutePoint].self, from: data) {
                run.route = route
            }
            return run
        }
    }

    public func save(_ run: RunRecord) throws {
        if let url = routeURL(run.id), !run.route.isEmpty {
            try JSONEncoder().encode(run.route)
                .write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        var stored = run
        stored.route = []
        try put(stored, key: "\(Group.run).\(run.id.uuidString)", group: Group.run, order: run.startedAt.timeIntervalSinceReferenceDate)
    }

    public func deleteAll() throws {
        try modelContext.delete(model: StoredItem.self)
        try modelContext.save()
        if let routes {
            try? FileManager.default.removeItem(at: routes)
            try? FileManager.default.createDirectory(at: routes, withIntermediateDirectories: true)
        }
    }

    // MARK: Storage

    private func routeURL(_ id: UUID) -> URL? {
        routes?.appendingPathComponent("\(id.uuidString).json")
    }

    private func item(_ key: String) throws -> StoredItem? {
        var descriptor = FetchDescriptor<StoredItem>(predicate: #Predicate { $0.key == key })
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    private func value<Value: Decodable>(_ type: Value.Type, key: String) throws -> Value? {
        try item(key).flatMap { try? JSONDecoder().decode(type, from: $0.payload) }
    }

    /// Newest first. A value that can no longer be read is skipped, not fatal.
    private func values<Value: Decodable>(_ type: Value.Type, group: String) throws -> [Value] {
        let descriptor = FetchDescriptor<StoredItem>(
            predicate: #Predicate { $0.group == group }, sortBy: [SortDescriptor(\.order, order: .reverse)])
        return try modelContext.fetch(descriptor).compactMap { try? JSONDecoder().decode(type, from: $0.payload) }
    }

    private func put(_ value: some Encodable, key: String, group: String, order: Double = 0, isFinal: Bool = false) throws {
        let data = try JSONEncoder().encode(value)
        if let existing = try item(key) {
            existing.order = order
            existing.isFinal = isFinal
            existing.payload = data
        } else {
            modelContext.insert(StoredItem(key: key, group: group, order: order, isFinal: isFinal, payload: data))
        }
        try modelContext.save()
    }
}
#endif
