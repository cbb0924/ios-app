import Foundation

/// 法定节假日 / 调休补班类型
enum ChinaHolidayKind: String, Codable, Hashable {
    /// 法定放假（日历角标「休」）
    case holiday
    /// 调休上班（日历角标「班」）
    case makeupWorkday
}

/// 某一天的节假日或调休补班信息。
///
/// 主 App 与小组件扩展共用：月历角标、当日详情、日程分组、侧边栏与桌面组件都从这里读取，
/// 保证同一天在所有位置显示的放假 / 补班标记一致。
struct ChinaHolidayInfo: Equatable, Hashable {
    /// 放假或补班
    let kind: ChinaHolidayKind
    /// 节日名称，例如「春节」「国庆节」
    let name: String

    /// 角标文字：休 / 班
    var badgeText: String { kind == .holiday ? "休" : "班" }

    /// 完整说明，例如「春节假期」「春节调休补班」
    var detailText: String {
        kind == .holiday ? "\(name)假期" : "\(name)调休补班"
    }

    var isHoliday: Bool { kind == .holiday }
    var isMakeupWorkday: Bool { kind == .makeupWorkday }
}

/// 中国法定节假日与调休补班日历。
///
/// 数据整理自国务院办公厅发布的年度部分节假日安排通知（覆盖 2025–2027 年）：
/// - 放假区间内的每一天标记为「休」；
/// - 调休补班的周末标记为「班」；
/// - 其他年份或未收录日期返回 `nil`，界面不显示角标。
enum ChinaHolidayCalendar {

    /// 某一天对应的节假日 / 补班信息（按天缓存，月历 42 格批量查询也很快）
    static func info(for date: Date, calendar: Calendar = .current) -> ChinaHolidayInfo? {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = comps.year, let month = comps.month, let day = comps.day else { return nil }
        return entries[key(year: year, month: month, day: day)]
    }

    /// 按公历年月日直接查询
    static func info(year: Int, month: Int, day: Int) -> ChinaHolidayInfo? {
        entries[key(year: year, month: month, day: day)]
    }

    /// 某一天是否是周末（用于「周末但补班」的显示判断）
    static func isWeekend(_ date: Date, calendar: Calendar = .current) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        return weekday == 1 || weekday == 7
    }

    // MARK: - 数据

    /// 年份 * 10000 + 月份 * 100 + 日期
    private static func key(year: Int, month: Int, day: Int) -> Int {
        year * 10000 + month * 100 + day
    }

    /// 一条放假安排：放假起止 + 调休补班日
    private struct HolidayPlan {
        let year: Int
        let name: String
        let start: (month: Int, day: Int)
        let end: (month: Int, day: Int)
        /// 调休上班日：月份 + 日期
        var makeupDays: [(month: Int, day: Int)] = []
    }

    /// 年度节假日安排（2025–2027，来源：国务院办公厅通知）
    private static let plans: [HolidayPlan] = [
        // 2025 年
        HolidayPlan(year: 2025, name: "元旦", start: (1, 1), end: (1, 1)),
        HolidayPlan(year: 2025, name: "春节", start: (1, 28), end: (2, 4), makeupDays: [(1, 26), (2, 8)]),
        HolidayPlan(year: 2025, name: "清明节", start: (4, 4), end: (4, 6)),
        HolidayPlan(year: 2025, name: "劳动节", start: (5, 1), end: (5, 5), makeupDays: [(4, 27)]),
        HolidayPlan(year: 2025, name: "端午节", start: (5, 31), end: (6, 2)),
        HolidayPlan(year: 2025, name: "国庆节", start: (10, 1), end: (10, 8), makeupDays: [(9, 28), (10, 11)]),

        // 2026 年
        HolidayPlan(year: 2026, name: "元旦", start: (1, 1), end: (1, 3), makeupDays: [(1, 4)]),
        HolidayPlan(year: 2026, name: "春节", start: (2, 15), end: (2, 23), makeupDays: [(2, 14), (2, 28)]),
        HolidayPlan(year: 2026, name: "清明节", start: (4, 4), end: (4, 6)),
        HolidayPlan(year: 2026, name: "劳动节", start: (5, 1), end: (5, 5), makeupDays: [(5, 9)]),
        HolidayPlan(year: 2026, name: "端午节", start: (6, 19), end: (6, 21)),
        HolidayPlan(year: 2026, name: "中秋节", start: (9, 25), end: (9, 27)),
        HolidayPlan(year: 2026, name: "国庆节", start: (10, 1), end: (10, 7), makeupDays: [(9, 20), (10, 10)]),

        // 2027 年
        HolidayPlan(year: 2027, name: "元旦", start: (1, 1), end: (1, 3)),
        HolidayPlan(year: 2027, name: "春节", start: (2, 5), end: (2, 13), makeupDays: [(1, 31), (2, 14)]),
        HolidayPlan(year: 2027, name: "清明节", start: (4, 3), end: (4, 5)),
        HolidayPlan(year: 2027, name: "劳动节", start: (5, 1), end: (5, 5), makeupDays: [(5, 8)]),
        HolidayPlan(year: 2027, name: "端午节", start: (6, 9), end: (6, 9)),
        HolidayPlan(year: 2027, name: "中秋节", start: (9, 15), end: (9, 15)),
        HolidayPlan(year: 2027, name: "国庆节", start: (10, 1), end: (10, 7), makeupDays: [(9, 26), (10, 9)])
    ]

    /// 展开后的 日期键 → 节假日信息 字典
    private static let entries: [Int: ChinaHolidayInfo] = makeEntries()

    private static func makeEntries() -> [Int: ChinaHolidayInfo] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone.current
        var map: [Int: ChinaHolidayInfo] = [:]

        for plan in plans {
            // 1) 放假区间逐天标记为「休」
            var comps = DateComponents()
            comps.year = plan.year
            comps.month = plan.start.month
            comps.day = plan.start.day
            comps.hour = 12
            guard let startDate = calendar.date(from: comps) else { continue }
            var endComps = DateComponents()
            endComps.year = plan.year
            endComps.month = plan.end.month
            endComps.day = plan.end.day
            endComps.hour = 12
            guard let endDate = calendar.date(from: endComps) else { continue }

            var cursor = startDate
            var guardCount = 0
            while cursor <= endDate, guardCount < 40 {
                let c = calendar.dateComponents([.year, .month, .day], from: cursor)
                if let y = c.year, let m = c.month, let d = c.day {
                    map[key(year: y, month: m, day: d)] = ChinaHolidayInfo(kind: .holiday, name: plan.name)
                }
                guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = next
                guardCount += 1
            }

            // 2) 调休补班日标记为「班」
            for makeup in plan.makeupDays {
                map[key(year: plan.year, month: makeup.month, day: makeup.day)] = ChinaHolidayInfo(
                    kind: .makeupWorkday,
                    name: plan.name
                )
            }
        }
        return map
    }
}
