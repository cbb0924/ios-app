import SwiftUI

/// 侧边栏内容分组容器
struct SidebarSection<Content: View>: View {
    @Environment(\.auroraTheme) private var theme
    private let title: String
    private let content: () -> Content

    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.textTertiary)
                .padding(.leading, 4)
            VStack(spacing: 12) {
                content()
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                (theme.isDark ? Color.white.opacity(0.06) : Color.white.opacity(0.62)),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(theme.cardBorder, lineWidth: 1)
            )
        }
    }
}

/// 侧边栏开关行
struct SidebarToggleRow: View {
    @Environment(\.auroraTheme) private var theme
    let symbol: String
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(theme.font(.subheadline, weight: .medium))
                    .foregroundStyle(theme.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(theme.font(.caption2))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)
            AuroraToggle(isOn: $isOn, compact: true)
        }
    }
}

/// 侧边栏滑块行
struct SidebarSliderRow: View {
    @Environment(\.auroraTheme) private var theme
    let symbol: String
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    let valueText: String

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 22)
                Text(title)
                    .font(theme.font(.subheadline, weight: .medium))
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: 6)
                Text(valueText)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.accent)
                    .monospacedDigit()
            }
            AuroraSlider(value: $value, range: range, step: step)
        }
    }
}

/// 侧边栏信息展示行（只读）
struct SidebarInfoRow: View {
    @Environment(\.auroraTheme) private var theme
    let symbol: String
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 22)
            Text(title)
                .font(theme.font(.subheadline, weight: .medium))
                .foregroundStyle(theme.textPrimary)
            Spacer(minLength: 6)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(theme.textSecondary)
                .monospacedDigit()
        }
    }
}

/// 侧边栏可点击操作行
struct SidebarActionRow: View {
    @Environment(\.auroraTheme) private var theme
    let symbol: String
    let title: String
    var subtitle: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(theme.font(.subheadline, weight: .medium))
                        .foregroundStyle(theme.textPrimary)
                    if let subtitle {
                        Text(subtitle)
                            .font(theme.font(.caption2))
                            .foregroundStyle(theme.textSecondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(theme.textTertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
