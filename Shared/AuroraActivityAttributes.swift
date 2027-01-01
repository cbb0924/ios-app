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
        /// 倒计时开始时间；与 `countdownEnd` 同时有值时，锁屏 / 灵动岛改用系统托管的计时文本
        /// （由系统逐秒渲染，App 被挂起后仍会继续走字）
        var countdownStart: Date? = nil
        /// 倒计时结束时间；为 nil 时视图回退到静态的 `valueText`（心率、已用时等场景）
        var countdownEnd: Date? = nil
    }

    /// 所属模块的 rawValue（"focus" / "calendar" / "vault"）
    var moduleRaw: String
    /// 会话名称，例如"专注"或"实时心率"
    var sessionName: String
}
