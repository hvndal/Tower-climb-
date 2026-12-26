import Foundation

public actor InMemoryFactumStore: FactumStore {
    private var storedSettings: UserSettings
    private var history = DeckHistory()
    private var recapsByID: [String: Recap] = [:]
    private var entries: [CollectionEntry] = []
    private var records: [RunRecord] = []

    public init(settings: UserSettings = UserSettings()) {
        self.storedSettings = settings
    }

    public func settings() -> UserSettings { storedSettings }
    public func save(_ settings: UserSettings) { storedSettings = settings }
    public func deckHistory() -> DeckHistory { history }
    public func save(_ history: DeckHistory) { self.history = history }
    public func recap(id: String) -> Recap? { recapsByID[id] }
    public func recaps() -> [Recap] { recapsByID.values.sorted { $0.period.first > $1.period.first } }

    public func save(_ recap: Recap) {
        if recapsByID[recap.id]?.isFinal == true { return }
        recapsByID[recap.id] = recap
    }

    public func collection() -> [CollectionEntry] { entries.sorted { $0.day > $1.day } }
    public func add(_ entry: CollectionEntry) { entries.append(entry) }
    public func runs() -> [RunRecord] { records.sorted { $0.startedAt > $1.startedAt } }

    public func save(_ run: RunRecord) {
        records.removeAll { $0.id == run.id }
        records.append(run)
    }

    public func deleteAll() {
        storedSettings = UserSettings()
        history = DeckHistory()
        recapsByID = [:]
        entries = []
        records = []
    }
}
