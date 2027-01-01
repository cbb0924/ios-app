import Combine
import Foundation
import SwiftUI
import UIKit
import WidgetKit

extension Notification.Name {
    /// 侧边栏「回到今天」：通知日历月视图跳回今天
    static let calendarJumpToToday = Notification.Name("aurora.calendar.jumpToToday")
    /// 侧边栏「新建日程」：通知日历月视图打开新建弹层
    static let calendarQuickAdd = Notification.Name("aurora.calendar.quickAdd")
}

/// 日历模块运行时。
///
/// 负责日程的增删改、月 / 日视图的日程展开、本地通知提醒、桌面小组件快照与跨天检测。
/// - 所有日程保存在本机（`ModuleDataStore`），同时写入 App Group 共享容器（`CalendarSharedStore`）
///   供桌面小组件实时读取；每次增删改、进入后台、回到前台、跨天都会立即刷新组件时间线；
/// - 提醒通过 `CalendarReminderScheduler` 生成并由系统本地通知按时触发，不依赖 App 后台常驻；
/// - 计时器与通知监听全部登记到 `BaseModuleRuntime`，切换模块时会被一次性终止。
@MainActor
final class CalendarRuntime: BaseModuleRuntime {

    // MARK: - 已发布状态

    /// 全部日程（修改后自动持久化、重排提醒并刷新桌面小组件）
    @Published var events: [CalendarEvent] = [] {
        didSet {
            guard !isRestoring else { return }
            handleEventsChanged()
        }
    }

    /// 月历是否从周一开始（关闭则从周日开始）
    @Published var weekStartsOnMonday: Bool = true {
        didSet {
            guard !isRestoring else { return }
            persist()
            publishSnapshot()
            reloadWidgets()
        }
    }

    /// 月历格子是否显示农历 / 节气 / 节日
    @Published var showLunar: Bool = true {
        didSet {
            guard !isRestoring else { return }
            persist()
            publishSnapshot()
            reloadWidgets()
        }
    }

    /// 新建日程时默认选中的提醒时机
    @Published var defaultReminder: CalendarReminderOption = .atTime {
        didSet {
            guard !isRestoring else { return }
            persist()
        }
    }

    /// 是否启用日程提醒（关闭后取消全部日程提醒）
    @Published var remindersEnabled: Bool = true {
        didSet {
            guard !isRestoring else { return }
            persist()
            if remindersEnabled {
                syncReminders(requestPermission: true)
            } else {
                NotificationService.cancelCalendarReminders()
                scheduledReminderCount = 0
            }
        }
    }

    /// 当前日期（跨天后由计时器 / 回到前台 / 零点后台刷新更新，驱动界面与组件刷新）
    @Published private(set) var today: Date = Date()

    /// 已登记的提醒条数（未来 60 天内，最多 50 条）
    @Published private(set) var scheduledReminderCount: Int = 0

    /// 操作提示（模块根视图监听并弹出 Toast 后清空）
    @Published var toastMessage: String?

    private let calendar: Calendar = .current
    private var isRestoring = true

    // MARK: - 初始化

    init() {
        super.init(moduleID: .calendar)
        if let stored = ModuleDataStore.load(CalendarBackup.self, module: .calendar) {
            self.events = stored.events
            self.weekStartsOnMonday = stored.weekStartsOnMonday
            self.showLunar = stored.showLunar
            self.defaultReminder = stored.defaultReminder
            self.remindersEnabled = stored.remindersEnabled
        }
        isRestoring = false
        // 初始化时把最新快照写好，确保小组件首次添加时能读到当前日程
        publishSnapshot()
    }

    // MARK: - 生命周期

    override func configure() {
        // 1) 每 20 秒检查一次是否跨天（零点后自动更新“今天”，刷新界面、提醒与桌面组件）
        let timer = makeTimer(every: 20.0) { [weak self] in
            self?.checkDayChange()
        }
        register(timer: timer)

        // 2) 回到前台时立即校正日期、重排提醒并刷新桌面组件
        let token = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleBecameActive()
            }
        }
        register(observer: token)

        // 3) 退到后台（即将回到桌面）时再写一次快照并刷新组件：
        //    WidgetKit 的 reload 在主 App 前台时会被系统延后，切到桌面时补一次能保证卡片立刻显示最新日程
        let backgroundToken = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleEnterBackground()
            }
        }
        register(observer: backgroundToken)

        // 4) 启动时重排一次提醒（不弹权限框），并预约零点后台刷新
        publishSnapshot()
        reloadWidgets()
        syncReminders(requestPermission: false)
        CalendarMidnightRefresh.schedule()
    }

    override func teardown() -> Int {
        // 提醒已交给系统本地通知托管，离开模块后仍会按时触发；这里只取消零点后台刷新任务
        CalendarMidnightRefresh.cancel()
        return 0
    }

    // MARK: - 跨天与刷新

    /// 检查是否跨过零点
    private func checkDayChange(force: Bool = false) {
        let now = Date()
        let changed = !calendar.isDate(now, inSameDayAs: today)
        guard changed || force else { return }
        today = now
        if changed {
            publishSnapshot()
            reloadWidgets()
            syncReminders(requestPermission: false)
        }
    }

    /// 进入后台：补写一次共享快照并刷新桌面组件（主 App 前台期间的 reload 可能被系统合并延后）
    private func handleEnterBackground() {
        checkDayChange()
        publishSnapshot()
        reloadWidgets()
    }

    /// 回到前台：校正“今天”，重写共享快照并刷新提醒 / 桌面组件的滚动窗口
    private func handleBecameActive() {
        let now = Date()
        if !calendar.isDate(now, inSameDayAs: today) {
            today = now
        }
        publishSnapshot()
        reloadWidgets()
        syncReminders(requestPermission: false)
        CalendarMidnightRefresh.schedule()
    }

    private func publishSnapshot() {
        let snapshot = CalendarSharedSnapshot(
            events: events,
            weekStartsOnMonday: weekStartsOnMonday,
            showLunar: showLunar,
            updatedAt: Date()
        )
        CalendarSharedStore.save(snapshot)
    }

    private func reloadWidgets() {
        for kind in CalendarMidnightRefresh.widgetKinds {
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
        }
        // 兜底：连同其它模块的卡片一起请求刷新，避免系统合并 / 缓存导致日历卡片停在旧快照
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// 按当前日程重新生成并登记提醒
    private func syncReminders(requestPermission: Bool) {
        let items = CalendarReminderScheduler.makeItems(
            events: events,
            remindersEnabled: remindersEnabled,
            now: Date()
        )
        scheduledReminderCount = items.count
        NotificationService.replaceCalendarReminders(items, requestPermission: requestPermission)
    }

    /// 请求通知权限（新建带提醒的日程 / 打开提醒开关时调用）
    @discardableResult
    func requestReminderPermissionIfNeeded() async -> Bool {
        await NotificationService.requestAuthorizationIfNeeded()
    }

    // MARK: - 计算属性

    /// 某一天的日程发生列表（全天优先，再按开始时间排序）
    func occurrences(on day: Date) -> [CalendarOccurrence] {
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(24 * 60 * 60)
        var result: [CalendarOccurrence] = []
        for event in events {
            result.append(contentsOf: event.occurrences(from: start, to: end, limit: 40, calendar: calendar))
        }
        return sortedForSameDay(result)
    }

    /// 某个日期区间内每天的日程发生（key 为 `yyyy-MM-dd`），多天 / 全天日程会展开到覆盖的每一天
    func occurrencesByDay(from start: Date, to end: Date) -> [String: [CalendarOccurrence]] {
        let startDay = calendar.startOfDay(for: start)
        let endDay = calendar.startOfDay(for: end)
        var map: [String: [CalendarOccurrence]] = [:]
        for event in events {
            let list = event.occurrences(from: startDay, to: endDay, limit: 300, calendar: calendar)
            for occurrence in list {
                let firstDay = calendar.startOfDay(for: occurrence.start)
                let lastDay = occurrence.lastCoveredDay(calendar: calendar)
                var cursor = firstDay < startDay ? startDay : firstDay
                while cursor <= lastDay && cursor < endDay {
                    map[CalendarDate.key(cursor, calendar: calendar), default: []].append(occurrence)
                    guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
                    cursor = next
                }
            }
        }
        return map
    }

    /// 从今天开始未来 `days` 天内的日程发生（按开始时间升序，可按分类筛选）
    func upcomingOccurrences(days: Int = 30, category: CalendarEventCategory? = nil) -> [CalendarOccurrence] {
        let start = calendar.startOfDay(for: today)
        guard let end = calendar.date(byAdding: .day, value: days, to: start) else { return [] }
        let filtered = category == nil ? events : events.filter { $0.category == category }
        var result: [CalendarOccurrence] = []
        for event in filtered {
            result.append(contentsOf: event.occurrences(from: start, to: end, limit: 200, calendar: calendar))
        }
        return result.sorted { lhs, rhs in
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            if lhs.event.isAllDay != rhs.event.isAllDay { return lhs.event.isAllDay }
            return lhs.minuteOfDay < rhs.minuteOfDay
        }
    }

    /// 下一项尚未结束的日程（含正在进行的日程），没有则返回 nil
    var nextOccurrence: CalendarOccurrence? {
        let now = Date()
        let start = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: 60, to: start) else { return nil }
        var all: [CalendarOccurrence] = []
        for event in events {
            all.append(contentsOf: event.occurrences(from: start, to: end, limit: 120, calendar: calendar))
        }
        return all.filter { occurrence in
            if occurrence.event.isAllDay {
                return occurrence.end >= start
            }
            return occurrence.end > now
        }
        .min { lhs, rhs in
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            return lhs.minuteOfDay < rhs.minuteOfDay
        }
    }

    /// 某个月内一共发生多少次日程（重复日程按实际次数计算）
    func occurrenceCount(inMonthOf date: Date) -> Int {
        let comps = calendar.dateComponents([.year, .month], from: date)
        guard let first = calendar.date(from: comps),
              let next = calendar.date(byAdding: .month, value: 1, to: first) else { return 0 }
        var count = 0
        for event in events {
            count += event.occurrences(from: first, to: next, limit: 400, calendar: calendar).count
        }
        return count
    }

    /// 某个日期所在周（7 天）内的日程发生次数
    func occurrenceCount(inWeekOf date: Date) -> Int {
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 7, to: start) else { return 0 }
        var count = 0
        for event in events {
            count += event.occurrences(from: start, to: end, limit: 200, calendar: calendar).count
        }
        return count
    }

    /// 下一项日程的倒计时文案（例如「15 分钟后」「2 小时后」「明天 · 全天」「进行中」）
    func countdownText(to occurrence: CalendarOccurrence, from now: Date = Date()) -> String {
        if occurrence.event.isAllDay {
            let days = calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: now),
                to: calendar.startOfDay(for: occurrence.start)
            ).day ?? 0
            if days <= 0 { return occurrence.lastCoveredDay(calendar: calendar) >= calendar.startOfDay(for: now) ? "今天 · 全天" : "已结束" }
            if days == 1 { return "明天 · 全天" }
            return "\(days) 天后 · 全天"
        }
        let interval = occurrence.start.timeIntervalSince(now)
        if interval <= 0 {
            return occurrence.end > now ? "进行中" : "已结束"
        }
        if interval < 60 * 60 {
            return "\(max(1, Int(interval / 60))) 分钟后"
        }
        if interval < 24 * 60 * 60 {
            return "\(Int(interval / 3600)) 小时后"
        }
        return "\(Int(interval / (24 * 60 * 60))) 天后"
    }

    /// 同一天内的排序：全天优先，其次按开始时刻，最后按标题
    private func sortedForSameDay(_ list: [CalendarOccurrence]) -> [CalendarOccurrence] {
        list.sorted { lhs, rhs in
            if lhs.event.isAllDay != rhs.event.isAllDay { return lhs.event.isAllDay }
            if lhs.minuteOfDay != rhs.minuteOfDay { return lhs.minuteOfDay < rhs.minuteOfDay }
            return lhs.event.title.localizedCompare(rhs.event.title) == .orderedAscending
        }
    }

    // MARK: - 日程操作

    func addEvent(_ event: CalendarEvent) {
        let normalized = event.normalized(calendar: calendar)
        events.insert(normalized, at: 0)
        Haptics.impact(.light)
        toastMessage = reminderToastText(for: normalized, prefix: "已添加日程")
    }

    func updateEvent(_ event: CalendarEvent) {
        let normalized = event.normalized(calendar: calendar)
        guard let index = events.firstIndex(where: { $0.id == normalized.id }) else { return }
        events[index] = normalized
        Haptics.impact(.light)
        toastMessage = reminderToastText(for: normalized, prefix: "已保存修改")
    }

    func deleteEvent(_ event: CalendarEvent) {
        events.removeAll { $0.id == event.id }
        Haptics.impact(.soft)
        toastMessage = "已删除日程「\(event.title)」"
    }

    private func reminderToastText(for event: CalendarEvent, prefix: String) -> String {
        guard event.reminder != .none else { return prefix }
        if remindersEnabled {
            return "\(prefix) · \(event.reminder.title)提醒"
        }
        return "\(prefix) · 日程提醒已在「我的」中关闭"
    }

    /// 日程或偏好变化后的统一同步：持久化 → 共享快照 → 刷新桌面组件 → 重排提醒
    private func handleEventsChanged() {
        persist()
        publishSnapshot()
        reloadWidgets()
        syncReminders(requestPermission: false)
    }

    // MARK: - 持久化与备份

    private func makeBackupPayload() -> CalendarBackup {
        CalendarBackup(
            events: events,
            weekStartsOnMonday: weekStartsOnMonday,
            showLunar: showLunar,
            defaultReminder: defaultReminder,
            remindersEnabled: remindersEnabled
        )
    }

    private func persist() {
        guard !isRestoring else { return }
        ModuleDataStore.save(makeBackupPayload(), module: .calendar)
    }

    /// 生成导出用的备份数据
    func makeBackupData() throws -> Data {
        try DataBackup.encode(module: .calendar, payload: makeBackupPayload())
    }

    /// 从备份数据恢复（覆盖当前全部日历数据，并重排提醒、刷新桌面组件）
    func restoreBackup(_ data: Data) throws {
        let payload = try DataBackup.decode(CalendarBackup.self, module: .calendar, from: data)
        isRestoring = true
        events = payload.events
        weekStartsOnMonday = payload.weekStartsOnMonday
        showLunar = payload.showLunar
        defaultReminder = payload.defaultReminder
        remindersEnabled = payload.remindersEnabled
        isRestoring = false
        persist()
        publishSnapshot()
        reloadWidgets()
        if remindersEnabled {
            syncReminders(requestPermission: false)
        } else {
            NotificationService.cancelCalendarReminders()
            scheduledReminderCount = 0
        }
    }
}
