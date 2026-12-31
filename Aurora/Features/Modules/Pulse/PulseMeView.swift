import SwiftUI

/// 律动模块 · 我的页签
struct PulseMeView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: PulseRuntime

    var body: some View {
        ModulePage(
            eyebrow: "PULSE · 我的",
            title: "我的",
            subtitle: "管理模块、侧边栏与运动偏好"
        ) {
            ProfileHeaderCard(
                name: "我的律动",
                role: "已完成 \(runtime.records.count) 次训练 · 累计消耗 \(runtime.totalCalories) 千卡",
                badge: "Lv.\(1 + runtime.records.count / 3)",
                stats: [
                    ProfileStat(title: "平均心率", value: "\(runtime.averageHeartRate) BPM"),
                    ProfileStat(title: "今日训练", value: "\(runtime.todaySessions) 次"),
                    ProfileStat(title: "今日消耗", value: "\(runtime.todayCalories) 千卡")
                ]
            )
            ModuleSwitcherSection()
            LaunchPreferenceSection()
            SidebarSettingSection()
            preferencesCard
            tipCard
            DataBackupCard(
                module: .pulse,
                summary: "\(runtime.workouts.count) 套课程 · \(runtime.records.count) 条训练记录",
                exportData: { try runtime.makeBackupData() },
                importData: { try runtime.restoreBackup($0) }
            )
            ChangelogEntryCard { router.push(.changelog()) }
            aboutCard
        }
    }

    // MARK: - 运动偏好

    private var preferencesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "运动偏好")
            AuroraCard(padding: 16) {
                VStack(spacing: 12) {
                    SidebarSliderRow(
                        symbol: "heart.text.square.fill",
                        title: "目标心率上限",
                        value: $runtime.targetHeartRate,
                        range: 110...170,
                        step: 1,
                        valueText: "\(Int(runtime.targetHeartRate)) BPM"
                    )
                    Divider().overlay(theme.cardBorder)
                    SidebarToggleRow(
                        symbol: "capsule.fill",
                        title: "灵动岛实时活动",
                        subtitle: "在灵动岛与锁屏同步心率与训练进度",
                        isOn: $runtime.liveActivityEnabled
                    )
                }
            }
        }
    }

    // MARK: - 恢复建议

    private var tipCard: some View {
        AuroraCard(padding: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 34, height: 34)
                    .background(theme.accent.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text("恢复建议")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text(runtime.recoveryTip)
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - 关于

    private var aboutCard: some View {
        Button {
            router.push(.about(.pulse))
        } label: {
            AuroraCard(padding: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    Text("关于 \(ModuleID.pulse.displayName)")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
