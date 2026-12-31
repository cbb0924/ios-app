import SwiftUI

/// 专注模块专属的侧边栏内容
struct FocusSidebarContent: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @EnvironmentObject private var sidebar: SidebarController
    @ObservedObject var runtime: FocusRuntime

    var body: some View {
        SidebarSection("专注控制") {
            SidebarActionRow(
                symbol: runtime.isTimerRunning ? "pause.circle.fill" : "play.circle.fill",
                title: runtime.isTimerRunning ? "暂停当前专注" : "开始一轮专注",
                subtitle: "剩余 \(runtime.remainingText)",
                action: {
                    runtime.toggleTimer()
                }
            )
            SidebarToggleRow(
                symbol: "capsule.fill",
                title: "灵动岛同步",
                subtitle: "在锁屏与灵动岛显示倒计时",
                isOn: $runtime.liveActivityEnabled
            )
        }

        SidebarSection("节奏设置") {
            SidebarSliderRow(
                symbol: "timer",
                title: "专注时长",
                value: $runtime.focusDurationMinutes,
                range: 1...180,
                step: 1,
                valueText: "\(Int(runtime.focusDurationMinutes.rounded())) 分钟"
            )
            SidebarSliderRow(
                symbol: "cup.and.saucer.fill",
                title: "休息时长",
                value: $runtime.restDurationMinutes,
                range: 1...60,
                step: 1,
                valueText: "\(Int(runtime.restDurationMinutes.rounded())) 分钟"
            )
            SidebarToggleRow(
                symbol: "arrow.triangle.2.circlepath",
                title: "自动开始休息",
                isOn: $runtime.autoStartRest
            )
        }

        SidebarSection("快捷入口") {
            SidebarActionRow(
                symbol: "chart.bar.xaxis",
                title: "专注洞察",
                subtitle: "查看近 7 天专注趋势",
                action: {
                    sidebar.close()
                    router.push(.focusInsight())
                }
            )
            SidebarActionRow(
                symbol: "checklist",
                title: "任务清单",
                subtitle: "还有 \(runtime.pendingTasks.count) 项待完成",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .focusTasks
                    }
                }
            )
        }

        SidebarSection("运行状态") {
            SidebarInfoRow(symbol: "cpu", title: "活跃后台资源", value: "\(runtime.activeResourceCount) 项")
            SidebarInfoRow(symbol: "clock", title: "模块运行时长", value: runtime.uptimeText)
            SidebarInfoRow(symbol: "checkmark.seal.fill", title: "已完成番茄", value: "\(runtime.completedSessions) 个")
        }
    }
}
