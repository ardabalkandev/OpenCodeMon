import Foundation
import Combine
import SwiftUI
import WidgetKit
import OpenCodeMonCore

@MainActor
final class UsageStore: ObservableObject {

    enum State: Equatable {
        case loading
        case loaded(UsageSnapshot)
        case staleError(UsageSnapshot, error: String)
        case error(String)
    }

    enum Diagnostic: Equatable {
        case databaseMissing
        case other(String)
    }

    @Published private(set) var state: State = .loading
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var isRefreshing: Bool = false
    @Published private(set) var diagnostic: Diagnostic?

    @Published var floatingEnabled: Bool {
        didSet {
            UserDefaults.standard.set(floatingEnabled, forKey: Self.floatingDefaultsKey)
            floatingChange?(floatingEnabled)
        }
    }

    var floatingChange: ((Bool) -> Void)?

    @Published var floatingCompact: Bool {
        didSet {
            UserDefaults.standard.set(floatingCompact, forKey: Self.floatingCompactKey)
            floatingCompactChange?(floatingCompact)
        }
    }

    var floatingCompactChange: ((Bool) -> Void)?

    @Published var menuBarDisplayMode: MenuBarDisplayMode {
        didSet {
            UserDefaults.standard.set(menuBarDisplayMode.rawValue, forKey: Self.menuBarDisplayModeKey)
        }
    }

    @Published var menuBarShowsPercent: Bool {
        didSet {
            UserDefaults.standard.set(menuBarShowsPercent, forKey: Self.menuBarShowsPercentKey)
        }
    }

    @Published var menuBarBarsVertical: Bool {
        didSet {
            UserDefaults.standard.set(menuBarBarsVertical, forKey: Self.menuBarBarsVerticalKey)
        }
    }

    @Published var menuBarBarsHalfWidth: Bool {
        didSet {
            UserDefaults.standard.set(menuBarBarsHalfWidth, forKey: Self.menuBarBarsHalfWidthKey)
        }
    }

    @Published var preciseBars: Bool {
        didSet {
            PreciseBarsPreference.write(preciseBars)
            WidgetCenter.shared.reloadTimelines(ofKind: opencodeMonWidgetKind)
        }
    }

    @Published var dailyBudget: Double {
        didSet {
            DailyBudgetPreference.write(dailyBudget)
        }
    }

    static let floatingDefaultsKey = "floatingWidgetEnabled"
    static let floatingCompactKey = "floatingWidgetCompact"
    static let menuBarDisplayModeKey = "menuBarDisplayMode"
    static let menuBarShowsPercentKey = "menuBarShowsPercent"
    static let menuBarBarsVerticalKey = "menuBarBarsVertical"
    static let menuBarBarsHalfWidthKey = "menuBarBarsHalfWidth"
    static let dailyBudgetKey = "dailyBudget"
    private let pollInterval: TimeInterval = 30
    private var timer: Timer?
    private var currentTask: Task<Void, Never>?

    private let cache: SharedUsageCache
    private let minReloadInterval: TimeInterval = 15 * 60
    private var lastReloadAt: Date?
    private var lastReloadedCost: Double?

    init(cache: SharedUsageCache = .shared) {
        self.cache = cache
        let defaults = UserDefaults.standard
        self.floatingEnabled = defaults.bool(forKey: Self.floatingDefaultsKey)
        self.floatingCompact = defaults.bool(forKey: Self.floatingCompactKey)
        let storedMode = defaults.string(forKey: Self.menuBarDisplayModeKey)
        self.menuBarDisplayMode = storedMode.flatMap(MenuBarDisplayMode.init(rawValue:)) ?? .costAndTokens
        self.menuBarShowsPercent = (defaults.object(forKey: Self.menuBarShowsPercentKey) as? Bool) ?? true
        self.menuBarBarsVertical = defaults.bool(forKey: Self.menuBarBarsVerticalKey)
        self.menuBarBarsHalfWidth = defaults.bool(forKey: Self.menuBarBarsHalfWidthKey)
        self.preciseBars = PreciseBarsPreference.read()
        let storedBudget = defaults.double(forKey: Self.dailyBudgetKey)
        self.dailyBudget = storedBudget > 0 ? storedBudget : DailyBudgetPreference.read()
    }

    // MARK: - Lifecycle

    func start() {
        primeFromCache()
        WidgetCenter.shared.reloadAllTimelines()
        refresh()
        scheduleTimer()
    }

    func primeFromCache() {
        guard case .loading = state else { return }
        guard let cached = cache.read(), let snapshot = cached.snapshot else { return }
        state = .loaded(snapshot)
        lastUpdated = snapshot.capturedAt
        reloadWidgetIfNeeded(for: snapshot)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        currentTask?.cancel()
        currentTask = nil
        isRefreshing = false
    }

    private func scheduleTimer() {
        timer?.invalidate()
        let timer = Timer(timeInterval: pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    // MARK: - Refresh

    func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true

        currentTask = Task.detached(priority: .utility) { [weak self] in
            do {
                let snapshot = try UsageDatabaseReader.readSnapshot()
                try Task.checkCancellation()
                await self?.applySuccess(snapshot)
            } catch is CancellationError {
                await self?.refreshCancelled()
            } catch {
                await self?.applyFailure(error)
            }
        }
    }

    private func applySuccess(_ snapshot: UsageSnapshot) {
        state = .loaded(snapshot)
        diagnostic = nil
        lastUpdated = snapshot.capturedAt
        isRefreshing = false
        cache.writeSuccess(snapshot)
        reloadWidgetIfNeeded(for: snapshot)
    }

    private func refreshCancelled() {
        isRefreshing = false
    }

    private func applyFailure(_ error: Error) {
        let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription

        if let dbError = error as? DatabaseError, case .notFound = dbError {
            diagnostic = .databaseMissing
        } else {
            diagnostic = .other(message)
        }

        if let snapshot = lastGoodSnapshot {
            state = .staleError(snapshot, error: message)
            cache.writeStale(snapshot, error: message)
        } else {
            state = .error(message)
            cache.writeError(message)
        }
        isRefreshing = false
    }

    private func reloadWidgetIfNeeded(for snapshot: UsageSnapshot) {
        let changed = snapshot.today.cost != lastReloadedCost
        let now = Date()
        let elapsedEnough = lastReloadAt.map { now.timeIntervalSince($0) >= minReloadInterval } ?? true

        guard changed || elapsedEnough else { return }

        WidgetCenter.shared.reloadTimelines(ofKind: opencodeMonWidgetKind)
        lastReloadAt = now
        lastReloadedCost = snapshot.today.cost
    }

    // MARK: - Derived accessors

    var lastGoodSnapshot: UsageSnapshot? {
        switch state {
        case .loaded(let s), .staleError(let s, _): return s
        case .loading, .error: return nil
        }
    }

    var errorMessage: String? {
        switch state {
        case .error(let m), .staleError(_, let m): return m
        case .loading, .loaded: return nil
        }
    }

    var isStaleError: Bool {
        if case .staleError = state { return true }
        return false
    }

    var isDatabaseMissing: Bool { diagnostic == .databaseMissing }

    var hasNoData: Bool { lastGoodSnapshot == nil }

    var dataAge: TimeInterval? {
        lastUpdated.map { Date().timeIntervalSince($0) }
    }

    func calmFooterText(now: Date = Date()) -> String? {
        guard let updated = lastUpdated else { return nil }
        var text = "updated \(UsageFormatting.shortClockString(updated))"
        if now.timeIntervalSince(updated) > 10 * 60 {
            text += " · stale"
        }
        return text
    }
}
