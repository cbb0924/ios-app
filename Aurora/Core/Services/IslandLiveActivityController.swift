import ActivityKit
import Combine
import Foundation

/// 自定义灵动岛组件（`IslandActivityAttributes`）的实时活动控制器。
///
/// 与专注 / 律动模块的 `LiveActivityController` 相互独立：
/// 只负责把用户选中的组件配置同步到灵动岛与锁屏，模块关闭时立即结束活动。
@MainActor
final class IslandLiveActivityController: ObservableObject {

    /// 当前是否拥有一个正在进行的组件实时活动
    @Published private(set) var isActive = false

    /// 系统当前的实时活动
    private var activity: Activity<IslandActivityAttributes>?

    /// 系统是否允许发起实时活动（用户可在系统设置中关闭）
    var isSupported: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    // MARK: - 发起

    /// 启动（或复用已有活动并更新）组件实时活动
    func start(spec: IslandComponent, date: Date) {
        guard isSupported else { return }
        let state = IslandActivityAttributes.ContentState(spec: spec, updatedAt: date)
        let content = ActivityContent(state: state, staleDate: nil)

        // 已有活动时直接更新，避免灵动岛上出现重复的卡片
        if let existing = activity {
            Task { await existing.update(content) }
            isActive = true
            return
        }

        let attributes = IslandActivityAttributes(sessionName: spec.name)
        do {
            let created = try Activity.request(attributes: attributes, content: content, pushType: nil)
            activity = created
            isActive = true
        } catch {
            // 未授权实时活动或系统繁忙时静默降级，App 内预览仍然可用
            activity = nil
            isActive = false
        }
    }

    // MARK: - 更新

    /// 更新组件内容与时间（仅在活动存在时生效）
    func update(spec: IslandComponent, date: Date) {
        guard let activity else { return }
        var state = activity.content.state
        state.spec = spec
        state.updatedAt = date
        let content = ActivityContent(state: state, staleDate: nil)
        Task { await activity.update(content) }
    }

    // MARK: - 结束

    /// 结束实时活动
    func end() {
        guard let activity else {
            isActive = false
            return
        }
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
        self.activity = nil
        isActive = false
    }

    /// 立即结束并返回是否真的结束了一个活动（用于模块关闭时的资源统计）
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

    /// 清理应用启动前遗留的全部组件实时活动
    static func endAllStale() {
        for activity in Activity<IslandActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
