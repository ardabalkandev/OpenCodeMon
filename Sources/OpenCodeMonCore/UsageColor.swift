import SwiftUI

public enum UsageColor {
    public static func color(forPercentOf max: Double, current: Double) -> Color {
        guard max > 0 else { return .green }
        let ratio = current / max
        return color(forRatio: ratio)
    }

    public static func color(forRatio ratio: Double) -> Color {
        switch ratio {
        case ..<0.6: return .green
        case 0.6..<0.86: return .yellow
        default: return .red
        }
    }

    public static func costColor(for cost: Double, budget: Double) -> Color {
        guard budget > 0 else { return .green }
        return color(forRatio: cost / budget)
    }
}
