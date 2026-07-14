import Foundation

public struct PeriodUsage: Equatable, Codable, Sendable {
    public let sessions: Int
    public let tokensInput: Int
    public let tokensOutput: Int
    public let tokensCacheRead: Int
    public let tokensCacheWrite: Int
    public let cost: Double

    public init(sessions: Int, tokensInput: Int, tokensOutput: Int, tokensCacheRead: Int, tokensCacheWrite: Int, cost: Double) {
        self.sessions = sessions
        self.tokensInput = tokensInput
        self.tokensOutput = tokensOutput
        self.tokensCacheRead = tokensCacheRead
        self.tokensCacheWrite = tokensCacheWrite
        self.cost = cost
    }

    public var totalTokens: Int { tokensInput + tokensOutput }

    public static let zero = PeriodUsage(sessions: 0, tokensInput: 0, tokensOutput: 0, tokensCacheRead: 0, tokensCacheWrite: 0, cost: 0)
}

public struct ModelUsage: Identifiable, Equatable, Codable, Sendable {
    public var id: String { model }
    public let model: String
    public let sessions: Int
    public let tokens: Int
    public let cost: Double

    public init(model: String, sessions: Int, tokens: Int, cost: Double) {
        self.model = model
        self.sessions = sessions
        self.tokens = tokens
        self.cost = cost
    }

    public var displayName: String {
        // Handle JSON-wrapped model names like {"id":"deepseek-v4-pro","prompt_tokens":...}
        if model.hasPrefix("{") {
            if let data = model.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let id = json["id"] as? String, !id.isEmpty {
                return id
            }
        }
        // Fallback: plain name or "provider/model"
        let slash = model.split(separator: "/")
        return slash.last.map(String.init) ?? model
    }
}

public struct DailyUsage: Identifiable, Equatable, Codable, Sendable {
    public var id: String { dateKey }
    public let date: Date
    public let dateKey: String
    public let sessions: Int
    public let cost: Double
    public let tokens: Int

    public init(date: Date, dateKey: String, sessions: Int, cost: Double, tokens: Int) {
        self.date = date
        self.dateKey = dateKey
        self.sessions = sessions
        self.cost = cost
        self.tokens = tokens
    }
}

public struct UsageSnapshot: Equatable, Codable, Sendable {
    public let today: PeriodUsage
    public let thisWeek: PeriodUsage
    public let thisMonth: PeriodUsage
    public let modelBreakdown: [ModelUsage]
    public let dailyHistory: [DailyUsage]
    public let capturedAt: Date

    public init(today: PeriodUsage, thisWeek: PeriodUsage, thisMonth: PeriodUsage, modelBreakdown: [ModelUsage], dailyHistory: [DailyUsage], capturedAt: Date) {
        self.today = today
        self.thisWeek = thisWeek
        self.thisMonth = thisMonth
        self.modelBreakdown = modelBreakdown
        self.dailyHistory = dailyHistory
        self.capturedAt = capturedAt
    }

    public static let empty = UsageSnapshot(
        today: .zero,
        thisWeek: .zero,
        thisMonth: .zero,
        modelBreakdown: [],
        dailyHistory: [],
        capturedAt: Date()
    )
}

public enum UsageFormatting {
    public static func clockString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }

    public static func shortClockString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    public static func tokenCount(_ count: Int) -> String {
        if count >= 1_000_000 {
            let m = Double(count) / 1_000_000.0
            return String(format: "%.1fM", m)
        } else if count >= 1_000 {
            let k = Double(count) / 1_000.0
            return String(format: "%.1fK", k)
        }
        return "\(count)"
    }

    public static func costString(_ cost: Double) -> String {
        if cost < 0.01 {
            return String(format: "$%.3f", cost)
        }
        return String(format: "$%.2f", cost)
    }
}
