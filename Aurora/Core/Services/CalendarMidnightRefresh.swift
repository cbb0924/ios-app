import BackgroundTasks
import Foundation
import WidgetKit

/// 日历跨天后台刷新（日期跳转 / 桌面组件刷新 / 重复日程提醒续排）。
///
/// 本地通知由系统按时触发，但重复日程的提醒只预排未来 60 天，桌面小组件的日程快照也需要在跨天后更新。
/// 这里登记一个 `BGAppRefreshTask`，请求系统在下一个本地零点前后唤醒 App 一次：
/// 1. 把最新日程写入共享快照并刷新日历桌面小组件的时间线；
/// 2. 重新生成提醒（补上滚动窗口新进入未来 60 天的那一天）；
/// 3. 再排下一个零点后的刷新请求。
///
/// 桌面小组件本身也一次生成未来 7 天的时间线条目，即便后台刷新被系统延后，跨天日期与月历也会由系统自动切换。
@MainActor
enum CalendarMidnightRefresh {

    /// 后台刷新任务标识（与 Info.plist 中 `BGTaskSchedulerPermittedIdentifiers` 一致）
    static let taskIdentifier = "com.cbb0924.aurora.calendar.refresh"

    /// 需要刷新的日历小组件 kind
    static let widgetKinds = ["AuroraCalendarWidget", "AuroraCalendarDailyWidget"]

    // MARK: - 注册与调度

    /// 注册后台刷新任务（需在 App 启动完成前调用一次）
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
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

    /// 请求在下一个零点附近唤醒一次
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

    /// 处理一次后台刷新：先排下一次，再刷新快照、提醒与桌面组件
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

    /// 读取已保存的日程，刷新共享快照、重排提醒并刷新桌面日历组件
    private static func performRefresh() async -> Bool {
        let backup = ModuleDataStore.load(CalendarBackup.self, module: .calendar) ?? CalendarBackup()
        let now = Date()
        let snapshot = CalendarSharedSnapshot(
            events: backup.events,
            weekStartsOnMonday: backup.weekStartsOnMonday,
            showLunar: backup.showLunar,
            updatedAt: now
        )
        CalendarSharedStore.save(snapshot)
        for kind in widgetKinds {
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
        }
        CalendarReminderScheduler.rebuild(
            events: backup.events,
            remindersEnabled: backup.remindersEnabled,
            requestPermission: false
        )
        return true
    }
}
