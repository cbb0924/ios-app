import Combine
import SwiftUI
import UIKit
import UserNotifications

/// 日历模块 · 我的页签
struct CalendarMeView: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: CalendarRuntime

    /// 系统通知授权状态（进入页面时读取，回前台时刷新）
    @State private var authStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        ModulePage(
            eyebrow: "CALENDAR · 我的",
            title: "我的",
            subtitle: "管理模块、侧边栏与日历偏好"
        ) {
            ProfileHeaderCard(
                name: "我的日历",
                role: "共 \(runtime.events.count) 条日程 · 本月 \(runtime.occurrenceCount(inMonthOf: runtime.today)) 项安排",
                badge: "\(runtime.events.count) 条日程",
                stats: [
                    ProfileStat(title: "今日日程", value: "\(runtime.occurrences(on: runtime.today).count) 项"),
                    ProfileStat(title: "本周日程", value: "\(runtime.occurrenceCount(inWeekOf: runtime.today)) 项"),
                    ProfileStat(title: "本月日程", value: "\(runtime.occurrenceCount(inMonthOf: runtime.today)) 项")
                ]
            )
            ModuleSwitcherSection()
            LaunchPreferenceSection()
            SidebarSettingSection()
            preferencesCard
            reminderCard
            DataBackupCard(
                module: .calendar,
                summary: "\(runtime.events.count) 条日程 · 每周从周\(runtime.weekStartsOnMonday ? "一" : "日")开始 · \(runtime.showLunar ? "显示农历" : "不显示农历")",
                exportData: { try runtime.makeBackupData() },
                importData: { try runtime.restoreBackup($0) }
            )
            ChangelogEntryCard { router.push(.changelog()) }
            aboutCard
        }
        .task {
            authStatus = await NotificationService.authorizationStatus()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            Task {
                authStatus = await NotificationService.authorizationStatus()
            }
        }
    }

    // MARK: - 日历偏好

    private var preferencesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "日历偏好", subtitle: "影响月历的排列方式与新建日程的默认选项")
            AuroraCard(padding: 16) {
                VStack(spacing: 12) {
                    SidebarToggleRow(
                        symbol: "calendar",
                        title: "每周从周一开始",
                        subtitle: "关闭后月历从周日开始排列",
                        isOn: $runtime.weekStartsOnMonday
                    )
                    Divider().overlay(theme.cardBorder)
                    SidebarToggleRow(
                        symbol: "moon.stars.fill",
                        title: "显示农历与节气",
                        subtitle: "在月历格子中显示农历、传统节日与二十四节气",
                        isOn: $runtime.showLunar
                    )
                    Divider().overlay(theme.cardBorder)
                    defaultReminderRow
                }
            }
        }
    }

    /// 新建日程默认提醒时机（下拉菜单选择）
    private var defaultReminderRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text("默认提醒")
                    .font(theme.font(.subheadline, weight: .medium))
                    .foregroundStyle(theme.textPrimary)
                Text("新建日程时默认选中的提醒时间，可在每条日程里单独修改")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            Menu {
                ForEach(CalendarReminderOption.allCases) { option in
                    Button {
                        runtime.defaultReminder = option
                    } label: {
                        if option == runtime.defaultReminder {
                            Label(option.title, systemImage: "checkmark")
                        } else {
                            Text(option.title)
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(runtime.defaultReminder.title)
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                .font(theme.font(.caption, weight: .semibold))
                .foregroundStyle(theme.accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(theme.accent.opacity(0.14), in: Capsule())
            }
        }
    }

    // MARK: - 提醒（本地通知）

    private var reminderCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "提醒", subtitle: "按日程设置的提醒时机，由系统本地通知按时提醒")
            AuroraCard(padding: 16) {
                VStack(spacing: 12) {
                    SidebarToggleRow(
                        symbol: "bell.badge.fill",
                        title: "日程提醒",
                        subtitle: "关闭后取消全部日程提醒；重新开启会按当前日程重新预约",
                        isOn: Binding(
                            get: { runtime.remindersEnabled },
                            set: { newValue in
                                runtime.remindersEnabled = newValue
                                if newValue {
                                    ensureNotificationPermission()
                                }
                            }
                        )
                    )
                    Divider().overlay(theme.cardBorder)
                    SidebarInfoRow(symbol: "bell.fill", title: "已预约提醒", value: "\(runtime.scheduledReminderCount) 条")
                    SidebarInfoRow(symbol: "checkmark.shield.fill", title: "系统通知权限", value: authStatusText)
                    SidebarInfoRow(
                        symbol: "square.grid.2x2.fill",
                        title: "桌面组件数据共享",
                        value: CalendarSharedStore.isSharedContainerAvailable ? "已开启" : "未开启"
                    )
                    if let groupID = CalendarSharedStore.resolvedGroupID {
                        Text("日程与偏好实时写入 App Group 共享容器（\(groupID)），桌面小组件刷新后即可看到最新日程。")
                            .font(theme.font(.caption2))
                            .foregroundStyle(theme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("当前安装包的签名没有授予任何 App Group 权限（重签时被剥离），桌面小组件读不到本机日程，只能显示日期、农历与节假日。请使用支持 App Groups 的开发者证书（付费 Apple Developer 账号）重签同一份 IPA，或改用 SideStore 等会自动分配 App Group 的安装方式；重签后无需修改任何设置。")
                            .font(theme.font(.caption2))
                            .foregroundStyle(theme.danger)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("提醒使用普通本地通知，由系统按时触发（App 不在前台也会弹出），不需要 App 在后台常驻，也不占用系统闹钟。最多预约未来 60 天内的 50 条提醒；重复日程会在每次打开日历、回到前台或零点后台刷新时自动向后续排。可在系统设置中随时关闭通知。")
                        .font(theme.font(.caption2))
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var authStatusText: String {
        switch authStatus {
        case .authorized: return "已允许"
        case .provisional: return "临时允许"
        case .ephemeral: return "临时允许"
        case .denied: return "已拒绝"
        case .notDetermined: return "未授权"
        @unknown default: return "未知"
        }
    }

    /// 打开提醒开关时请求通知权限；被拒绝时给出提示
    private func ensureNotificationPermission() {
        Task {
            let granted = await NotificationService.requestAuthorizationIfNeeded()
            authStatus = await NotificationService.authorizationStatus()
            if !granted {
                env.toast.show("通知权限未开启，请到系统设置中允许「小笼包」发送通知", symbol: "bell.slash.fill")
            }
        }
    }

    // MARK: - 关于

    private var aboutCard: some View {
        Button {
            router.push(.about(.calendar))
        } label: {
            AuroraCard(padding: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    Text("关于 \(ModuleID.calendar.displayName)")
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
