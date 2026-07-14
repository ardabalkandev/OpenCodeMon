import WidgetKit
import SwiftUI
import OpenCodeMonCore

struct UsageEntry: TimelineEntry {
    let date: Date
    let snapshot: UsageSnapshot?
    let errorMessage: String?
    let state: CachedUsageState
}

struct UsageProvider: TimelineProvider {
    private let cache = SharedUsageCache.shared

    func placeholder(in context: Context) -> UsageEntry {
        UsageEntry(date: Date(), snapshot: .empty, errorMessage: nil, state: .ok)
    }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        let entry = readEntry()
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        let entry = readEntry()
        let refreshDate = Date().addingTimeInterval(15 * 60)
        let timeline = Timeline(entries: [entry], policy: .after(refreshDate))
        completion(timeline)
    }

    private func readEntry() -> UsageEntry {
        if let cached = cache.read() {
            return UsageEntry(
                date: cached.writtenAt,
                snapshot: cached.snapshot,
                errorMessage: cached.errorMessage,
                state: cached.state
            )
        }
        return UsageEntry(date: Date(), snapshot: nil, errorMessage: "Open OpenCodeMon to load", state: .error)
    }
}
