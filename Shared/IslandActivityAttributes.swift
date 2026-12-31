import ActivityKit
import Foundation

/// 自定义灵动岛组件的实时活动共享数据模型。
///
/// 主 App 负责发起与更新活动，小组件扩展负责渲染灵动岛与锁屏 UI。
/// 组件配置（`IslandComponent`）直接作为状态在两者之间传递，
/// 因此不需要 App Group 共享存储也能让自定义图标、日期格式、配色即时生效。
struct IslandActivityAttributes: ActivityAttributes {

    /// 随活动状态更新的内容
    struct ContentState: Codable, Hashable {
        /// 当前生效的组件配置
        var spec: IslandComponent
        /// 最近一次更新时间（扩展按该时刻计算日期 / 农历文案）
        var updatedAt: Date
    }

    /// 会话名称（组件名）
    var sessionName: String
}
