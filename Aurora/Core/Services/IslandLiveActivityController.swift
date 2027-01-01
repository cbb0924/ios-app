import ActivityKit
import Combine
import Foundation

/// 自定义灵动岛组件（`IslandActivityAttributes`）的实时活动控制器。
///
/// 与专注 / 日历模块的 `LiveActivityController` 相互独立：
/// 只负责把用户选中的组件配置同步到灵动岛与锁屏，模块关闭时立即结束活动。
/// 时钟与含时间的日期由系统托管的 `TimeDataSource` 文本（iOS 18+）按分钟 / 秒边界自动刷新，
/// 格式与组件设置一致；因此前台不需要频繁更新状态；只在文案变化或跨天时才下发新的 `ContentState`。
@MainActor
final class IslandLiveActivityController: ObservableObject {

    /// 当前是否拥有一个正在进行的组件实时活动
    @Published private(set) var isActive = false

    /// 系统当前的实时活动
    private var activity: Activity<IslandActivityAttributes>?

    /// ActivityKit 要求实时活动的动态状态不超过 4KB（Data 以 base64 写入 JSON），
    /// 这里预留安全余量，超出时逐级压缩图标而不是直接丢掉图标。
    private static let stateByteBudget = 3500

    /// 系统是否允许发起实时活动（用户可在系统设置中关闭）
    var isSupported: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    // MARK: - 发起

    /// 启动（或复用已有活动并更新）组件实时活动
    /// - Parameters:
    ///   - spec: 组件配置
    ///   - date: 当前时间（扩展据此计算日期 / 农历）
    ///   - customIcons: 自定义图标缩略图（槽位名 → PNG 数据）
    ///   - iconSize: 图标显示尺寸（pt）
    func start(
        spec: IslandComponent,
        date: Date,
        customIcons: [String: Data] = [:],
        iconSize: Double = Double(IslandIconMetrics.defaultSize)
    ) {
        guard isSupported else { return }
        let content = ActivityContent(state: Self.makeState(spec: spec, date: date, customIcons: customIcons, iconSize: iconSize), staleDate: nil)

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

    /// 更新组件内容与自定义图标（仅在活动存在时生效）
    func update(
        spec: IslandComponent,
        date: Date,
        customIcons: [String: Data] = [:],
        iconSize: Double = Double(IslandIconMetrics.defaultSize)
    ) {
        guard let activity else { return }
        let content = ActivityContent(state: Self.makeState(spec: spec, date: date, customIcons: customIcons, iconSize: iconSize), staleDate: nil)
        Task { await activity.update(content) }
    }

    // MARK: - 后台跨天刷新

    /// 跨天刷新：用当前时间重新生成状态，更新当前所有正在显示的组件实时活动（不需要持有活动实例）。
    /// 由 `IslandMidnightRefresh` 在零点后通过系统后台刷新任务调用。
    /// - Returns: 是否找到了可更新的活动
    @discardableResult
    static func updateAllActive(
        spec: IslandComponent,
        date: Date,
        customIcons: [String: Data] = [:],
        iconSize: Double = Double(IslandIconMetrics.defaultSize)
    ) async -> Bool {
        let activities = Activity<IslandActivityAttributes>.activities
        guard !activities.isEmpty else { return false }
        let content = ActivityContent(state: makeState(spec: spec, date: date, customIcons: customIcons, iconSize: iconSize), staleDate: nil)
        for activity in activities {
            await activity.update(content)
        }
        return true
    }

    // MARK: - 状态组装

    /// 组装随活动下发的状态；自定义图标只带当前组件用到的槽位。
    ///
    /// 若整份状态超出体积预算，会依次尝试：原图 → 仅主图标 → 按档位压缩图标（缩小尺寸 / JPEG），
    /// 确保上传的图标能显示在灵动岛上，只有实在放不下时才回退为内置符号。
    private static func makeState(
        spec: IslandComponent,
        date: Date,
        customIcons: [String: Data],
        iconSize: Double
    ) -> IslandActivityAttributes.ContentState {
        let state = IslandActivityAttributes.ContentState(
            spec: spec,
            updatedAt: date,
            customIcons: nil,
            iconSize: iconSize
        )

        // 只挑选当前组件实际展示的图标槽位
        var payload: [String: Data] = [:]
        let slots = spec.kind == .icons ? [spec.leadingIcon, spec.trailingIcon] : [spec.leadingIcon]
        for slot in slots where payload[slot] == nil {
            if let data = customIcons[slot] { payload[slot] = data }
        }
        guard !payload.isEmpty else { return state }

        // 候选图标集合：全部 → 仅主图标（双图标组件时第二图标可省略）
        var candidates: [[String: Data]] = [payload]
        if payload.count > 1, let leading = customIcons[spec.leadingIcon] {
            candidates.append([spec.leadingIcon: leading])
        }

        // 压缩档位：0 表示不压缩，其余为单张图标允许的最大字节数
        for limit in [0, 1400, 1100, 850, 650, 450, 300, 180] {
            for candidate in candidates {
                var icons: [String: Data] = [:]
                var usable = true
                for (slot, data) in candidate {
                    if limit == 0 {
                        icons[slot] = data
                    } else if let shrunk = IslandCustomIconStore.compressedIconData(data, maxBytes: limit) {
                        icons[slot] = shrunk
                    } else {
                        usable = false
                        break
                    }
                }
                guard usable, !icons.isEmpty else { continue }
                var probe = state
                probe.customIcons = icons
                if let encoded = try? JSONEncoder().encode(probe), encoded.count <= Self.stateByteBudget {
                    return probe
                }
            }
        }
        return state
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
