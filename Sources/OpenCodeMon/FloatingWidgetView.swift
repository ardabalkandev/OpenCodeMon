import SwiftUI
import OpenCodeMonCore

struct FloatingWidgetView: View {

    static let largeContentSize = CGSize(width: 210, height: 120)
    static let miniContentSize = CGSize(width: 88, height: 88)

    @ObservedObject var store: UsageStore

    private var showOnboarding: Bool {
        !hasData && store.isDatabaseMissing
    }

    private var isCompact: Bool { store.floatingCompact && !showOnboarding }

    var body: some View {
        Group {
            if isCompact {
                miniBody
            } else {
                largeBody
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityHint("Double-click to switch between the mini and full view")
    }

    // MARK: - Large form

    private var largeBody: some View {
        Group {
            if showOnboarding {
                onboardingContent
            } else if let snapshot = store.lastGoodSnapshot {
                VStack(spacing: 8) {
                    HStack(spacing: 12) {
                        costRing(snapshot: snapshot)
                        statsColumn(snapshot: snapshot)
                    }
                    footer
                }
            } else {
                loadingContent
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: Self.largeContentSize.width, height: Self.largeContentSize.height)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.primary.opacity(0.08))
        )
    }

    // MARK: - Mini form

    private var miniBody: some View {
        Group {
            if let snapshot = store.lastGoodSnapshot {
                costRingView(snapshot: snapshot, diameter: 62, lineWidth: 7, costFont: 14, labelFont: 8)
            } else {
                Image(systemName: "chart.bar.doc.horizontal")
                    .font(.system(size: 24))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: Self.miniContentSize.width, height: Self.miniContentSize.height)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.primary.opacity(0.08))
        )
    }

    // MARK: - Onboarding

    private var onboardingContent: some View {
        VStack(spacing: 8) {
            Image(systemName: "shippingbox")
                .font(.system(size: 22))
                .foregroundStyle(.secondary)
            Text("OpenCode not found")
                .font(.system(size: 12, weight: .semibold))
                .multilineTextAlignment(.center)
            Text("Install OpenCode, then OpenCodeMon picks it up.")
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var loadingContent: some View {
        VStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("Loading...")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var hasData: Bool { store.lastGoodSnapshot != nil }

    // MARK: - Cost ring

    private func costRing(snapshot: UsageSnapshot) -> some View {
        costRingView(snapshot: snapshot, diameter: 58, lineWidth: 7, costFont: 14, labelFont: 8)
    }

    private func costRingView(snapshot: UsageSnapshot, diameter: CGFloat, lineWidth: CGFloat, costFont: CGFloat, labelFont: CGFloat) -> some View {
        let ratio = min(1.0, snapshot.today.cost / max(store.dailyBudget, 0.01))
        let percent = Int(ratio * 100)

        return ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.12), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(ratio))
                .stroke(
                    UsageColor.costColor(for: snapshot.today.cost, budget: store.dailyBudget),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Text(UsageFormatting.costString(snapshot.today.cost))
                    .font(.system(size: costFont, weight: .bold).monospacedDigit())
                    .foregroundStyle(.primary)
                Text("today")
                    .font(.system(size: labelFont, weight: .medium))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityLabel("Today \(UsageFormatting.costString(snapshot.today.cost)), \(percent) percent of daily budget")
    }

    // MARK: - Stats column

    private func statsColumn(snapshot: UsageSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            miniStat(label: "Week", cost: snapshot.thisWeek.cost, tokens: snapshot.thisWeek.totalTokens, budget: store.dailyBudget * 7)
            miniStat(label: "Month", cost: snapshot.thisMonth.cost, tokens: snapshot.thisMonth.totalTokens, budget: store.dailyBudget * 30)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func miniStat(label: String, cost: Double, tokens: Int, budget: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(label)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text(UsageFormatting.costString(cost))
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(UsageColor.costColor(for: cost, budget: budget))
            }
            UsageBar(ratio: min(1.0, cost / max(budget, 0.01)), height: 4, precise: store.preciseBars)
            Text(UsageFormatting.tokenCount(tokens) + " tokens")
                .font(.system(size: 8))
                .foregroundStyle(.tertiary)
        }
    }

    // MARK: - Footer

    @ViewBuilder
    private var footer: some View {
        HStack(spacing: 4) {
            if !hasData {
                if let error = store.errorMessage {
                    Text(error)
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text("Waiting for usage data...")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else if store.isStaleError {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(.orange)
                Text("last update \(store.lastUpdated.map { UsageFormatting.shortClockString($0) } ?? "")")
                    .font(.system(size: 9))
                    .foregroundStyle(.orange)
                    .lineLimit(1)
            } else {
                Text("updated \(store.lastUpdated.map { UsageFormatting.shortClockString($0) } ?? "")")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private var accessibilitySummary: String {
        if store.isDatabaseMissing { return "OpenCode not found. Install OpenCode first." }
        guard let snapshot = store.lastGoodSnapshot else { return store.errorMessage ?? "Loading usage" }
        return "Today \(UsageFormatting.costString(snapshot.today.cost)), this week \(UsageFormatting.costString(snapshot.thisWeek.cost)), \(UsageFormatting.tokenCount(snapshot.today.totalTokens)) tokens today"
    }
}
