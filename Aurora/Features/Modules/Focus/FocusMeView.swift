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
            reminderCard
            DataBackupCard(
                module: .focus,
                summary: "\(runtime.tasks.count) 个任务 · \(runtime.completedSessions) 个番茄 · 累计 \(runtime.totalFocusMinutes) 分钟",
                exportData: { try runtime.makeBackupData() },
                importData: { try runtime.restoreBackup($0) }
            )
            ChangelogEntryCard { router.push(.changelog()) }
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

    // MARK: - 提醒（本地通知）

    private var reminderCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "提醒")
            AuroraCard(padding: 16) {
                VStack(spacing: 12) {
                    SidebarToggleRow(
                        symbol: "bell.badge.fill",
                        title: "计时结束通知",
                        subtitle: "专注或休息结束时弹一条通知，App 不在前台也会提醒",
                        isOn: Binding(
                            get: { runtime.notifyPhaseEnd },
                            set: { newValue in
                                runtime.notifyPhaseEnd = newValue
                                if newValue { ensureNotificationPermission() }
                            }
                        )
                    )
                    Divider().overlay(theme.cardBorder)
                    SidebarToggleRow(
                        symbol: "sunrise.fill",
                        title: "每日专注提醒",
                        subtitle: "每天在固定时间提醒你来专注一次，时间可自由调整",
                        isOn: Binding(
                            get: { runtime.dailyReminderEnabled },
                            set: { newValue in
                                runtime.dailyReminderEnabled = newValue
                                if newValue { ensureNotificationPermission() }
                            }
                        )
                    )
                    if runtime.dailyReminderEnabled {
                        Divider().overlay(theme.cardBorder)
                        HStack(spacing: 10) {
                            Image(systemName: "clock.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(theme.accent)
                                .frame(width: 22)
                            Text("提醒时间")
                                .font(theme.font(.subheadline, weight: .medium))
                                .foregroundStyle(theme.textPrimary)
                            Spacer(minLength: 6)
                            DatePicker(
                                "提醒时间",
                                selection: dailyReminderTimeBinding,
                                displayedComponents: .hourAndMinute
                            )
                            .labelsHidden()
                            .datePickerStyle(.compact)
                        }
                    }
                    Text("提醒由系统按时触发（普通本地通知）：不需要 App 在后台常驻，不占用系统闹钟，也不影响其它 App 的通知；可在系统设置中随时关闭。")
                        .font(theme.font(.caption2))
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// 每日提醒时间（时:分）与 Date 的绑定
    private var dailyReminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                var components = DateComponents()
                components.hour = runtime.dailyReminderHour
                components.minute = runtime.dailyReminderMinute
                return Calendar.current.date(from: components) ?? Date()
            },
            set: { newValue in
                let components = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                runtime.dailyReminderHour = components.hour ?? 12
                runtime.dailyReminderMinute = components.minute ?? 0
            }
        )
    }

    /// 打开提醒开关时请求通知权限；被拒绝时给出提示
    private func ensureNotificationPermission() {
        Task {
            let granted = await NotificationService.requestAuthorizationIfNeeded()
            if !granted {
                env.toast.show("通知权限未开启，请到系统设置中允许「小笼包」发送通知", symbol: "bell.slash.fill")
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
