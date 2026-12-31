import ActivityKit
import SwiftUI
import WidgetKit

/// 灵动岛组件实时活动 UI。
///
/// 主 App 的灵动岛模块通过 `IslandLiveActivityController` 发起活动，
/// 这里负责渲染真实灵动岛的展开态、紧凑态、最小态以及锁屏 / 通知中心卡片。
/// 网速 / 内存读数与自定义图标缩略图都随活动状态传入，并注入到视图环境中。
struct IslandLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: IslandActivityAttributes.self) { context in
            IslandLockScreenLiveView(
                spec: context.state.spec,
                date: context.state.updatedAt,
                metrics: context.state.metrics ?? IslandSystemMetrics(),
                customIcons: context.state.customIcons ?? [:]
            )
            .activityBackgroundTint(.clear)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    IslandExpandedLeading(
                        spec: context.state.spec,
                        date: context.state.updatedAt,
                        metrics: context.state.metrics ?? IslandSystemMetrics()
                    )
                    .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
                }
                DynamicIslandExpandedRegion(.trailing) {
                    IslandExpandedTrailing(
                        spec: context.state.spec,
                        date: context.state.updatedAt,
                        metrics: context.state.metrics ?? IslandSystemMetrics()
                    )
                    .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
                }
                DynamicIslandExpandedRegion(.bottom) {
                    IslandExpandedBottom(
                        spec: context.state.spec,
                        date: context.state.updatedAt,
                        metrics: context.state.metrics ?? IslandSystemMetrics()
                    )
                    .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
                }
            } compactLeading: {
                IslandCompactLeading(spec: context.state.spec)
                    .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
            } compactTrailing: {
                IslandCompactTrailing(
                    spec: context.state.spec,
                    date: context.state.updatedAt,
                    metrics: context.state.metrics ?? IslandSystemMetrics()
                )
                .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
            } minimal: {
                IslandCompactLeading(spec: context.state.spec, size: 15)
                    .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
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
    /// 网速 / 内存等系统读数
    var metrics: IslandSystemMetrics = IslandSystemMetrics()
    /// 自定义图标缩略图（槽位名 → PNG 数据）
    var customIcons: [String: Data] = [:]

    var body: some View {
        IslandCardView(spec: spec, date: date, metrics: metrics)
            .environment(\.islandCustomIcons, customIcons)
            .frame(height: 122)
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
    }
}
