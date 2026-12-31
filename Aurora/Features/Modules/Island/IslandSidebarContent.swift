import SwiftUI

/// 灵动岛模块专属的侧边栏内容
struct IslandSidebarContent: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @EnvironmentObject private var sidebar: SidebarController
    @ObservedObject var runtime: IslandRuntime

    /// 新建组件回调（由模块根视图弹出编辑器）
    let onCreate: () -> Void

    var body: some View {
        SidebarSection("灵动岛") {
            if let active = runtime.activeComponent {
                SidebarInfoRow(symbol: "capsule.portrait.fill", title: "当前生效", value: active.name)
                SidebarActionRow(
                    symbol: "stop.circle.fill",
                    title: "结束灵动岛生效",
                    subtitle: runtime.isLiveActive ? "灵动岛与锁屏正在显示" : "当前未在系统灵动岛运行",
                    action: {
                        runtime.deactivate()
                    }
                )
            } else {
                SidebarActionRow(
                    symbol: "capsule.portrait.fill",
                    title: "还没有生效组件",
                    subtitle: "去预览页挑选一个组件生效",
                    action: {
                        sidebar.close()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            router.selectedTab = .islandPreview
                        }
                    }
                )
            }
            SidebarToggleRow(
                symbol: "capsule.fill",
                title: "实时活动同步",
                subtitle: "在灵动岛与锁屏显示生效组件",
                isOn: $runtime.liveActivityEnabled
            )
        }

        SidebarSection("快捷入口") {
            SidebarActionRow(
                symbol: "plus.circle.fill",
                title: "新建组件",
                subtitle: "添加一个新的灵动岛卡片",
                action: {
                    sidebar.close()
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 240_000_000)
                        onCreate()
                    }
                }
            )
            SidebarActionRow(
                symbol: "square.grid.2x2.fill",
                title: "组件工坊",
                subtitle: "管理全部 \(runtime.components.count) 个组件",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .islandStudio
                    }
                }
            )
            SidebarActionRow(
                symbol: "eye.fill",
                title: "效果预览",
                subtitle: "查看灵动岛 / 锁屏 / 桌面预览",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .islandPreview
                    }
                }
            )
        }

        SidebarSection("运行状态") {
            SidebarInfoRow(symbol: "cpu", title: "活跃后台资源", value: "\(runtime.activeResourceCount) 项")
            SidebarInfoRow(symbol: "clock", title: "模块运行时长", value: runtime.uptimeText)
            SidebarInfoRow(symbol: "capsule.portrait", title: "组件总数", value: "\(runtime.components.count) 个")
        }
    }
}
