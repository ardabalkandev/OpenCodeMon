import Foundation
import os

private let sharedUsageCacheLogger = Logger(
    subsystem: "com.opencodemon.app",
    category: "SharedUsageCache"
)

public let opencodeMonAppGroupID = "3QKMW9HR59.group.com.opencodemon.app"

public let opencodeMonWidgetKind = "OpenCodeMonWidget"

public enum PreciseBarsPreference {
    public static let key = "preciseBarFill"

    public static func read(from defaults: UserDefaults? = UserDefaults(suiteName: opencodeMonAppGroupID)) -> Bool {
        defaults?.bool(forKey: key) ?? false
    }

    public static func write(_ value: Bool, to defaults: UserDefaults? = UserDefaults(suiteName: opencodeMonAppGroupID)) {
        defaults?.set(value, forKey: key)
    }
}

public enum DailyBudgetPreference {
    public static let key = "dailyBudget"

    public static func read(from defaults: UserDefaults? = UserDefaults(suiteName: opencodeMonAppGroupID)) -> Double {
        let val = defaults?.double(forKey: key) ?? 5.0
        return val > 0 ? val : 5.0
    }

    public static func write(_ value: Double, to defaults: UserDefaults? = UserDefaults(suiteName: opencodeMonAppGroupID)) {
        defaults?.set(value, forKey: key)
    }
}

public enum CachedUsageState: String, Codable, Sendable {
    case ok
    case stale
    case error
}

public struct CachedUsage: Codable, Sendable {
    public let snapshot: UsageSnapshot?
    public let state: CachedUsageState
    public let errorMessage: String?
    public let writtenAt: Date

    public init(snapshot: UsageSnapshot?, state: CachedUsageState, errorMessage: String?, writtenAt: Date) {
        self.snapshot = snapshot
        self.state = state
        self.errorMessage = errorMessage
        self.writtenAt = writtenAt
    }
}

public struct SharedUsageCache {
    public static let shared = SharedUsageCache()

    private let groupID: String
    private let fileName = "usage-cache.json"
    private let baseDirectory: URL?

    public init(groupID: String = opencodeMonAppGroupID) {
        self.groupID = groupID
        self.baseDirectory = nil
    }

    init(baseDirectory: URL, groupID: String = opencodeMonAppGroupID) {
        self.groupID = groupID
        self.baseDirectory = baseDirectory
    }

    private var fileURL: URL? {
        if let baseDirectory {
            return baseDirectory.appendingPathComponent(fileName, conformingTo: .json)
        }
        guard let container = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: groupID) else {
            sharedUsageCacheLogger.error(
                "App Group container could not be resolved for \(self.groupID, privacy: .public)"
            )
            return nil
        }
        return container.appendingPathComponent(fileName, conformingTo: .json)
    }

    public func write(_ cached: CachedUsage) {
        guard let url = fileURL else { return }
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(cached)
            try data.write(to: url, options: .atomic)
        } catch {
            sharedUsageCacheLogger.error("Cache write failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    public func writeSuccess(_ snapshot: UsageSnapshot) {
        write(CachedUsage(snapshot: snapshot, state: .ok, errorMessage: nil, writtenAt: Date()))
    }

    public func writeStale(_ snapshot: UsageSnapshot, error: String) {
        write(CachedUsage(snapshot: snapshot, state: .stale, errorMessage: error, writtenAt: Date()))
    }

    public func writeError(_ error: String) {
        write(CachedUsage(snapshot: nil, state: .error, errorMessage: error, writtenAt: Date()))
    }

    public func read() -> CachedUsage? {
        guard let url = fileURL,
              let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(CachedUsage.self, from: data)
    }
}
