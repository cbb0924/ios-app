import SwiftUI

/// 小笼包（Aurora）应用入口。
///
/// 一个 App 内包含「专注 / 日历 / 账本 / 灵动岛」四个独立模块，可在"我的"页签中切换；
/// 同时提供灵动岛实时活动、桌面小组件与可拖动的模块侧边栏。
/// 各模块默认没有任何示例数据，所有数据由用户自定义并保存在本机，支持 JSON 导入导出。
@main
struct AuroraApp: App {
    @StateObject private var env = AppEnvironment()

    init() {
        // 注册后台刷新任务：零点后更新灵动岛的日期 / 农历 / 倒计时天数
        IslandMidnightRefresh.register()
        // 注册日历零点刷新任务：跨天后重排提醒并刷新桌面日历小组件
        CalendarMidnightRefresh.register()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(env)
        }
    }
}
