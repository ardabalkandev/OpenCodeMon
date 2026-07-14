import SwiftUI
import WidgetKit
import OpenCodeMonCore

struct OpenCodeMonWidgetView: View {
    var entry: UsageEntry
    @Environment(\.widgetFamily) var family

    private let dailyBudget = DailyBudgetPreference.read()
    private let preciseBars = PreciseBarsPreference.read()

    var body: some View {
        switch family {
        case .systemSmall:
            smallView
        case .systemMedium:
            mediumView
        default:
            smallView
        }
    }

    // MARK: - Small

    private var smallView: some View {
        Group {
            if let snapshot = entry.snapshot {
                let ratio = min(1.0, snapshot.today.cost / max(dailyBudget, 0.01))
                GeometryReader { geo in
                    let diameter = min(geo.size.width, geo.size.height) - 16
                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.12), lineWidth: 6)
                        Circle()
                            .trim(from: 0, to: CGFloat(ratio))
                            .stroke(
                                UsageColor.costColor(for: snapshot.today.cost, budget: dailyBudget),
                                style: StrokeStyle(lineWidth: 6, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: 1) {
                            Text(UsageFormatting.costString(snapshot.today.cost))
                                .font(.system(size: 13, weight: .bold).monospacedDigit())
                            Text("today")
                                .font(.system(size: 7, weight: .medium))
                                .textCase(.uppercase)
                                .foregroundStyle(.secondary)
                            Text(UsageFormatting.tokenCount(snapshot.today.totalTokens))
                                .font(.system(size: 7).monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .frame(width: diameter, height: diameter)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "chart.bar.doc.horizontal")
                        .font(.system(size: 20))
                        .foregroundStyle(.secondary)
                    Text("Open OpenCodeMon")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    // MARK: - Medium

    private var mediumView: some View {
        Group {
            if let snapshot = entry.snapshot {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "chart.bar.doc.horizontal")
                            .font(.system(size: 10))
                            .foregroundStyle(.tint)
                        Text("OpenCodeMon")
                            .font(.system(size: 10, weight: .semibold))
                        Spacer()
                        Text("as of \(UsageFormatting.shortClockString(entry.date))")
                            .font(.system(size: 9))
                            .foregroundStyle(.tertiary)
                    }

                    HStack(spacing: 12) {
                        periodBar(label: "Today", cost: snapshot.today.cost, budget: dailyBudget)
                        periodBar(label: "Week", cost: snapshot.thisWeek.cost, budget: dailyBudget * 7)
                        periodBar(label: "Month", cost: snapshot.thisMonth.cost, budget: dailyBudget * 30)
                    }
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "chart.bar.doc.horizontal")
                        .font(.system(size: 20))
                        .foregroundStyle(.secondary)
                    Text("Open OpenCodeMon to load usage")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func periodBar(label: String, cost: Double, budget: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(UsageFormatting.costString(cost))
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(UsageColor.costColor(for: cost, budget: budget))
            }
            UsageBar(ratio: min(1.0, cost / max(budget, 0.01)), height: 4, precise: preciseBars)
        }
    }
}
