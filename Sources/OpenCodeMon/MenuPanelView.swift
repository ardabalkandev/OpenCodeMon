import SwiftUI
import AppKit
import OpenCodeMonCore

struct MenuPanelView: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var loginItem: LoginItemManager
    @ObservedObject var updateChecker: UpdateChecker

    @State private var showSettings = false
    @State private var budgetInput: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            Divider()
            content
            if showSettings {
                Divider()
                settingsSection
            }
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 340)
        .onAppear {
            budgetInput = String(format: "%.1f", store.dailyBudget)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "chart.bar.doc.horizontal")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.tint)
            Text("OpenCodeMon")
                .font(.headline)
            Spacer()
            if store.isRefreshing {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Refreshing")
            }
            Button {
                withAnimation(.easeInOut) { showSettings.toggle() }
            } label: {
                Image(systemName: showSettings ? "gearshape.fill" : "gearshape")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Settings")
            .help("Settings")
        }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if let snapshot = store.lastGoodSnapshot {
            VStack(spacing: 12) {
                summaryCards(snapshot: snapshot)
                Divider()
                modelBreakdown(snapshot: snapshot)
                if !snapshot.dailyHistory.isEmpty {
                    Divider()
                    dailyHistoryChart(snapshot: snapshot)
                }
            }
            if store.isStaleError, let error = store.errorMessage {
                stateBanner(text: "Showing last update — \(error)",
                            systemImage: "exclamationmark.triangle.fill", color: .orange)
            }
        } else if store.isDatabaseMissing {
            onboardingDatabaseMissing
        } else if let error = store.errorMessage {
            stateBanner(text: error, systemImage: "xmark.octagon.fill", color: .red)
        } else {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Loading usage data...")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Summary cards

    private func summaryCards(snapshot: UsageSnapshot) -> some View {
        HStack(spacing: 10) {
            summaryCard(title: "Today", period: snapshot.today, budget: store.dailyBudget)
            summaryCard(title: "This Week", period: snapshot.thisWeek, budget: store.dailyBudget * 7)
            summaryCard(title: "This Month", period: snapshot.thisMonth, budget: store.dailyBudget * 30)
        }
    }

    private func summaryCard(title: String, period: PeriodUsage, budget: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            Text(UsageFormatting.costString(period.cost))
                .font(.system(size: 15, weight: .bold).monospacedDigit())
                .foregroundStyle(UsageColor.costColor(for: period.cost, budget: budget))
            Text(UsageFormatting.tokenCount(period.totalTokens) + " tokens")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            Text("\(period.sessions) sessions")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Model breakdown

    private func modelBreakdown(snapshot: UsageSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Models (this week)")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            if snapshot.modelBreakdown.isEmpty {
                Text("No usage yet")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                let maxCost = snapshot.modelBreakdown.map(\.cost).max() ?? 1
                ForEach(snapshot.modelBreakdown.prefix(5)) { model in
                    HStack(spacing: 6) {
                        Text(model.displayName)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            .frame(width: 100, alignment: .leading)
                        UsageBar(ratio: maxCost > 0 ? model.cost / maxCost : 0, height: 4)
                            .frame(maxWidth: .infinity)
                        Text(UsageFormatting.costString(model.cost))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 48, alignment: .trailing)
                    }
                }
            }
        }
    }

    // MARK: - Daily history chart

    private func dailyHistoryChart(snapshot: UsageSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Last 7 days")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            HStack(alignment: .bottom, spacing: 3) {
                let allDays = fillMissingDays(snapshot.dailyHistory, days: 7)
                let maxCost = max(allDays.map(\.cost).max() ?? 1, 0.01)
                ForEach(allDays) { day in
                    VStack(spacing: 2) {
                        Spacer()
                        UsageBar(
                            ratio: day.cost / maxCost,
                            height: 4,
                            precise: store.preciseBars,
                            color: UsageColor.costColor(for: day.cost, budget: store.dailyBudget)
                        )
                        .frame(height: 40)
                        Text(dayLabel(day.date))
                            .font(.system(size: 8))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
    }

    private func fillMissingDays(_ history: [DailyUsage], days: Int) -> [DailyUsage] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current

        var dayMap: [String: DailyUsage] = [:]
        for d in history {
            dayMap[d.dateKey] = d
        }

        var result: [DailyUsage] = []
        for offset in stride(from: days - 1, through: 0, by: -1) {
            guard let date = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            let key = formatter.string(from: date)
            if let existing = dayMap[key] {
                result.append(existing)
            } else {
                result.append(DailyUsage(date: date, dateKey: key, sessions: 0, cost: 0, tokens: 0))
            }
        }
        return result
    }

    private func dayLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }

    // MARK: - Onboarding

    private var onboardingDatabaseMissing: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("OpenCode not found", systemImage: "shippingbox")
                .font(.subheadline.weight(.semibold))
            Text("OpenCodeMon reads usage from OpenCode's local database. Install OpenCode and run a session first.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            installCommand("npm install -g opencode")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func installCommand(_ command: String) -> some View {
        HStack {
            Text(command)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 6)
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(command, forType: .string)
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .buttonStyle(.borderless)
            .help("Copy command")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
    }

    private func stateBanner(text: String, systemImage: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: systemImage)
                .foregroundStyle(color)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Menu bar style", systemImage: "menubar.rectangle")
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                Picker("Menu bar style", selection: $store.menuBarDisplayMode) {
                    ForEach(MenuBarDisplayMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
            }

            if store.menuBarDisplayMode == .bars {
                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Percentages", isOn: $store.menuBarShowsPercent)
                        .toggleStyle(.checkbox).controlSize(.small).font(.caption)
                    Toggle("Vertical bars", isOn: $store.menuBarBarsVertical)
                        .toggleStyle(.checkbox).controlSize(.small).font(.caption)
                    if !store.menuBarBarsVertical {
                        Toggle("Half-width bars", isOn: $store.menuBarBarsHalfWidth)
                            .toggleStyle(.checkbox).controlSize(.small).font(.caption)
                    }
                }
                .padding(.leading, 22)
            }

            HStack {
                Label("Floating widget", systemImage: "rectangle.on.rectangle")
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                Toggle("", isOn: $store.floatingEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            Text("Prefer a desktop widget? Add \"OpenCode Usage\" from Notification Center.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Label("Precise bar fill", systemImage: "ruler")
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                Toggle("", isOn: $store.preciseBars)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            HStack {
                Label("Daily budget", systemImage: "dollarsign.circle")
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                TextField("$", text: $budgetInput)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 50)
                    .controlSize(.small)
                    .onSubmit {
                        if let val = Double(budgetInput), val > 0 {
                            store.dailyBudget = val
                        }
                    }
            }

            Text("Used for color thresholds (green/yellow/red) and bar scaling.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Label("Launch at login", systemImage: "power")
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                Toggle("", isOn: $loginItem.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                if let updated = store.lastUpdated {
                    Text("Updated \(UsageFormatting.clockString(updated))\(store.dataAge.map { $0 > 10 * 60 ? " · stale" : "" } ?? "")")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Waiting for usage data...")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            updatesRow

            HStack {
                Button {
                    store.refresh()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(store.isRefreshing)

                Spacer()

                Button(role: .destructive) {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Label("Quit", systemImage: "power")
                }
            }
        }
    }

    @ViewBuilder
    private var updatesRow: some View {
        switch updateChecker.state {
        case .idle:
            Button {
                Task { await updateChecker.check() }
            } label: {
                Label("Check for Updates", systemImage: "arrow.down.circle")
            }
            .buttonStyle(.link)
            .controlSize(.small)

        case .checking:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Checking...")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

        case .upToDate(let current):
            Text("You're on the latest version (\(current))")
                .font(.caption2)
                .foregroundStyle(.secondary)

        case .updateAvailable(let latest, let url):
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("Update available: \(latest)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Link("Release notes", destination: url)
                        .font(.caption2)
                }
            }

        case .failed:
            Button {
                Task { await updateChecker.check() }
            } label: {
                Label("Couldn't check — Retry", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.link)
            .controlSize(.small)
        }
    }
}
