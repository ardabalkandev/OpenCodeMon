import SwiftUI
import AppKit
import UserNotifications
import OpenCodeMonCore

@main
struct OpenCodeMonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @StateObject private var store = OpenCodeMonAppState.shared.store
    @StateObject private var loginItem = OpenCodeMonAppState.shared.loginItem
    @StateObject private var updateChecker = OpenCodeMonAppState.shared.updateChecker

    var body: some Scene {
        MenuBarExtra {
            MenuPanelView(store: store, loginItem: loginItem, updateChecker: updateChecker)
        } label: {
            MenuBarLabel(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class OpenCodeMonAppState {
    static let shared = OpenCodeMonAppState()
    let store = UsageStore()
    let loginItem = LoginItemManager()
    let updateChecker = UpdateChecker()
    private init() {}
}

struct MenuBarLabel: View {
    @ObservedObject var store: UsageStore

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        HStack(spacing: 3) {
            content
        }
        .accessibilityLabel(accessibilityLabel)
    }

    @ViewBuilder
    private var content: some View {
        if store.isDatabaseMissing {
            percentText("—")
        } else if let snapshot = store.lastGoodSnapshot {
            modeContent(snapshot: snapshot)
        } else if store.errorMessage != nil {
            Image(systemName: "exclamationmark.triangle")
        } else {
            percentText("—")
        }
    }

    @ViewBuilder
    private func modeContent(snapshot: UsageSnapshot) -> some View {
        switch store.menuBarDisplayMode {
        case .costAndTokens:
            Image(systemName: costSymbol)
            Text(UsageFormatting.costString(snapshot.today.cost))
                .font(.system(size: 11).monospacedDigit())
            Text("·")
                .foregroundStyle(.secondary)
            Text(UsageFormatting.tokenCount(snapshot.today.totalTokens))
                .font(.system(size: 11).monospacedDigit())
        case .costOnly:
            Image(systemName: costSymbol)
            Text(UsageFormatting.costString(snapshot.today.cost))
                .font(.system(size: 11).monospacedDigit())
        case .iconOnly:
            Image(systemName: costSymbol)
        case .bars:
            if let image = barsImage(snapshot: snapshot) {
                Image(nsImage: image)
            } else {
                Text(UsageFormatting.costString(snapshot.today.cost))
                    .font(.system(size: 11).monospacedDigit())
            }
        }
    }

    private func barsImage(snapshot: UsageSnapshot) -> NSImage? {
        let maxRatio = snapshot.dailyHistory.map { d -> Double in
            let budget = DailyBudgetPreference.read()
            return budget > 0 ? min(1.0, d.cost / budget) : 0
        }
        let config = MenuBarBarsView.Configuration(
            todayCost: snapshot.today.cost,
            weekCost: snapshot.thisWeek.cost,
            dailyRatios: maxRatio,
            showsCost: store.menuBarShowsPercent,
            isVertical: store.menuBarBarsVertical,
            preciseFill: store.preciseBars,
            halfWidthBars: store.menuBarBarsHalfWidth
        )
        let renderer = ImageRenderer(content: MenuBarBarsView(config)
            .environment(\.colorScheme, colorScheme))
        renderer.scale = displayScale > 0
            ? displayScale
            : (NSScreen.main?.backingScaleFactor ?? 2)
        guard let image = renderer.nsImage else { return nil }
        image.isTemplate = false
        return image
    }

    private func percentText(_ string: String) -> some View {
        Text(string).monospacedDigit()
    }

    private var costSymbol: String {
        "dollarsign.circle"
    }

    private var accessibilityLabel: String {
        if store.isDatabaseMissing { return "OpenCodeMon, OpenCode database not found" }
        guard let snapshot = store.lastGoodSnapshot else {
            return store.errorMessage ?? "OpenCodeMon, loading usage"
        }
        return "OpenCodeMon, today \(UsageFormatting.costString(snapshot.today.cost)), \(UsageFormatting.tokenCount(snapshot.today.totalTokens)) tokens"
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private let store = OpenCodeMonAppState.shared.store
    private let loginItem = OpenCodeMonAppState.shared.loginItem
    private let updateChecker = OpenCodeMonAppState.shared.updateChecker
    private var floatingController: FloatingPanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)

        UNUserNotificationCenter.current().delegate = self

        let controller = FloatingPanelController(store: store)
        floatingController = controller

        store.floatingChange = { [weak controller] enabled in
            controller?.setVisible(enabled)
        }

        store.start()
        maybeCheckForUpdates()

        if store.floatingEnabled {
            controller.setVisible(true)
        }

        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(systemWillSleep),
                           name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(systemDidWake),
                           name: NSWorkspace.didWakeNotification, object: nil)

        NotificationCenter.default.addObserver(
            self, selector: #selector(appDidBecomeActive),
            name: NSApplication.didBecomeActiveNotification, object: nil)
    }

    @objc private func appDidBecomeActive() {
        loginItem.refreshStatus()
    }

    private func maybeCheckForUpdates() {
        let key = "lastUpdateCheck"
        let now = Date()
        if let last = UserDefaults.standard.object(forKey: key) as? Date,
           now.timeIntervalSince(last) < 24 * 60 * 60 {
            return
        }
        Task { [updateChecker] in
            await updateChecker.check()
            if case .failed = updateChecker.state { return }
            UserDefaults.standard.set(now, forKey: key)
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    @objc private func systemWillSleep() {
        store.stop()
    }

    @objc private func systemDidWake() {
        store.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.stop()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
}
