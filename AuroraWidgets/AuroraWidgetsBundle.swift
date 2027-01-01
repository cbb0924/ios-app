import SwiftUI
import WidgetKit

/// 小组件扩展入口：四个模块的桌面小组件 + 可配置灵动岛卡片 + 两种实时活动 UI。
@main
struct AuroraWidgetsBundle: WidgetBundle {
    var body: some Widget {
        FocusWidget()
        FocusDailyWidget()
        CalendarWidget()
        CalendarDailyWidget()
        VaultWidget()
        VaultDailyWidget()
        IslandCardWidget()
        AuroraLiveActivityWidget()
        IslandLiveActivityWidget()
    }
}
