import Foundation
import SQLite3
import os

private let dbLogger = Logger(subsystem: "com.opencodemon.app", category: "UsageDatabaseReader")

public enum DatabaseError: Error, LocalizedError {
    case notFound
    case openFailed(String)
    case queryFailed(String)

    public var errorDescription: String? {
        switch self {
        case .notFound: return "OpenCode database not found"
        case .openFailed(let msg): return "Failed to open database: \(msg)"
        case .queryFailed(let msg): return "Query failed: \(msg)"
        }
    }
}

public struct UsageDatabaseReader {

    private static let dbRelativePath = "opencode/opencode.db"

    public static func databasePath() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent(".local/share").appendingPathComponent(dbRelativePath).path
    }

    public static func readSnapshot() throws -> UsageSnapshot {
        guard let path = databasePath(), FileManager.default.fileExists(atPath: path) else {
            throw DatabaseError.notFound
        }

        var db: OpaquePointer?
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            let msg = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "unknown"
            throw DatabaseError.openFailed(msg)
        }
        defer { sqlite3_close(db) }

        let now = Date()
        let today = try queryPeriodUsage(db: db!, since: startOfDay(now))
        let thisWeek = try queryPeriodUsage(db: db!, since: startOfWeek(now))
        let thisMonth = try queryPeriodUsage(db: db!, since: startOfMonth(now))
        let models = try queryModelBreakdown(db: db!, since: startOfWeek(now))
        let history = try queryDailyHistory(db: db!, days: 7)

        return UsageSnapshot(
            today: today,
            thisWeek: thisWeek,
            thisMonth: thisMonth,
            modelBreakdown: models,
            dailyHistory: history,
            capturedAt: now
        )
    }

    // MARK: - Period queries

    private static func queryPeriodUsage(db: OpaquePointer, since: Date) throws -> PeriodUsage {
        let sinceMs = Int64(since.timeIntervalSince1970 * 1000)
        let sql = """
            SELECT COUNT(*),
                   COALESCE(SUM(tokens_input), 0),
                   COALESCE(SUM(tokens_output), 0),
                   COALESCE(SUM(tokens_cache_read), 0),
                   COALESCE(SUM(tokens_cache_write), 0),
                   COALESCE(SUM(cost), 0)
            FROM session
            WHERE time_created >= ?
              AND time_archived IS NULL
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_int64(stmt, 1, sinceMs)

        guard sqlite3_step(stmt) == SQLITE_ROW else { return .zero }

        return PeriodUsage(
            sessions: Int(sqlite3_column_int(stmt, 0)),
            tokensInput: Int(sqlite3_column_int64(stmt, 1)),
            tokensOutput: Int(sqlite3_column_int64(stmt, 2)),
            tokensCacheRead: Int(sqlite3_column_int64(stmt, 3)),
            tokensCacheWrite: Int(sqlite3_column_int64(stmt, 4)),
            cost: sqlite3_column_double(stmt, 5)
        )
    }

    // MARK: - Model breakdown

    private static func queryModelBreakdown(db: OpaquePointer, since: Date) throws -> [ModelUsage] {
        let sinceMs = Int64(since.timeIntervalSince1970 * 1000)
        let sql = """
            SELECT COALESCE(model, 'unknown') AS m,
                   COUNT(*),
                   COALESCE(SUM(tokens_input) + SUM(tokens_output), 0),
                   COALESCE(SUM(cost), 0)
            FROM session
            WHERE time_created >= ?
              AND time_archived IS NULL
            GROUP BY m
            ORDER BY SUM(cost) DESC
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_int64(stmt, 1, sinceMs)

        var results: [ModelUsage] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let model = String(cString: sqlite3_column_text(stmt, 0))
            let sessions = Int(sqlite3_column_int(stmt, 1))
            let tokens = Int(sqlite3_column_int64(stmt, 2))
            let cost = sqlite3_column_double(stmt, 3)
            results.append(ModelUsage(model: model, sessions: sessions, tokens: tokens, cost: cost))
        }
        return results
    }

    // MARK: - Daily history

    private static func queryDailyHistory(db: OpaquePointer, days: Int) throws -> [DailyUsage] {
        let sinceMs = Int64(startOfDay(Calendar.current.date(byAdding: .day, value: -(days - 1), to: Date())!)
            .timeIntervalSince1970 * 1000)
        let sql = """
            SELECT DATE(time_created / 1000, 'unixepoch', 'localtime') AS day,
                   COUNT(*),
                   COALESCE(SUM(tokens_input) + SUM(tokens_output), 0),
                   COALESCE(SUM(cost), 0)
            FROM session
            WHERE time_created >= ?
              AND time_archived IS NULL
            GROUP BY day
            ORDER BY day ASC
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw DatabaseError.queryFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_int64(stmt, 1, sinceMs)

        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "en_US")
        dayFormatter.dateFormat = "yyyy-MM-dd"
        dayFormatter.timeZone = TimeZone.current

        var results: [DailyUsage] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let dayStr = String(cString: sqlite3_column_text(stmt, 0))
            let sessions = Int(sqlite3_column_int(stmt, 1))
            let tokens = Int(sqlite3_column_int64(stmt, 2))
            let cost = sqlite3_column_double(stmt, 3)

            let date = dayFormatter.date(from: dayStr) ?? Date()
            results.append(DailyUsage(date: date, dateKey: dayStr, sessions: sessions, cost: cost, tokens: tokens))
        }
        return results
    }

    // MARK: - Date helpers

    private static func startOfDay(_ date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
    }

    private static func startOfWeek(_ date: Date) -> Date {
        var cal = Calendar.current
        cal.firstWeekday = 2
        guard let interval = cal.dateInterval(of: .weekOfYear, for: date) else { return startOfDay(date) }
        return interval.start
    }

    private static func startOfMonth(_ date: Date) -> Date {
        let comps = Calendar.current.dateComponents([.year, .month], from: date)
        return Calendar.current.date(from: comps) ?? startOfDay(date)
    }
}
