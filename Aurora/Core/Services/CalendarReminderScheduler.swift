import Foundation

/// 日历提醒调度器。
///
/// 把日程（含重复日程）展开成未来一段时间内的具体提醒，并交给 `NotificationService` 登记为系统本地通知：
/// - 只登记未来 60 天内、触发时间晚于当前时间的提醒；
/// - 按触发时间升序最多保留 50 条（系统单个 App 待处理通知上限为 64 条，给专注模块留足余量）；
/// - 重复日程在每次打开模块、回到前台或零点后台刷新时自动向后滚动续排；
/// - 每条提醒的标识包含日程 ID + 发生日期 + 提前量，重复生成时可直接覆盖旧提醒，不会重复弹出。
enum CalendarReminderScheduler {

    /// 向后排期的天数窗口
    static let horizonDays = 60
    /// 最多登记的提醒条数
    static let maxReminders = 50

    /// 生成需要登记的提醒条目（按触发时间升序、已截断到上限）
    static func makeItems(
        events: [CalendarEvent],
        remindersEnabled: Bool,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [NotificationService.CalendarReminderItem] {
        guard remindersEnabled else { return [] }
        let start = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: horizonDays, to: start) else { return [] }

        var items: [NotificationService.CalendarReminderItem] = []
        for event in events {
            guard let lead = event.reminder.leadSeconds else { continue }
            let occurrences = event.occurrences(from: start, to: end, limit: 120, calendar: calendar)
            for occurrence in occurrences {
                let fireDate = occurrence.start.addingTimeInterval(-lead)
                guard fireDate.timeIntervalSince(now) > 1 else { continue }
                let identifier = NotificationService.calendarReminderPrefix
                    + "\(event.id.uuidString).\(CalendarDate.key(occurrence.day, calendar: calendar)).\(Int(lead))"
                items.append(
                    NotificationService.CalendarReminderItem(
                        id: identifier,
                        fireDate: fireDate,
                        title: event.title,
                        body: bodyText(for: event, occurrence: occurrence, calendar: calendar)
                    )
                )
            }
        }
        items.sort { $0.fireDate < $1.fireDate }
        if items.count > maxReminders {
            items = Array(items.prefix(maxReminders))
        }
        return items
    }

    /// 全量重建日历提醒
    static func rebuild(events: [CalendarEvent], remindersEnabled: Bool, requestPermission: Bool) {
        let items = makeItems(events: events, remindersEnabled: remindersEnabled)
        NotificationService.replaceCalendarReminders(items, requestPermission: requestPermission)
    }

    /// 通知正文：时间 + 分类，例如「1月1日 周五 14:00–15:00 · 工作」
    private static func bodyText(
        for event: CalendarEvent,
        occurrence: CalendarOccurrence,
        calendar: Calendar
    ) -> String {
        let dayText = "\(CalendarDate.monthDayText(occurrence.start, calendar: calendar)) \(CalendarDate.weekdayText(occurrence.start, calendar: calendar))"
        if event.isAllDay {
            let lastDay = occurrence.end
            let span = calendar.dateComponents([.day], from: calendar.startOfDay(for: occurrence.start), to: calendar.startOfDay(for: lastDay)).day ?? 0
            if span > 0 {
                return "\(dayText) · 全天日程（连续 \(span + 1) 天）· \(event.category.title)"
            }
            return "\(dayText) · 全天日程 · \(event.category.title)"
        }
        return "\(dayText) \(CalendarDate.timeText(occurrence.start))–\(CalendarDate.timeText(occurrence.end)) · \(event.category.title)"
    }
}
