import SwiftUI

/// 律动模块专属的侧边栏内容
struct PulseSidebarContent: View {
    @EnvironmentObject private var router: ModuleRouter
    @EnvironmentObject private var sidebar: SidebarController
    @ObservedObject var runtime: PulseRuntime

    var body: some View {
        SidebarSection("训练控制") {
            if let workout = runtime.activeWorkout {
                SidebarActionRow(
                    symbol: "stop.circle.fill",
                    title: "结束「\(workout.name)」",
                    subtitle: "已用时 \(runtime.elapsedText) · 剩余 \(runtime.remainingWorkoutText)",
                    action: {
                        runtime.stopWorkout()
                    }
                )
            } else if let first = runtime.sortedWorkouts.first {
                SidebarActionRow(
                    symbol: "play.circle.fill",
                    title: "开始「\(first.name)」",
                    subtitle: "\(first.minutes) 分钟 · 约 \(first.kcal) 千卡",
                    action: {
                        runtime.startWorkout(first)
                    }
                )
            } else {
                SidebarActionRow(
                    symbol: "plus.circle.fill",
                    title: "还没有训练课程",
                    subtitle: "去训练页添加一套自定义课程",
                    action: {
                        sidebar.close()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            router.selectedTab = .pulseWorkouts
                        }
                    }
                )
            }
            SidebarActionRow(
                symbol: runtime.liveActivity.isActive ? "stop.circle.fill" : "capsule.fill",
                title: runtime.liveActivity.isActive ? "结束灵动岛实时活动" : "在灵动岛显示心率",
                subtitle: "当前心率 \(runtime.heartRate) BPM · \(runtime.heartZoneText)",
                action: {
                    runtime.toggleHeartActivity()
                }
            )
            SidebarToggleRow(
                symbol: "heart.fill",
                title: "灵动岛实时活动",
                subtitle: "关闭后将结束正在展示的活动",
                isOn: $runtime.liveActivityEnabled
            )
        }

        SidebarSection("心率偏好") {
            SidebarSliderRow(
                symbol: "heart.text.square.fill",
                title: "目标心率上限",
                value: $runtime.targetHeartRate,
                range: 110...170,
                step: 1,
                valueText: "\(Int(runtime.targetHeartRate)) BPM"
            )
            SidebarInfoRow(symbol: "waveform.path.ecg", title: "当前心率区间", value: runtime.heartZoneText)
        }

        SidebarSection("快捷入口") {
            SidebarActionRow(
                symbol: "waveform.path.ecg",
                title: "心率详情",
                subtitle: "查看实时曲线与区间分布",
                action: {
                    sidebar.close()
                    router.push(.pulseHeart())
                }
            )
            SidebarActionRow(
                symbol: "figure.run",
                title: "训练课程",
                subtitle: runtime.workouts.isEmpty ? "还没有课程，点击添加" : "共 \(runtime.workouts.count) 套课程",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .pulseWorkouts
                    }
                }
            )
        }

        SidebarSection("运行状态") {
            SidebarInfoRow(symbol: "cpu", title: "活跃后台资源", value: "\(runtime.activeResourceCount) 项")
            SidebarInfoRow(symbol: "clock", title: "模块运行时长", value: runtime.uptimeText)
            SidebarInfoRow(symbol: "heart.fill", title: "平均心率", value: "\(runtime.averageHeartRate) BPM")
        }
    }
}
