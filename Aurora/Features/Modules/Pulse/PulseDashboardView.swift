import SwiftUI

/// 律动模块 · 仪表页
struct PulseDashboardView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: PulseRuntime

    var body: some View {
        ModulePage(
            eyebrow: "PULSE · 律动",
            title: "心率仪表",
            subtitle: "实时监测 · 目标区间上限 \(Int(runtime.targetHeartRate)) BPM"
        ) {
            heartCard
            ringsCard
            statsGrid
            liveActivityCard
        }
    }

    // MARK: - 实时心率卡片

    private var heartCard: some View {
        AuroraCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(theme.danger)
                            .frame(width: 8, height: 8)
                        Text("实时心率")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textSecondary)
                    }
                    Spacer()
                    Button {
                        router.push(.pulseHeart())
                    } label: {
                        HStack(spacing: 2) {
                            Text("详情")
                                .font(theme.font(.caption, weight: .semibold))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(theme.accent)
                    }
                    .buttonStyle(.plain)
                }

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(runtime.heartRate)")
                        .font(.system(size: 64, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                    Text("BPM")
                        .font(theme.font(.headline, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: 2) {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(theme.danger)
                        Text(runtime.heartZoneText)
                            .font(theme.font(.caption2, weight: .semibold))
                            .foregroundStyle(theme.textSecondary)
                    }
                }

                SparklineView(values: runtime.samples, colors: [theme.accent, theme.accentSecondary])
                    .frame(height: 88)

                HStack(spacing: 10) {
                    zoneChip(title: "静息", value: "\(runtime.restingHeartRate)")
                    zoneChip(title: "平均", value: "\(runtime.averageHeartRate)")
                    zoneChip(title: "目标", value: "\(Int(runtime.targetHeartRate))")
                }
            }
        }
    }

    private func zoneChip(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(theme.textPrimary)
                .monospacedDigit()
            Text(title)
                .font(theme.font(.caption2, weight: .medium))
                .foregroundStyle(theme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(
            Color.white.opacity(theme.isDark ? 0.05 : 0.6),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }

    // MARK: - 活动圆环

    private var ringsCard: some View {
        AuroraCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "今日活动圆环")
                HStack(spacing: 12) {
                    ringItem(
                        title: "活动",
                        value: runtime.moveGoal,
                        caption: "\(runtime.todayCalories) / 500 千卡"
                    )
                    ringItem(
                        title: "训练",
                        value: runtime.exerciseGoal,
                        caption: "\(runtime.todayMinutes) / 60 分钟"
                    )
                    ringItem(
                        title: "次数",
                        value: runtime.standGoal,
                        caption: "\(runtime.todaySessions) / 3 次"
                    )
                }
            }
        }
    }

    private func ringItem(title: String, value: Double, caption: String) -> some View {
        VStack(spacing: 8) {
            ZStack {
                RingProgressView(
                    progress: value,
                    lineWidth: 9,
                    colors: [theme.accent, theme.accentSecondary],
                    track: theme.track
                )
                .frame(width: 76, height: 76)
                Text("\(Int(value * 100))%")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
            }
            Text(title)
                .font(theme.font(.caption, weight: .semibold))
                .foregroundStyle(theme.textPrimary)
            Text(caption)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(theme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 数据网格

    private var statsGrid: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                StatTile(title: "今日训练", value: "\(runtime.todaySessions)", unit: "次", symbol: "figure.run", tint: theme.accent)
                StatTile(title: "活动消耗", value: "\(runtime.todayCalories)", unit: "千卡", symbol: "flame.fill", tint: theme.warning)
            }
            HStack(spacing: 12) {
                StatTile(title: "训练时长", value: "\(runtime.todayMinutes)", unit: "分钟", symbol: "clock.fill", tint: theme.accentSecondary)
                StatTile(title: "平均心率", value: "\(runtime.averageHeartRate)", unit: "BPM", symbol: "heart.fill", tint: theme.danger)
            }
        }
    }

    // MARK: - 灵动岛入口

    private var liveActivityCard: some View {
        AuroraCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(theme.gradient)
                            .frame(width: 44, height: 44)
                        Image(systemName: "capsule.fill")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(theme.onAccent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("灵动岛实时活动")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text(runtime.liveActivityEnabled ? "可在灵动岛与锁屏实时查看心率 / 训练进度" : "已关闭，可在侧边栏或“我的”中开启")
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 6)
                    AuroraToggle(isOn: $runtime.liveActivityEnabled, compact: true)
                }

                Button {
                    runtime.toggleHeartActivity()
                } label: {
                    Label(
                        runtime.liveActivity.isActive ? "结束灵动岛显示" : "在灵动岛显示心率",
                        systemImage: runtime.liveActivity.isActive ? "stop.circle.fill" : "arrow.up.right.circle.fill"
                    )
                }
                .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
                .disabled(!runtime.liveActivityEnabled)
                .opacity(runtime.liveActivityEnabled ? 1 : 0.45)
            }
        }
    }
}
