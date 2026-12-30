import SwiftUI

/// 数据小卡片：图标 + 标题 + 数值 + 单位。
struct StatTile: View {
    @Environment(\.auroraTheme) private var theme
    let title: String
    let value: String
    let unit: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(theme.font(.caption, weight: .medium))
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(unit)
                    .font(theme.font(.caption2, weight: .medium))
                    .foregroundStyle(theme.textTertiary)
                    .lineLimit(1)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.cardFill, in: RoundedRectangle(cornerRadius: max(theme.cornerRadius - 4, 12), style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: max(theme.cornerRadius - 4, 12), style: .continuous)
                .strokeBorder(theme.cardBorder, lineWidth: 1)
        )
        .shadow(color: theme.shadowColor, radius: theme.shadowRadius * 0.7, x: 0, y: 6)
    }
}

/// 小标签胶囊（分类、状态等）
struct TagBadge: View {
    let text: String
    let tint: Color
    var filled: Bool = false

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(filled ? Color.white : tint)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(filled ? tint : tint.opacity(0.13), in: Capsule())
            .lineLimit(1)
    }
}
