import SwiftUI

/// 专注模块 · 我的页签
struct FocusMeView: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: FocusRuntime

    var body: some View {
        ModulePage(
            eyebrow: "FOCUS · 我的",
            title: "我的",
            subtitle: "管理模块、侧边栏与专注偏好"
        ) {
            ProfileHeaderCard(
                name: "我的专注",
                role: "累计专注 \(runtime.totalFocusMinutes) 分钟 · 完成 \(runtime.completedSessions) 个番茄",
                badge: "Lv.\(1 + runtime.completedSessions / 5)",
                stats: [
                    ProfileStat(title: "今日专注", value: "\(runtime.focusMinutesToday) 分"),
                    ProfileStat(title: "已完成番茄", value: "\(runtime.completedSessions) 个"),
                    ProfileStat(title: "完成任务", value: "\(runtime.doneTasks.count) 项")
                ]
            )
            ModuleSwitcherSection()
            LaunchPreferenceSection()
            SidebarSettingSection()
            preferencesCard
            DataBackupCard(
                module: .focus,
                summary: "\(runtime.tasks.count) 个任务 · \(runtime.completedSessions) 个番茄 · 累计 \(runtime.totalFocusMinutes) 分钟",
                exportData: { try runtime.makeBackupData() },
                importData: { try runtime.restoreBackup($0) }
            )
            ChangelogCard()
            aboutCard
        }
    }

    // MARK: - 专注偏好

    private var preferencesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "专注偏好")
            AuroraCard(padding: 16) {
                VStack(spacing: 12) {
                    SidebarToggleRow(
                        symbol: "capsule.fill",
                        title: "灵动岛同步",
                        subtitle: "专注计时同步到灵动岛与锁屏",
                        isOn: $runtime.liveActivityEnabled
                    )
                    Divider().overlay(theme.cardBorder)
                    SidebarToggleRow(
                        symbol: "arrow.triangle.2.circlepath",
                        title: "自动开始休息",
                        subtitle: "专注结束后自动进入休息计时",
                        isOn: $runtime.autoStartRest
                    )
                }
            }
        }
    }

    // MARK: - 关于

    private var aboutCard: some View {
        Button {
            router.push(.about(.focus))
        } label: {
            AuroraCard(padding: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    Text("关于 \(ModuleID.focus.displayName)")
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
