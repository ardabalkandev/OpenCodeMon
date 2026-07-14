import SwiftUI

public enum MenuBarDisplayMode: String, CaseIterable, Identifiable {
    case costAndTokens
    case costOnly
    case iconOnly
    case bars

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .costAndTokens: return "Cost + Tokens"
        case .costOnly: return "Cost Only"
        case .iconOnly: return "Icon Only"
        case .bars: return "Bar Graph"
        }
    }
}

public struct MenuBarBarsView: View {
    public struct Configuration: Equatable {
        public let todayCost: Double
        public let weekCost: Double
        public let dailyRatios: [Double]
        public let showsCost: Bool
        public let isVertical: Bool
        public let preciseFill: Bool
        public let halfWidthBars: Bool

        public init(todayCost: Double, weekCost: Double, dailyRatios: [Double], showsCost: Bool, isVertical: Bool, preciseFill: Bool, halfWidthBars: Bool) {
            self.todayCost = todayCost
            self.weekCost = weekCost
            self.dailyRatios = dailyRatios
            self.showsCost = showsCost
            self.isVertical = isVertical
            self.preciseFill = preciseFill
            self.halfWidthBars = halfWidthBars
        }
    }

    private let config: Configuration

    public init(_ config: Configuration) {
        self.config = config
    }

    public var body: some View {
        if config.isVertical {
            verticalLayout
        } else {
            horizontalLayout
        }
    }

    private var horizontalLayout: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "dollarsign.circle")
                    .font(.system(size: 9))
                UsageBar(
                    ratio: costRatio(config.todayCost),
                    height: config.halfWidthBars ? 3 : 5,
                    precise: config.preciseFill
                )
                if config.showsCost {
                    Text(UsageFormatting.costString(config.todayCost))
                        .font(.system(size: 8, weight: .medium).monospacedDigit())
                }
            }

            if !config.dailyRatios.isEmpty {
                HStack(spacing: 1) {
                    ForEach(Array(config.dailyRatios.enumerated()), id: \.offset) { _, ratio in
                        UsageBar(
                            ratio: ratio,
                            height: config.halfWidthBars ? 2 : 3,
                            precise: config.preciseFill
                        )
                    }
                }
            }
        }
        .frame(width: config.halfWidthBars ? 52 : 72)
    }

    private var verticalLayout: some View {
        HStack(spacing: 3) {
            VStack(spacing: 1) {
                UsageBar(
                    ratio: costRatio(config.todayCost),
                    height: 3,
                    precise: config.preciseFill
                )
                if config.showsCost {
                    Text(UsageFormatting.costString(config.todayCost))
                        .font(.system(size: 7, weight: .medium).monospacedDigit())
                }
            }

            if !config.dailyRatios.isEmpty {
                HStack(spacing: 1) {
                    ForEach(Array(config.dailyRatios.enumerated()), id: \.offset) { _, ratio in
                        VerticalUsageBar(
                            ratio: ratio,
                            width: 3,
                            precise: config.preciseFill
                        )
                    }
                }
            }
        }
        .frame(height: 22)
    }

    private func costRatio(_ cost: Double) -> Double {
        let dailyBudget = max(config.weekCost / 7.0, 1.0)
        return min(1.0, cost / dailyBudget)
    }
}
