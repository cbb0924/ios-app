import Foundation

/// 中国农历 / 二十四节气 / 节日信息。
///
/// 只依赖 Foundation 的中文农历日历与节气近似公式，主 App 与小组件扩展共用，
/// 因此灵动岛、锁屏、桌面卡片与 App 内预览看到的农历信息完全一致。
struct ChineseCalendarInfo: Equatable {

    // MARK: - 农历

    /// 农历年：`Calendar(identifier: .chinese)` 给出的六十甲子序号（1...60，1 为甲子年），
    /// 注意它不是公历年份（2026 对应 43），干支与生肖必须按甲子循环序号换算
    let lunarYear: Int
    /// 农历月（1...12）
    let lunarMonth: Int
    /// 农历日（1...30）
    let lunarDay: Int
    /// 是否闰月
    let isLeapMonth: Bool
    /// 农历月名，例如「冬月」「闰六月」
    let lunarMonthName: String
    /// 农历日名，例如「初二」「廿三」
    let lunarDayName: String
    /// 完整农历文本，例如「冬月初二」
    var lunarText: String { lunarMonthName + lunarDayName }

    /// 干支纪年，例如「丙午」
    let ganZhiYear: String
    /// 生肖，例如「马」
    let zodiac: String
    /// 干支 + 生肖，例如「丙午马年」
    var ganZhiZodiac: String { "\(ganZhiYear)\(zodiac)年" }

    // MARK: - 节日与节气

    /// 公历节日（如「元旦」「国庆节」）
    let solarFestival: String?
    /// 农历节日（如「春节」「中秋节」；闰月不重复过节）
    let lunarFestival: String?
    /// 二十四节气（按近似公式计算，个别年份可能相差一天）
    let solarTerm: String?

    /// 最优先展示的节日：农历节日优先于公历节日
    var festival: String? { lunarFestival ?? solarFestival }

    /// 用于角标展示的文本：节日与节气可同时显示，例如「春节 · 立春」
    var badgeText: String? {
        let parts = [festival, solarTerm].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: - 计算入口

    /// 单日计算结果的包装类（NSCache 只能存放引用类型）
    private final class InfoBox {
        let value: ChineseCalendarInfo
        init(_ value: ChineseCalendarInfo) { self.value = value }
    }

    /// 按公历日期缓存结果：同一天内（预览每秒刷新、工坊多张卡片并行渲染）无需重复计算农历与节气
    private static let infoCache: NSCache<NSString, InfoBox> = {
        let cache = NSCache<NSString, InfoBox>()
        cache.countLimit = 16
        return cache
    }()

    /// 计算指定日期对应的农历、节日与节气信息（带按天缓存）
    static func info(for date: Date) -> ChineseCalendarInfo {
        let gregorian = Calendar(identifier: .gregorian)
        let key = "\(gregorian.component(.year, from: date))-\(gregorian.component(.month, from: date))-\(gregorian.component(.day, from: date))" as NSString
        if let cached = infoCache.object(forKey: key) {
            return cached.value
        }
        let info = compute(for: date)
        infoCache.setObject(InfoBox(info), forKey: key)
        return info
    }

    /// 实际的农历 / 节日 / 节气计算
    private static func compute(for date: Date) -> ChineseCalendarInfo {
        var chinese = Calendar(identifier: .chinese)
        chinese.timeZone = TimeZone.current
        let components = chinese.dateComponents([.year, .month, .day], from: date)
        let lunarYear = components.year ?? 2026
        let lunarMonth = min(max(components.month ?? 1, 1), 12)
        let lunarDay = min(max(components.day ?? 1, 1), 30)
        let isLeap = chinese.component(.isLeapMonth, from: date) != 0

        let monthNames = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "腊月"]
        let dayNames = [
            "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
            "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
            "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"
        ]
        let monthBase = monthNames[lunarMonth - 1]
        let monthName = isLeap ? "闰" + monthBase : monthBase
        let dayName = dayNames[lunarDay - 1]

        // 干支与生肖：`lunarYear` 是六十甲子序号（1 = 甲子），按 1 起始循环换算
        let stems = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
        let branches = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
        let zodiacs = ["鼠", "牛", "虎", "兔", "龙", "蛇", "马", "羊", "猴", "鸡", "狗", "猪"]
        let stemIndex = ((lunarYear - 1) % 10 + 10) % 10
        let branchIndex = ((lunarYear - 1) % 12 + 12) % 12
        let ganZhi = stems[stemIndex] + branches[branchIndex]
        let zodiac = zodiacs[branchIndex]

        // 公历信息
        let gregorian = Calendar(identifier: .gregorian)
        let month = gregorian.component(.month, from: date)
        let day = gregorian.component(.day, from: date)

        let solarFestival = solarFestivals["\(month)-\(day)"]
        var lunarFestival: String? = nil
        if !isLeap {
            lunarFestival = lunarFestivals["\(lunarMonth)-\(lunarDay)"]
        }
        // 除夕：农历腊月最后一天（次日为正月初一）
        if lunarMonth == 12, !isLeap, lunarFestival == nil {
            if let next = gregorian.date(byAdding: .day, value: 1, to: date) {
                let nextComponents = chinese.dateComponents([.month, .day], from: next)
                if nextComponents.month == 1, nextComponents.day == 1 {
                    lunarFestival = "除夕"
                }
            }
        }

        return ChineseCalendarInfo(
            lunarYear: lunarYear,
            lunarMonth: lunarMonth,
            lunarDay: lunarDay,
            isLeapMonth: isLeap,
            lunarMonthName: monthName,
            lunarDayName: dayName,
            ganZhiYear: ganZhi,
            zodiac: zodiac,
            solarFestival: solarFestival,
            lunarFestival: lunarFestival,
            solarTerm: solarTerm(month: month, day: day, year: gregorian.component(.year, from: date))
        )
    }

    // MARK: - 节日表

    /// 公历固定节日
    private static let solarFestivals: [String: String] = [
        "1-1": "元旦",
        "2-14": "情人节",
        "3-8": "妇女节",
        "3-12": "植树节",
        "4-1": "愚人节",
        "5-1": "劳动节",
        "5-4": "青年节",
        "6-1": "儿童节",
        "7-1": "建党节",
        "8-1": "建军节",
        "9-10": "教师节",
        "10-1": "国庆节",
        "10-31": "万圣夜",
        "11-11": "双十一",
        "12-24": "平安夜",
        "12-25": "圣诞节"
    ]

    /// 农历固定节日（闰月不过节）
    private static let lunarFestivals: [String: String] = [
        "1-1": "春节",
        "1-15": "元宵节",
        "2-2": "龙抬头",
        "5-5": "端午节",
        "7-7": "七夕节",
        "7-15": "中元节",
        "8-15": "中秋节",
        "9-9": "重阳节",
        "12-8": "腊八节",
        "12-23": "小年"
    ]

    // MARK: - 二十四节气

    /// 二十四节气名称，按公历月份两两排列（1 月为小寒、大寒）
    private static let termNames = [
        "小寒", "大寒", "立春", "雨水", "惊蛰", "春分",
        "清明", "谷雨", "立夏", "小满", "芒种", "夏至",
        "小暑", "大暑", "立秋", "处暑", "白露", "秋分",
        "寒露", "霜降", "立冬", "小雪", "大雪", "冬至"
    ]

    /// 21 世纪（2000-2099）各节气的寿星公式常数 C
    private static let termConstants: [Double] = [
        5.4055, 20.12, 3.87, 18.73, 5.63, 20.646,
        4.81, 20.1, 5.52, 21.04, 5.678, 21.37,
        7.108, 22.83, 7.5, 23.13, 7.646, 23.042,
        8.318, 23.438, 7.438, 22.36, 7.18, 21.94
    ]

    /// 按寿星公式估算某天是否为节气日（仅支持 2000-2099，极少数年份可能差一天）
    private static func solarTerm(month: Int, day: Int, year: Int) -> String? {
        guard year >= 2000, year <= 2099, (1...12).contains(month) else { return nil }
        let shortYear = Double(year % 100)
        let baseIndex = (month - 1) * 2
        for index in [baseIndex, baseIndex + 1] {
            guard termConstants.indices.contains(index), termNames.indices.contains(index) else { continue }
            // 1、2 月的节气在闰年计算时使用上一年份的闰年数
            let leapYears = index < 4 ? (year % 100 - 1) / 4 : (year % 100) / 4
            let expectedDay = Int(shortYear * 0.2422 + termConstants[index]) - leapYears
            if expectedDay == day {
                return termNames[index]
            }
        }
        return nil
    }
}
