import SwiftUI

/// 自研柱状图：圆角柱体，支持高亮某一根并显示顶部数值简称。
struct BarChartView: View {
    @Environment(\.auroraTheme) private var theme
    let values: [Double]
    let labels: [String]
    var highlightIndex: Int? = nil
    var chartHeight: CGFloat = 120

    private var maxValue: Double {
        max(values.max() ?? 1, 1)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(values.indices, id: \.self) { index in
                    barColumn(index: index, value: values[index])
                }
            }
            .frame(height: chartHeight + 18, alignment: .bottom)
            HStack(spacing: 8) {
                ForEach(labels.indices, id: \.self) { index in
                    Text(labels[index])
                        .font(.system(size: 10, weight: .medium, design: theme.fontDesign))
                        .foregroundStyle(highlightIndex == index ? theme.textPrimary : theme.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func barColumn(index: Int, value: Double) -> some View {
        let isHighlight = highlightIndex == index
        let ratio = CGFloat(value / maxValue)
        let barHeight = max(8, ratio * chartHeight)
        return VStack(spacing: 6) {
            Text(shortLabel(value))
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(isHighlight ? theme.accent : theme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Capsule()
                .fill(
                    isHighlight
                        ? AnyShapeStyle(LinearGradient(colors: [theme.accent, theme.accentSecondary], startPoint: .top, endPoint: .bottom))
                        : AnyShapeStyle(theme.accent.opacity(0.22))
                )
                .frame(height: barHeight)
        }
        .frame(maxWidth: .infinity)
    }

    private func shortLabel(_ value: Double) -> String {
        if value >= 1000 {
            return String(format: "%.1fk", value / 1000)
        }
        return String(format: "%.0f", value)
    }
}
