import ActivityKit
import SwiftUI
import WidgetKit

/// 灵动岛组件实时活动 UI。
///
/// 主 App 的灵动岛模块通过 `IslandLiveActivityController` 发起活动，
/// 这里负责渲染真实灵动岛的展开态、紧凑态、最小态以及锁屏 / 通知中心卡片。
///
/// 时钟与含时间的日期使用 `IslandSystemClockText`：按组件设置显示（「时:分」不带秒，「时:分:秒」才到秒），
/// iOS 18+ 通过 `TimeDataSource` 由系统在分钟 / 秒边界持续推进，App 退到后台被挂起后仍会走动；
/// iOS 17 退化为格式正确的静态时间。这里向全部区域注入 `islandTickingClock = true` 以启用该逻辑。
/// 日期 / 农历 / 节气 / 倒计时天数在跨天时由 `IslandMidnightRefresh` 后台刷新状态。
struct IslandLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: IslandActivityAttributes.self) { context in
            IslandLockScreenLiveView(
                spec: context.state.spec,
                date: context.state.updatedAt,
                customIcons: context.state.customIcons ?? [:],
                iconSize: CGFloat(context.state.iconSize ?? Double(IslandIconMetrics.defaultSize))
            )
            .activityBackgroundTint(.clear)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    // 按胶囊布局分发：默认「图标 + 名称」，「图标在右」时改为数值信息在左
                    IslandExpandedLeadingSlot(
                        spec: context.state.spec,
                        date: context.state.updatedAt,
                        live: true
                    )
                    .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
                    .environment(\.islandIconSize, CGFloat(context.state.iconSize ?? Double(IslandIconMetrics.defaultSize)))
                    // 实时活动：时钟改为系统托管文本（iOS 18+ TimeDataSource），按设置显示且挂后台持续刷新
                    .environment(\.islandTickingClock, true)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    // 按胶囊布局分发：默认数值在右，「图标在右」时改为图标 + 名称在右
                    IslandExpandedTrailingSlot(
                        spec: context.state.spec,
                        date: context.state.updatedAt,
                        live: true
                    )
                    .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
                    .environment(\.islandIconSize, CGFloat(context.state.iconSize ?? Double(IslandIconMetrics.defaultSize)))
                    // 实时活动：时钟改为系统托管文本（iOS 18+ TimeDataSource），按设置显示且挂后台持续刷新
                    .environment(\.islandTickingClock, true)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    IslandExpandedBottom(
                        spec: context.state.spec,
                        date: context.state.updatedAt
                    )
                    .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
                    .environment(\.islandIconSize, CGFloat(context.state.iconSize ?? Double(IslandIconMetrics.defaultSize)))
                    // 实时活动：时钟改为系统托管文本（iOS 18+ TimeDataSource），按设置显示且挂后台持续刷新
                    .environment(\.islandTickingClock, true)
                }
            } compactLeading: {
                IslandCompactLeading(
                    spec: context.state.spec,
                    date: context.state.updatedAt,
                    live: true
                )
                .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
                .environment(\.islandIconSize, CGFloat(context.state.iconSize ?? Double(IslandIconMetrics.defaultSize)))
                // 实时活动：时钟改为系统托管文本（iOS 18+ TimeDataSource），按设置显示且挂后台持续刷新
                .environment(\.islandTickingClock, true)
            } compactTrailing: {
                IslandCompactTrailing(
                    spec: context.state.spec,
                    date: context.state.updatedAt,
                    live: true
                )
                .environment(\.islandCustomIcons, context.state.customIcons ?? [:])
                .environment(\.islandIconSize, CGFloat(context.state.iconSize ?? Double(IslandIconMetrics.defaultSize)))
                // 实时活动：时钟改为系统托管文本（iOS 18+ TimeDataSource），按设置显示且挂后台持续刷新
                .environment(\.islandTickingClock, true)
            } minimal: {
                // 最小态只显示主图标，尺寸固定 15pt
                IslandCompactIcon(spec: context.state.spec, sizeOverride: 15)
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
    /// 自定义图标缩略图（槽位名 → PNG 数据）
    var customIcons: [String: Data] = [:]
    /// 图标尺寸设置（pt）
    var iconSize: CGFloat = IslandIconMetrics.defaultSize

    var body: some View {
        IslandCardView(spec: spec, date: date, live: true)
            .environment(\.islandCustomIcons, customIcons)
            .environment(\.islandIconSize, iconSize)
            // 实时活动（锁屏横幅）：时钟同样交给系统托管文本，按设置显示且挂后台持续刷新
            .environment(\.islandTickingClock, true)
            .frame(height: 122)
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
    }
}
