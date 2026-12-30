import SwiftUI
import WidgetKit

/// 小组件扩展入口：三个模块的桌面小组件 + 灵动岛实时活动 UI。
@main
struct AuroraWidgetsBundle: WidgetBundle {
    var body: some Widget {
        FocusWidget()
        PulseWidget()
        VaultWidget()
        AuroraLiveActivityWidget()
    }
}
