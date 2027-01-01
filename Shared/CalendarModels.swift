import Darwin
import Foundation
import SwiftUI

// MARK: - 日程分类

/// 日程分类：决定日程在月历、列表与小组件里的标识色与图标
enum CalendarEventCategory: String, CaseIterable, Codable, Identifiable, Hashable {
    case work
    case life
    case study
    case health
    case anniversary
    case other

    var id: String { rawValue }

    /// 中文名称
    var title: String {
        switch self {
        case .work: return "工作"
        case .life: return "生活"
        case .study: return "学习"
        case .health: return "健康"
        case .anniversary: return "纪念"
        case .other: return "其他"
        }
    }

    /// SF Symbol 图标名
    var symbol: String {
        switch self {
        case .work: return "briefcase.fill"
        case .life: return "house.fill"
        case .study: return "book.fill"
        case .health: return "heart.fill"
        case .anniversary: return "gift.fill"
        case .other: return "star.fill"
        }
    }

    /// 标识色（十六进制）——按浅色卡片背景调深，保证圆点、文字与标签清晰可读
    var accentHex: UInt32 {
        switch self {
        case .work: return 0x4C8AE8
        case .life: return 0x2FAE7C
        case .study: return 0xE08A2E
        case .health: return 0xE26278
        case .anniversary: return 0xC96BB8
        case .other: return 0x8173E0
        }
    }

    /// 分类颜色
    var color: Color { Color(hex: accentHex) }
}

// MARK: - 重复规则

/// 日程重复规则（简单按公历日期推进，不涉及复杂例外规则）
enum CalendarRepeatRule: String, CaseIterable, Codable, Identifiable, Hashable {
    case never
    case daily
    case weekly
    case monthly
    case yearly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .never: return "不重复"
        case .daily: return "每天"
        case .weekly: return "每周"
        case .monthly: return "每月"
        case .yearly: return "每年"
        }
    }
}

// MARK: - 提醒选项

/// 日程提醒时机：相对日程开始时间提前多久弹出本地通知
enum CalendarReminderOption: String, CaseIterable, Codable, Identifiable, Hashable {
    case none
    case atTime
    case min5
    case min15
    case min30
    case hour1
    case day1

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "不提醒"
        case .atTime: return "准时"
        case .min5: return "提前 5 分钟"
        case .min15: return "提前 15 分钟"
        case .min30: return "提前 30 分钟"
        case .hour1: return "提前 1 小时"
        case .day1: return "提前 1 天"
        }
    }

    /// 相对日程开始时间提前的秒数；`nil` 表示不提醒
    var leadSeconds: TimeInterval? {
        switch self {
        case .none: return nil
        case .atTime: return 0
        case .min5: return 5 * 60
        case .min15: return 15 * 60
        case .min30: return 30 * 60
        case .hour1: return 60 * 60
        case .day1: return 24 * 60 * 60
        }
    }
}

// MARK: - 日程模型

/// 一条日程。
///
/// 时间字段约定：
/// - 全天日程：`startDate` 与 `endDate` 都是当天零点，且 `endDate` 为**最后一天（含当天）**；
/// - 普通日程：`startDate` 为开始时刻，`endDate` 为结束时刻（晚于 `startDate`）。
struct CalendarEvent: Identifiable, Hashable, Codable {
    let id: UUID
    var title: String
    var notes: String
    var category: CalendarEventCategory
    var isAllDay: Bool
    var startDate: Date
    var endDate: Date
    var repeatRule: CalendarRepeatRule
    var reminder: CalendarReminderOption
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        category: CalendarEventCategory = .work,
        isAllDay: Bool = false,
        startDate: Date,
        endDate: Date,
        repeatRule: CalendarRepeatRule = .never,
        reminder: CalendarReminderOption = .atTime,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.category = category
        self.isAllDay = isAllDay
        self.startDate = startDate
        self.endDate = endDate < startDate ? startDate : endDate
        self.repeatRule = repeatRule
        self.reminder = reminder
        self.createdAt = createdAt
    }

    /// 是否为重复日程
    var isRepeating: Bool { repeatRule != .never }

    /// 规范化日程数据：补全标题、对齐全天日期、保证结束晚于开始（普通日程精确到分钟）
    func normalized(calendar: Calendar = .current) -> CalendarEvent {
        var copy = self
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.title = trimmed.isEmpty ? "未命名日程" : trimmed
        copy.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if copy.isAllDay {
            let startDay = calendar.startOfDay(for: startDate)
            var endDay = calendar.startOfDay(for: endDate)
            if endDay < startDay { endDay = startDay }
            copy.startDate = startDay
            copy.endDate = endDay
        } else {
            let start = CalendarDate.alignedToMinute(startDate, calendar: calendar)
            var end = CalendarDate.alignedToMinute(endDate, calendar: calendar)
            if end <= start {
                end = start.addingTimeInterval(60 * 60)
            }
            copy.startDate = start
            copy.endDate = end
        }
        return copy
    }

    /// 首轮日程覆盖到的最后一天（全天日程的结束日含当天；跨天普通日程取结束时刻所在自然日）
    func lastDay(calendar: Calendar = .current) -> Date {
        let startDay = calendar.startOfDay(for: startDate)
        if isAllDay {
            let endDay = calendar.startOfDay(for: endDate)
            return endDay < startDay ? startDay : endDay
        }
        if endDate <= startDate { return startDay }
        let endDay = calendar.startOfDay(for: endDate)
        // 结束时刻恰好落在零点时，说明最后一天是前一天
        if endDate == endDay, endDay > startDay {
            return calendar.date(byAdding: .day, value: -1, to: endDay) ?? startDay
        }
        return endDay < startDay ? startDay : endDay
    }

    /// 判断某个日期是否匹配重复规则（只看日期，不判断区间重叠）
    private func matchesRecurrence(onDay day: Date, calendar: Calendar) -> Bool {
        switch repeatRule {
        case .never:
            return calendar.isDate(day, inSameDayAs: startDate)
        case .daily:
            return true
        case .weekly:
            return calendar.component(.weekday, from: day) == calendar.component(.weekday, from: startDate)
        case .monthly:
            return calendar.component(.day, from: day) == calendar.component(.day, from: startDate)
        case .yearly:
            let lhs = calendar.dateComponents([.month, .day], from: day)
            let rhs = calendar.dateComponents([.month, .day], from: startDate)
            return lhs.month == rhs.month && lhs.day == rhs.day
        }
    }

    /// 以某个自然日为开始日构造一次具体发生（全天 / 跨天 / 重复的时长规则都在这里统一）
    private func makeOccurrence(startDay: Date, calendar: Calendar) -> CalendarOccurrence? {
        let baseStartDay = calendar.startOfDay(for: startDate)
        let startOnDay: Date
        if isAllDay {
            startOnDay = startDay
        } else {
            let time = calendar.dateComponents([.hour, .minute, .second], from: startDate)
            guard let composed = calendar.date(
                bySettingHour: time.hour ?? 0,
                minute: time.minute ?? 0,
                second: time.second ?? 0,
                of: startDay
            ) else {
                return nil
            }
            startOnDay = composed
        }

        let occurrenceEnd: Date
        if isAllDay {
            let last = lastDay(calendar: calendar)
            let span = max(0, calendar.dateComponents([.day], from: baseStartDay, to: last).day ?? 0)
            occurrenceEnd = calendar.date(byAdding: .day, value: span, to: startOnDay) ?? startOnDay
        } else {
            let duration = max(60, endDate.timeIntervalSince(startDate))
            occurrenceEnd = startOnDay.addingTimeInterval(duration)
        }
        return CalendarOccurrence(event: self, start: startOnDay, end: occurrenceEnd, day: startDay)
    }

    /// 生成与 `[rangeStart, rangeEnd)` 有重叠的全部发生（按开始时间升序），最多 `limit` 条。
    ///
    /// - 全天 / 跨天日程会覆盖连续的几天，在任意一天查询都能命中；
    /// - 重复日程按公历日期推进（每天 / 每周同星期 / 每月同日 / 每年同月日）；
    /// - 为避免异常数据导致长时间循环，单次最多推进 4000 天。
    func occurrences(
        from rangeStart: Date,
        to rangeEnd: Date,
        limit: Int = 400,
        calendar: Calendar = .current
    ) -> [CalendarOccurrence] {
        guard rangeEnd > rangeStart, limit > 0 else { return [] }
        let startDay = calendar.startOfDay(for: startDate)
        let last = lastDay(calendar: calendar)
        let spanDays = max(0, calendar.dateComponents([.day], from: startDay, to: last).day ?? 0)
        let rangeStartDay = calendar.startOfDay(for: rangeStart)
        let rangeEndDay = calendar.startOfDay(for: rangeEnd)
        let searchStart = calendar.date(byAdding: .day, value: -spanDays, to: rangeStartDay) ?? rangeStartDay
        let loopStart = max(startDay, calendar.startOfDay(for: searchStart))

        // 非重复日程只发生一次，直接判断是否与区间重叠
        if repeatRule == .never {
            guard let occ = makeOccurrence(startDay: startDay, calendar: calendar) else { return [] }
            let overlaps: Bool
            if isAllDay {
                overlaps = occ.lastCoveredDay(calendar: calendar) >= rangeStartDay && occ.start < rangeEnd
            } else {
                overlaps = occ.end > rangeStart && occ.start < rangeEnd
            }
            return overlaps ? [occ] : []
        }

        var result: [CalendarOccurrence] = []
        var cursor = loopStart
        var checked = 0
        while cursor < rangeEndDay, result.count < limit, checked < 4000 {
            checked += 1
            defer {
                cursor = calendar.date(byAdding: .day, value: 1, to: cursor) ?? rangeEndDay
            }
            guard matchesRecurrence(onDay: cursor, calendar: calendar) else { continue }
            guard let occ = makeOccurrence(startDay: cursor, calendar: calendar) else { continue }
            let overlaps: Bool
            if isAllDay {
                overlaps = occ.lastCoveredDay(calendar: calendar) >= rangeStartDay && occ.start < rangeEnd
            } else {
                overlaps = occ.end > rangeStart && occ.start < rangeEnd
            }
            if overlaps {
                result.append(occ)
            }
        }
        return result
    }
}

// MARK: - 日程发生

/// 日程在某个具体日期上的一次发生（重复日程会展开成多次发生，全天 / 跨天日程会覆盖多天）
struct CalendarOccurrence: Identifiable, Hashable {
    let event: CalendarEvent
    /// 本次发生的开始时间（全天日程为开始当天零点）
    let start: Date
    /// 本次发生的结束：全天日程为最后一天零点（含当天），普通日程为结束时刻
    let end: Date
    /// 本次发生的起始自然日（当天零点）
    let day: Date

    var id: String { "\(event.id.uuidString)-\(CalendarDate.key(day))" }

    /// 当天 0 点起的分钟数，用于同一天内排序
    var minuteOfDay: Int {
        let calendar = Calendar.current
        let comps = calendar.dateComponents([.hour, .minute], from: event.startDate)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    /// 这次发生覆盖到的最后一天（全天与跨天日程会连续覆盖多天）
    func lastCoveredDay(calendar: Calendar = .current) -> Date {
        let firstDay = calendar.startOfDay(for: start)
        if event.isAllDay {
            let last = calendar.startOfDay(for: end)
            return last < firstDay ? firstDay : last
        }
        let endDay = calendar.startOfDay(for: end)
        // 结束时刻恰好在零点时，最后覆盖日是前一天
        if end == endDay, endDay > firstDay {
            return calendar.date(byAdding: .day, value: -1, to: endDay) ?? firstDay
        }
        return endDay < firstDay ? firstDay : endDay
    }
}

// MARK: - 日期与文案工具

/// 日历模块与小组件共用的日期工具（只依赖 Foundation，保证两端显示一致）
enum CalendarDate {

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        formatter.timeZone = TimeZone.autoupdatingCurrent
        return formatter
    }()

    private static let weekdayNames = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]

    /// 完整日期键（yyyy-MM-dd），用于路由与分组
    static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    /// 由日期键还原当天零点
    static func date(fromKey key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        guard let date = calendar.date(from: comps) else { return nil }
        return calendar.startOfDay(for: date)
    }

    /// 把时间向下对齐到整分钟（去掉秒与毫秒，避免日程时间出现 14:03:27 这类零头）
    static func alignedToMinute(_ date: Date, calendar: Calendar = .current) -> Date {
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return calendar.date(from: comps) ?? date
    }

    /// 星期文案（周日…周六）
    static func weekdayText(_ date: Date, calendar: Calendar = .current) -> String {
        let weekday = calendar.component(.weekday, from: date)
        let index = min(max(weekday - 1, 0), 6)
        return weekdayNames[index]
    }

    /// 「1月1日」
    static func monthDayText(_ date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.month, .day], from: date)
        return "\(comps.month ?? 1)月\(comps.day ?? 1)日"
    }

    /// 「14:05」
    static func timeText(_ date: Date) -> String {
        timeFormatter.string(from: date)
    }

    /// 日期 + 时间的完整文案，例如「1月1日 周五 09:00」
    static func dayTimeText(_ date: Date, calendar: Calendar = .current) -> String {
        "\(monthDayText(date, calendar: calendar)) \(weekdayText(date, calendar: calendar)) \(timeText(date))"
    }
}

// MARK: - 月历网格

/// 月历网格中的一格（固定 6 行 × 7 列 = 42 格）
struct CalendarMonthCell: Identifiable, Hashable {
    let id: String
    let date: Date
    let dayNumber: Int
    let isInMonth: Bool
    let isToday: Bool
    /// 公历星期（1 = 周日 … 7 = 周六）
    let weekday: Int
    /// 格子下方的小字：节日 / 节气 / 节气优先，其次农历日（初一显示月份名）
    let lunarLabel: String
    /// 公历或农历节日 / 节气（非空时高亮显示）
    let festivalText: String?
    /// 法定节假日放假（休）或调休补班（班）信息（未收录的日期为 nil）
    let holiday: ChinaHolidayInfo?
}

/// 月历网格计算（App 月视图与桌面小组件共用，保证两边日期排列完全一致）
enum CalendarMonthGrid {

    /// 生成某年某月的 42 格月历
    /// - Parameters:
    ///   - year: 公历年
    ///   - month: 公历月（1...12）
    ///   - weekStartsOnMonday: 是否以周一作为每周第一天（false 为周日开头）
    ///   - today: 用于标记「今天」的日期
    ///   - showLunar: 是否显示农历 / 节气小字
    static func cells(
        year: Int,
        month: Int,
        weekStartsOnMonday: Bool,
        today: Date = Date(),
        showLunar: Bool = true,
        calendar: Calendar = .current
    ) -> [CalendarMonthCell] {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = 1
        guard let first = calendar.date(from: comps) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: first) // 1 = 周日 … 7 = 周六
        let offset = weekStartsOnMonday ? (firstWeekday + 5) % 7 : firstWeekday - 1
        guard let gridStart = calendar.date(byAdding: .day, value: -offset, to: first) else { return [] }

        var result: [CalendarMonthCell] = []
        result.reserveCapacity(42)
        for index in 0..<42 {
            guard let raw = calendar.date(byAdding: .day, value: index, to: gridStart) else { continue }
            let dayStart = calendar.startOfDay(for: raw)
            let c = calendar.dateComponents([.year, .month, .day, .weekday], from: dayStart)
            let info = ChineseCalendarInfo.info(for: dayStart)
            let festivalText = info.festival ?? info.solarTerm
            let lunarLabel: String
            if !showLunar {
                lunarLabel = ""
            } else if let festivalText {
                lunarLabel = festivalText
            } else if info.lunarDay == 1 {
                lunarLabel = info.lunarMonthName
            } else {
                lunarLabel = info.lunarDayName
            }
            result.append(
                CalendarMonthCell(
                    id: CalendarDate.key(dayStart, calendar: calendar),
                    date: dayStart,
                    dayNumber: c.day ?? 1,
                    isInMonth: (c.year ?? year) == year && (c.month ?? month) == month,
                    isToday: calendar.isDate(dayStart, inSameDayAs: today),
                    weekday: c.weekday ?? 1,
                    lunarLabel: lunarLabel,
                    festivalText: festivalText,
                    holiday: ChinaHolidayCalendar.info(for: dayStart, calendar: calendar)
                )
            )
        }
        return result
    }
}

// MARK: - 备份与小组件共享数据

/// 日历模块备份载荷（同时用于本机持久化、JSON 导入导出与零点后台刷新任务）
struct CalendarBackup: Codable {
    var events: [CalendarEvent] = []
    var weekStartsOnMonday: Bool = true
    var showLunar: Bool = true
    var defaultReminder: CalendarReminderOption = .atTime
    var remindersEnabled: Bool = true
}

/// 主 App 写给桌面小组件的轻量快照（事件 + 日历显示偏好）
struct CalendarSharedSnapshot: Codable {
    var events: [CalendarEvent] = []
    var weekStartsOnMonday: Bool = true
    var showLunar: Bool = true
    var updatedAt: Date = Date()

    /// 占位 / 预览用示例数据（仅用于小组件占位与画廊预览，不会写入存储）
    static var demo: CalendarSharedSnapshot {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: Date())
        let morning = calendar.date(byAdding: .hour, value: 9, to: day) ?? day
        let afternoon = calendar.date(byAdding: .hour, value: 14, to: day) ?? day
        let first = CalendarEvent(
            title: "项目周会",
            notes: "同步本周进度",
            category: .work,
            isAllDay: false,
            startDate: morning,
            endDate: calendar.date(byAdding: .hour, value: 1, to: morning) ?? morning.addingTimeInterval(3600),
            repeatRule: .weekly,
            reminder: .min15
        )
        let second = CalendarEvent(
            title: "健身打卡",
            notes: "",
            category: .health,
            isAllDay: false,
            startDate: afternoon,
            endDate: calendar.date(byAdding: .hour, value: 1, to: afternoon) ?? afternoon.addingTimeInterval(3600),
            repeatRule: .never,
            reminder: .atTime
        )
        return CalendarSharedSnapshot(events: [first, second], weekStartsOnMonday: true, showLunar: true)
    }
}

/// 主 App 与小组件之间的共享存储。
///
/// 主 App 每次修改日程 / 偏好后写入共享快照，小组件时间线提供者读取该快照渲染。
/// 共享通道使用 App Group 容器（组名不再写死）：
/// 1. 运行时通过 Security 框架的 `SecTaskCopyValueForEntitlement` 读取本进程实际拿到的
///    `com.apple.security.application-groups`——重签工具（AltStore / SideStore / Sideloadly 等）
///    常会在自己团队下另建一个可用的 App Group（如 `group.com.cbb0924.aurora.<TeamID>`）并把组名注入签名，
///    只有用系统实际授予的组才能取到共享容器；
/// 2. 再读侧载工具写入 Info.plist 的 `ALTAppGroups`；
/// 3. 最后退到工程声明的 `group.com.cbb0924.aurora`。
///
/// 容器内优先读写文件 `calendar-snapshot.json`（原子写入，跨进程立即可见），
/// 同时写 App Group `UserDefaults` 兼容旧数据；签名未保留任何 App Group 权限时回退到本机标准域
/// （此时小组件只能显示日期 / 月历 / 农历，读不到自定义日程，可在日历「我的」页查看共享状态）。
enum CalendarSharedStore {
    /// 工程声明的默认 App Group
    static let appGroupID = "group.com.cbb0924.aurora"
    private static let storageKey = "aurora.calendar.snapshot.v1"
    private static let fileName = "calendar-snapshot.json"

    /// 当前进程实际可用的 App Group（解析一次后缓存；nil 表示签名里没有任何可用的 App Group 权限）
    static let resolvedGroupID: String? = resolveGroupID()

    /// App Group 共享容器是否可用（签名未保留 App Groups 权限时为 false）
    static var isSharedContainerAvailable: Bool {
        resolvedGroupID != nil
    }

    /// App Group 容器目录
    private static var containerURL: URL? {
        guard let id = resolvedGroupID else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }

    /// App Group 容器内的快照文件（原子写入，跨进程即时可见）
    private static var snapshotFileURL: URL? {
        containerURL?.appendingPathComponent(fileName)
    }

    private static var sharedDefaults: UserDefaults? {
        guard let id = resolvedGroupID else { return nil }
        return UserDefaults(suiteName: id)
    }

    /// 写入共享快照：App Group 文件 + App Group 偏好 + 本机标准偏好（回退用）
    static func save(_ snapshot: CalendarSharedSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        if let fileURL = snapshotFileURL {
            try? data.write(to: fileURL, options: [.atomic])
        }
        sharedDefaults?.set(data, forKey: storageKey)
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    /// 读取共享快照：按「App Group 文件 → App Group 偏好 → 标准偏好」顺序取第一份可解码的数据
    static func load() -> CalendarSharedSnapshot {
        let fileData = snapshotFileURL.flatMap { try? Data(contentsOf: $0) }
        let candidates: [Data?] = [
            fileData,
            sharedDefaults?.data(forKey: storageKey),
            UserDefaults.standard.data(forKey: storageKey)
        ]
        for raw in candidates {
            if let data = raw, let snapshot = try? JSONDecoder().decode(CalendarSharedSnapshot.self, from: data) {
                return snapshot
            }
        }
        return CalendarSharedSnapshot()
    }

    // MARK: - App Group 发现

    /// 依次尝试：签名里实际授予的组 → 侧载工具写入 Info.plist 的组列表 → 工程默认组名，返回第一个可解析容器的组
    private static func resolveGroupID() -> String? {
        var candidates: [String] = []
        candidates.append(contentsOf: entitlementsAppGroups())
        if let altGroups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] {
            candidates.append(contentsOf: altGroups)
        }
        candidates.append(appGroupID)

        var seen = Set<String>()
        for id in candidates where !id.isEmpty && seen.insert(id).inserted {
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) != nil {
                return id
            }
        }
        return nil
    }

    /// 读取本进程签名中生效的 App Group 列表（`com.apple.security.application-groups`，兼容数组与单字符串两种形式）。
    ///
    /// `SecTaskCreateFromSelf` / `SecTaskCopyValueForEntitlement` 在 iOS 上不是公开头文件，改用 `dlsym` 动态查找，
    /// 找不到时静默返回空数组（回退到其它候选组名）。
    private static func entitlementsAppGroups() -> [String] {
        typealias CreateTaskFn = @convention(c) (UnsafeRawPointer?) -> UnsafeMutableRawPointer?
        typealias CopyValueFn = @convention(c) (UnsafeMutableRawPointer?, UnsafeRawPointer?, UnsafeMutableRawPointer?) -> UnsafeMutableRawPointer?

        guard let handle = dlopen("/System/Library/Frameworks/Security.framework/Security", RTLD_LAZY) else { return [] }
        defer { dlclose(handle) }
        guard let createSym = dlsym(handle, "SecTaskCreateFromSelf"),
              let copySym = dlsym(handle, "SecTaskCopyValueForEntitlement") else { return [] }
        let createTask = unsafeBitCast(createSym, to: CreateTaskFn.self)
        let copyValue = unsafeBitCast(copySym, to: CopyValueFn.self)

        guard let taskPtr = createTask(nil) else { return [] }
        let task = Unmanaged<CFTypeRef>.fromOpaque(UnsafeRawPointer(taskPtr))
        defer { task.release() }

        let key = "com.apple.security.application-groups" as CFString
        guard let valuePtr = copyValue(taskPtr, UnsafeRawPointer(Unmanaged.passUnretained(key).toOpaque()), nil) else { return [] }
        let value = Unmanaged<CFTypeRef>.fromOpaque(UnsafeRawPointer(valuePtr)).takeRetainedValue()
        if let groups = value as? [String] { return groups }
        if let single = value as? String { return [single] }
        return []
    }
}
