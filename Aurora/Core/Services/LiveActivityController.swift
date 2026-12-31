import ActivityKit
import Combine
import Foundation

/// 灵动岛 / 实时活动控制器。
///
/// 每个模块运行时都持有一个独立实例，模块被销毁（切换模块）时，
/// 会通过 `endImmediately()` 立即结束该模块发起的活动，避免残留占用与耗电。
@MainActor
final class LiveActivityController: ObservableObject {

    /// 当前是否拥有一个正在进行的实时活动
    @Published private(set) var isActive = false

    /// 系统当前的实时活动
    private var activity: Activity<AuroraActivityAttributes>?

    /// 当前系统是否允许发起实时活动（用户可在系统设置中关闭）
    var isSupported: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    // MARK: - 发起

    /// 发起一个实时活动；如果已存在则先结束旧活动。
    ///
    /// - Parameters:
    ///   - countdownStart / countdownEnd: 倒计时的起止时间。传入后锁屏与灵动岛会使用
    ///     系统托管的计时文本与进度条，App 退到后台被挂起时也会继续走；传 nil 则显示静态 `valueText`。
    func start(
        module: ModuleID,
        title: String,
        subtitle: String,
        valueText: String,
        unit: String,
        progress: Double,
        symbol: String,
        countdownStart: Date? = nil,
        countdownEnd: Date? = nil
    ) {
        guard isSupported else { return }
        if activity != nil {
            endImmediately()
        }
        let attributes = AuroraActivityAttributes(moduleRaw: module.rawValue, sessionName: title)
        let state = AuroraActivityAttributes.ContentState(
            title: title,
            subtitle: subtitle,
            valueText: valueText,
            unit: unit,
            progress: min(max(progress, 0), 1),
            symbol: symbol,
            updatedAt: Date(),
            countdownStart: countdownStart,
            countdownEnd: countdownEnd
        )
        do {
            let created = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: nil),
                pushType: nil
            )
            self.activity = created
            self.isActive = true
        } catch {
            // 用户关闭了实时活动权限或系统繁忙时，静默降级即可，不影响 App 其它功能
            self.activity = nil
            self.isActive = false
        }
    }

    // MARK: - 更新

    /// 更新实时活动的内容（仅在活动进行中生效）。
    ///
    /// `countdownStart` / `countdownEnd` 默认为 nil，即清空托管倒计时、回到静态文本；
    /// 需要让倒计时继续由系统托管时，请传入最新的起止时间。
    func update(
        valueText: String,
        subtitle: String? = nil,
        progress: Double? = nil,
        unit: String? = nil,
        countdownStart: Date? = nil,
        countdownEnd: Date? = nil
    ) {
        guard let activity else { return }
        var state = activity.content.state
        state.valueText = valueText
        if let subtitle { state.subtitle = subtitle }
        if let progress { state.progress = min(max(progress, 0), 1) }
        if let unit { state.unit = unit }
        state.countdownStart = countdownStart
        state.countdownEnd = countdownEnd
        state.updatedAt = Date()
        let content = ActivityContent(state: state, staleDate: nil)
        Task { await activity.update(content) }
    }

    // MARK: - 结束

    /// 正常结束实时活动（用户主动关闭 / 计时结束）
    func end() {
        guard let activity else {
            isActive = false
            return
        }
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
        self.activity = nil
        self.isActive = false
    }

    /// 立即结束实时活动并返回是否真的结束了一个活动（用于资源统计）
    @discardableResult
    func endImmediately() -> Bool {
        let hadActivity = activity != nil || isActive
        if let activity {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        activity = nil
        isActive = false
        return hadActivity
    }

    /// 清理应用启动前遗留的全部实时活动（例如上次异常退出）
    static func endAllStaleActivities() {
        for activity in Activity<AuroraActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        // 同时清理灵动岛组件模块遗留的实时活动
        IslandLiveActivityController.endAllStale()
    }
}
