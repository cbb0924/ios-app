import ActivityKit
import Foundation

/// 灵动岛 / 锁屏实时活动共享数据模型。
///
/// 该文件同时被主 App（负责发起与更新活动）和小组件扩展（负责渲染灵动岛与锁屏 UI）编译，
/// 因此只能依赖 ActivityKit 与 Foundation，不能引用主工程里的界面类型。
struct AuroraActivityAttributes: ActivityAttributes {

    /// 随活动状态实时变化的内容
    struct ContentState: Codable, Hashable {
        /// 主标题，例如"专注进行中"或训练名称
        var title: String
        /// 副标题，例如"保持心流，远离干扰"
        var subtitle: String
        /// 主要数值文本，例如"24:31"或"72"
        var valueText: String
        /// 数值单位，例如"剩余"、"BPM"
        var unit: String
        /// 进度 0...1，用于进度条
        var progress: Double
        /// 图标名称（SF Symbol）
        var symbol: String
        /// 最近一次更新时间
        var updatedAt: Date
    }

    /// 所属模块的 rawValue（"focus" / "pulse" / "vault"）
    var moduleRaw: String
    /// 会话名称，例如"专注"或"实时心率"
    var sessionName: String
}
