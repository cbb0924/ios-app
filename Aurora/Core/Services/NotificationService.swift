import Foundation
import UserNotifications

/// 本地通知服务。
///
/// 设计取舍：
/// - 只使用系统标准的**本地通知**（`UNNotificationRequest`），由系统进程按时触发，
///   App 不需要在后台运行，也不需要服务端；
/// - 不申请闹钟类能力（不使用 AlarmKit、不占用系统闹钟），只弹普通横幅 + 提示音；
/// - 通知归属本 App 自己（`com.cbb0924.aurora`），不会影响其它应用与系统应用的通知；
/// - 每条提醒只注册 1 个待处理请求，到点后自动清除，常驻开销可以忽略。
enum NotificationService {

    // MARK: - 通知标识

    /// 专注 / 休息计时结束提醒
    static let phaseEndIdentifier = "aurora.focus.phaseEnd"
    /// 每日固定时间提醒
    static let dailyReminderIdentifier = "aurora.focus.dailyReminder"

    // MARK: - 权限

    /// 读取当前通知授权状态
    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// 请求通知权限（已经授权或拒绝过都不会重复弹窗）
    @discardableResult
    static func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        @unknown default:
            return false
        }
    }

    // MARK: - 计时结束提醒

    /// 预约「这一轮计时结束」提醒，触发时间 = 当前剩余时长（随用户设置的专注 / 休息时长动态变化）。
    /// 会覆盖上一条同类提醒，因此在倒计时开始、恢复、进入下一阶段时直接调用即可。
    static func schedulePhaseEnd(at date: Date, title: String, body: String, requestPermission: Bool = true) {
        cancelPhaseEnd()
        let interval = date.timeIntervalSinceNow
        guard interval > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: phaseEndIdentifier, content: content, trigger: trigger)
        Task {
            if requestPermission {
                guard await requestAuthorizationIfNeeded() else { return }
            }
            try? await UNUserNotificationCenter.current().add(request)
        }
    }

    /// 取消尚未触发的计时结束提醒（暂停、重置、跳过、离开模块时调用）
    static func cancelPhaseEnd() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [phaseEndIdentifier])
    }

    // MARK: - 每日固定时间提醒

    /// 预约每天固定时间的提醒（`repeats: true`，由系统按天触发，不依赖 App 运行）
    static func scheduleDaily(hour: Int, minute: Int, title: String, body: String, requestPermission: Bool = true) {
        cancelDaily()
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        var components = DateComponents()
        components.hour = min(23, max(0, hour))
        components.minute = min(59, max(0, minute))
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: dailyReminderIdentifier, content: content, trigger: trigger)
        Task {
            if requestPermission {
                guard await requestAuthorizationIfNeeded() else { return }
            }
            try? await UNUserNotificationCenter.current().add(request)
        }
    }

    /// 取消每日提醒
    static func cancelDaily() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [dailyReminderIdentifier])
    }

    // MARK: - 日历日程提醒

    /// 日历日程提醒的标识前缀
    static let calendarReminderPrefix = "aurora.calendar.event."

    /// 一条待登记的日历提醒
    struct CalendarReminderItem {
        /// 系统通知唯一标识（以 `calendarReminderPrefix` 开头）
        let id: String
        /// 提醒触发时间
        let fireDate: Date
        let title: String
        let body: String
    }

    /// 全量替换日历日程提醒：先移除旧的日程提醒，再按触发时间登记最新一批。
    ///
    /// 全部使用非重复的 `UNCalendarNotificationTrigger`（按年月日时分秒匹配本地时间），
    /// 由系统进程按时触发，App 被挂起或未运行也能准时弹出，不占用闹钟权限。
    /// - Parameter requestPermission: 为 true 时先请求通知授权（用于用户刚打开提醒开关 / 新建带提醒的日程）
    static func replaceCalendarReminders(_ items: [CalendarReminderItem], requestPermission: Bool = false) {
        let center = UNUserNotificationCenter.current()
        Task {
            if requestPermission {
                _ = await requestAuthorizationIfNeeded()
            }
            let pending = await center.pendingNotificationRequests()
            let stale = pending.map { $0.identifier }.filter { $0.hasPrefix(calendarReminderPrefix) }
            if !stale.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: stale)
            }
            for item in items where item.fireDate.timeIntervalSinceNow > 1 {
                let content = UNMutableNotificationContent()
                content.title = item.title
                content.body = item.body
                content.sound = .default
                let components = Calendar.current.dateComponents(
                    [.year, .month, .day, .hour, .minute, .second],
                    from: item.fireDate
                )
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let request = UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
                try? await center.add(request)
            }
        }
    }

    /// 取消全部日历日程提醒
    static func cancelCalendarReminders() {
        let center = UNUserNotificationCenter.current()
        Task {
            let pending = await center.pendingNotificationRequests()
            let ids = pending.map { $0.identifier }.filter { $0.hasPrefix(calendarReminderPrefix) }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
    }
}
