import ActivityKit
import SwiftUI
import WidgetKit

/// 灵动岛组件实时活动 UI。
///
/// 主 App 的灵动岛模块通过 `IslandLiveActivityController` 发起活动，
/// 这里负责渲染真实灵动岛的展开态、紧凑态、最小态以及锁屏 / 通知中心卡片。
struct IslandLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: IslandActivityAttributes.self) { context in
            IslandLockScreenLiveView(spec: context.state.spec, date: context.state.updatedAt)
                .activityBackgroundTint(.clear)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    IslandExpandedLeading(spec: context.state.spec, date: context.state.updatedAt)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    IslandExpandedTrailing(spec: context.state.spec, date: context.state.updatedAt)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    IslandExpandedBottom(spec: context.state.spec, date: context.state.updatedAt)
                }
            } compactLeading: {
                IslandCompactLeading(spec: context.state.spec)
            } compactTrailing: {
                IslandCompactTrailing(spec: context.state.spec, date: context.state.updatedAt)
            } minimal: {
                IslandCompactLeading(spec: context.state.spec)
            }
            .keylineTint(Color(hex: context.state.spec.palette.accentHex))
            .widgetURL(URL(string: "aurora://module/island"))
        }
    }
}

/// 锁屏 / 通知中心实时活动横幅：直接复用组件卡片视图。
struct IslandLockScreenLiveView: View {
    let spec: IslandComponent
    let date: Date

    var body: some View {
        IslandCardView(spec: spec, date: date)
            .frame(height: 122)
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
    }
}
