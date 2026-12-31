import ActivityKit
import BackgroundTasks
import Foundation

/// 灵动岛网速 / 内存组件的后台刷新。
///
/// iOS 不允许 App 在后台持续运行，退到后台后本地计时器会被系统挂起。
/// 这里登记一个 `BGAppRefreshTask`（系统后台刷新任务）：由系统在合适时机
/// 短暂唤醒 App，现场采样一次网速与内存，把最新读数更新到正在显示的实时活动上。
///
/// - 每次唤醒只运行约 1~2 秒、不发起网络连接，耗电影响可以忽略；
/// - 刷新间隔由系统按使用习惯调度（最快约 15 分钟，实际可能更久），不是实时刷新；
/// - 用户关闭「设置 → 通用 → 后台 App 刷新」后不会执行，只保留前台刷新；
/// - 真正的秒级 / 分钟级后台实时更新需要服务端通过 APNs 推送 Live Activity，
///   本项目没有服务端，所以采用系统后台刷新的折中方案。
@MainActor
enum IslandBackgroundRefresh {

    /// 后台刷新任务标识（与 Info.plist 中 `BGTaskSchedulerPermittedIdentifiers` 一致）
    static let taskIdentifier = "com.cbb0924.aurora.island.refresh"

    /// 最早多久之后允许系统唤醒（系统只把它当作下限，实际时间由系统决定）
    private static let earliestInterval: TimeInterval = 15 * 60

    // MARK: - 注册与调度

    /// 注册后台刷新任务（需在 App 启动完成前调用一次）
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            // 切回主线程处理：ActivityKit 与运行时状态都在主线程
            Task { @MainActor in
                handle(refreshTask)
            }
        }
    }

    /// 请求下一次后台刷新
    static func schedule() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: earliestInterval)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // 模拟器或系统未允许后台刷新时会失败，静默忽略即可
        }
    }

    /// 取消已请求的后台刷新（离开灵动岛模块或不再显示实时活动时调用）
    static func cancel() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
    }

    // MARK: - 后台执行

    /// 处理一次后台刷新：先排下一次，再执行采样与更新
    private static func handle(_ task: BGAppRefreshTask) {
        schedule()
        let work = Task { @MainActor in
            let success = await performRefresh()
            task.setTaskCompleted(success: success)
        }
        task.expirationHandler = {
            work.cancel()
        }
    }

    /// 读取生效中的组件，采样一次内存与网速并更新实时活动
    private static func performRefresh() async -> Bool {
        // 当前没有正在显示的灵动岛实时活动时无需刷新
        guard !Activity<IslandActivityAttributes>.activities.isEmpty else { return true }
        guard let stored = ModuleDataStore.load(IslandBackup.self, module: .island),
              let activeID = stored.activeComponentID,
              let component = stored.components.first(where: { $0.id == activeID }) else {
            return true
        }
        // 只有网速 / 内存组件需要后台刷新
        guard component.kind.usesSystemMetrics else { return true }

        // 两次采样相隔约 1.2 秒：第一次记录累计流量基准，第二次得到平均网速、并读取当前内存
        var sampler = IslandMetricsSampler()
        _ = sampler.sample(at: Date())
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        guard !Task.isCancelled else { return false }
        let metrics = sampler.sample(at: Date())

        // 只携带当前组件用到的自定义图标缩略图
        let thumbnails = IslandCustomIconStore.loadAll().thumbnails
        var payload: [String: Data] = [:]
        let slots = component.kind == .icons ? [component.leadingIcon, component.trailingIcon] : [component.leadingIcon]
        for slot in slots where payload[slot] == nil {
            if let data = thumbnails[slot] { payload[slot] = data }
        }

        return await IslandLiveActivityController.updateAllActive(
            spec: component,
            date: Date(),
            metrics: metrics,
            customIcons: payload,
            iconSize: stored.iconSize ?? Double(IslandIconMetrics.defaultSize)
        )
    }
}
