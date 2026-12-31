import ActivityKit
import BackgroundTasks
import Foundation

/// 灵动岛跨天刷新（日期 / 农历 / 节气节日 / 倒计时天数）。
///
/// iOS 不允许 App 在后台常驻运行，退到后台后本地计时器会被系统挂起：
/// 时钟与倒计时已交给系统托管文本（`Text(timerInterval:)`）逐秒刷新，
/// 但「日期、农历、节气节日以及倒计时的天数」依赖 `updatedAt` 计算，跨过零点后需要新的状态
/// （当天零点 → 次日零点的时钟计时区间也要靠这次状态刷新重置，否则会停在 24:00:00）。
///
/// 这里登记一个 `BGAppRefreshTask`，请求系统在下一个本地零点前后唤醒 App 一次，
/// 用当前时间重新生成实时活动状态，让锁屏与灵动岛上的日期 / 农历在后台也能翻篇；
/// App 回到前台时 `IslandRuntime` 的定时器也会立即检测到日期变化并刷新。
///
/// 注意：
/// - 唤醒时机由系统按使用习惯与电量调度，不保证零点整点执行；
/// - 用户关闭「设置 → 通用 → 后台 App 刷新」时不会执行，只保留前台刷新；
/// - 桌面小组件不依赖这个任务：它们的时间线一次生成未来 7 天的条目，跨天由系统切换。
@MainActor
enum IslandMidnightRefresh {

    /// 后台刷新任务标识（与 Info.plist 中 `BGTaskSchedulerPermittedIdentifiers` 一致）
    static let taskIdentifier = "com.cbb0924.aurora.island.refresh"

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

    /// 下一个本地零点（按当前时区）
    static func nextMidnight(after date: Date = Date()) -> Date {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? date.addingTimeInterval(24 * 60 * 60)
    }

    /// 请求在下一个零点附近唤醒一次（离开灵动岛模块或不再显示实时活动时取消）
    static func schedule() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = nextMidnight()
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // 模拟器或系统未允许后台刷新时会失败，静默忽略即可
        }
    }

    /// 取消已请求的跨天刷新
    static func cancel() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
    }

    // MARK: - 后台执行

    /// 处理一次后台刷新：先排下一次，再更新实时活动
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

    /// 读取生效中的组件，用当前时间更新全部正在显示的组件实时活动
    private static func performRefresh() async -> Bool {
        // 当前没有正在显示的灵动岛实时活动时无需刷新
        guard !Activity<IslandActivityAttributes>.activities.isEmpty else { return true }
        guard let stored = ModuleDataStore.load(IslandBackup.self, module: .island),
              let activeID = stored.activeComponentID,
              let component = stored.components.first(where: { $0.id == activeID }) else {
            return true
        }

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
            customIcons: payload,
            iconSize: stored.iconSize ?? Double(IslandIconMetrics.defaultSize)
        )
    }
}
