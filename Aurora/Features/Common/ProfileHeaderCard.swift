import SwiftUI

/// 个人资料统计项
struct ProfileStat: Identifiable {
    let id = UUID()
    let title: String
    let value: String
}

/// 各模块"我的"页签共用的个人资料卡片
struct ProfileHeaderCard: View {
    @Environment(\.auroraTheme) private var theme
    let name: String
    let role: String
    let badge: String
    let stats: [ProfileStat]

    var body: some View {
        AuroraCard {
            VStack(spacing: 16) {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(theme.gradient)
                            .frame(width: 58, height: 58)
                        Image(systemName: "person.fill")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(theme.onAccent)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(name)
                                .font(.system(size: 20, weight: .bold, design: theme.fontDesign))
                                .foregroundStyle(theme.textPrimary)
                            Text(badge)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(theme.accent.opacity(0.14), in: Capsule())
                        }
                        Text(role)
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }

                Divider().overlay(theme.cardBorder)

                HStack(spacing: 0) {
                    ForEach(stats) { stat in
                        VStack(spacing: 4) {
                            Text(stat.value)
                                .font(.system(size: 16, weight: .bold, design: theme.fontDesign))
                                .foregroundStyle(theme.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(stat.title)
                                .font(theme.font(.caption2))
                                .foregroundStyle(theme.textTertiary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}
