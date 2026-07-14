import SwiftUI

public struct UsageBar: View {
    private let ratio: Double
    private let height: CGFloat
    private let precise: Bool
    private let color: Color

    public init(ratio: Double, height: CGFloat = 6, precise: Bool = false, color: Color? = nil) {
        self.ratio = max(0, min(1, ratio))
        self.height = height
        self.precise = precise
        self.color = color ?? UsageColor.color(forRatio: ratio)
    }

    public var body: some View {
        GeometryReader { geo in
            let fullWidth = geo.size.width
            let fraction = CGFloat(ratio)
            let minVisible: CGFloat = (!precise && ratio > 0) ? height : 0
            let fillWidth = max(minVisible, fullWidth * fraction)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.15))
                fillShape
                    .fill(color)
                    .frame(width: min(fullWidth, fillWidth))
            }
            .clipShape(Capsule())
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }

    private var fillShape: AnyShape {
        precise ? AnyShape(Rectangle()) : AnyShape(Capsule())
    }
}

public struct VerticalUsageBar: View {
    private let ratio: Double
    private let width: CGFloat
    private let precise: Bool
    private let color: Color

    public init(ratio: Double, width: CGFloat = 6, precise: Bool = false, color: Color? = nil) {
        self.ratio = max(0, min(1, ratio))
        self.width = width
        self.precise = precise
        self.color = color ?? UsageColor.color(forRatio: ratio)
    }

    public var body: some View {
        GeometryReader { geo in
            let fullHeight = geo.size.height
            let fraction = CGFloat(ratio)
            let minVisible: CGFloat = (!precise && ratio > 0) ? width : 0
            let fillHeight = max(minVisible, fullHeight * fraction)

            ZStack(alignment: .bottom) {
                Capsule()
                    .fill(Color.primary.opacity(0.15))
                fillShape
                    .fill(color)
                    .frame(height: min(fullHeight, fillHeight))
            }
            .clipShape(Capsule())
        }
        .frame(width: width)
        .accessibilityHidden(true)
    }

    private var fillShape: AnyShape {
        precise ? AnyShape(Rectangle()) : AnyShape(Capsule())
    }
}
