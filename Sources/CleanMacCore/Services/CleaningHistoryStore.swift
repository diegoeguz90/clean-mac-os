import Foundation

/// A single recorded cleaning or uninstallation event.
public struct CleaningHistoryEntry: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let date: Date
    public let freedBytes: Int64
    public let itemsCount: Int
    public let source: String

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        freedBytes: Int64,
        itemsCount: Int,
        source: String
    ) {
        self.id = id
        self.date = date
        self.freedBytes = freedBytes
        self.itemsCount = itemsCount
        self.source = source
    }
}

/// Persists cleaning history and last-scan metadata in `UserDefaults`.
public struct CleaningHistoryStore: Sendable {
    private static let entriesKey = "CleanMac.CleaningHistory.entries.v1"
    private static let lastScanDateKey = "CleanMac.CleaningHistory.lastScanDate.v1"
    private static let maxStoredEntries = 100

    private let suiteName: String?

    public init(suiteName: String? = nil) {
        self.suiteName = suiteName
    }

    private var defaults: UserDefaults {
        if let suiteName, let custom = UserDefaults(suiteName: suiteName) {
            return custom
        }
        return .standard
    }

    public func loadEntries() -> [CleaningHistoryEntry] {
        guard let data = defaults.data(forKey: Self.entriesKey),
              let entries = try? JSONDecoder().decode([CleaningHistoryEntry].self, from: data) else {
            return []
        }
        return entries.sorted { $0.date > $1.date }
    }

    @discardableResult
    public func record(freedBytes: Int64, itemsCount: Int, source: String, date: Date = Date()) -> [CleaningHistoryEntry] {
        guard freedBytes > 0 || itemsCount > 0 else { return loadEntries() }
        var entries = loadEntries()
        entries.insert(
            CleaningHistoryEntry(date: date, freedBytes: freedBytes, itemsCount: itemsCount, source: source),
            at: 0
        )
        if entries.count > Self.maxStoredEntries {
            entries = Array(entries.prefix(Self.maxStoredEntries))
        }
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: Self.entriesKey)
        }
        return entries
    }

    public func recordScanDate(_ date: Date = Date()) {
        defaults.set(date.timeIntervalSince1970, forKey: Self.lastScanDateKey)
    }

    public func lastScanDate() -> Date? {
        let interval = defaults.double(forKey: Self.lastScanDateKey)
        return interval > 0 ? Date(timeIntervalSince1970: interval) : nil
    }

    public func freedBytes(inLastDays days: Int, referenceDate: Date = Date()) -> Int64 {
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: referenceDate) else {
            return 0
        }
        return loadEntries()
            .filter { $0.date >= cutoff }
            .reduce(0) { $0 + $1.freedBytes }
    }

    public func totalFreedAllTime() -> Int64 {
        loadEntries().reduce(0) { $0 + $1.freedBytes }
    }
}
