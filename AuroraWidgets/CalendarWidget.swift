import SwiftUI
import WidgetKit

// MARK: - 样式

/// 日历小组件专属配色（与 App 内日历模块的晨雾浅色 + 暖橙主题保持一致；扩展不引用主工程主题，故独立定义）
enum CalendarWidgetStyle {
    /// 主色：暖橙
    static let accent = Color(hex: 0xCE6A26)
    /// 主色高光（品牌图标渐变起点）
    static let accentBright = Color(hex: 0xE28A42)
    /// 辅助色：雾蓝
    static let accentSoft = Color(hex: 0x5E8FD9)
    static let onAccent = Color(hex: 0xFFFFFF)
    static let backgroundTop = Color(hex: 0xFAFBFE)
    static let backgroundBottom = Color(hex: 0xECF0F8)
    static let textPrimary = Color(hex: 0x1E2738)
    static let textSecondary = Color(hex: 0x5C6982)
    static let textTertiary = Color(hex: 0x95A0B8)
    static let chip = Color(hex: 0xE7EDF6)
    /// 左右分栏的细分隔线
    static let divider = Color(hex: 0x1E2738).opacity(0.08)
    /// 法定节假日「休」角标色
    static let holiday = Color(hex: 0xD94F5C)
    /// 调休补班「班」角标色
    static let makeup = Color(hex: 0x4F7FCB)
}

/// 本文件内的样式简写
private typealias WStyle = CalendarWidgetStyle

// MARK: - 数据计算

/// 日历小组件的只读数据计算：当天发生、月历圆点、下一项日程与时间文案。
///
/// 全部基于 `Shared/CalendarModels.swift` 的共享模型计算，因此小组件与 App 内月历 / 列表看到的是同一份结果。
enum CalendarWidgetData {

    /// 某一天的全部发生（全天 / 跨天 / 重复日程展开后，按「全天优先、再按开始时间」排序）
    static func occurrences(
        on day: Date,
        snapshot: CalendarSharedSnapshot,
        calendar: Calendar = .current
    ) -> [CalendarOccurrence] {
        let dayStart = calendar.startOfDay(for: day)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return [] }
        let list = snapshot.events.flatMap {
            $0.occurrences(from: dayStart, to: dayEnd, limit: 20, calendar: calendar)
        }
        return sorted(list)
    }

    /// 日程发生排序：全天日程排最前，其余按开始时间升序，同一时刻按创建时间稳定排序
    static func sorted(_ list: [CalendarOccurrence]) -> [CalendarOccurrence] {
        list.sorted { lhs, rhs in
            if lhs.event.isAllDay != rhs.event.isAllDay { return lhs.event.isAllDay }
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            return lhs.event.createdAt < rhs.event.createdAt
        }
    }

    /// 月历网格中每一天的分类圆点（同一天同一分类只保留一个，最多 3 个）
    static func dotMap(
        in grid: [CalendarMonthCell],
        events: [CalendarEvent],
        calendar: Calendar = .current
    ) -> [String: [CalendarEventCategory]] {
        guard let first = grid.first?.date, let last = grid.last?.date else { return [:] }
        let gridStart = calendar.startOfDay(for: first)
        let lastStart = calendar.startOfDay(for: last)
        guard let gridEnd = calendar.date(byAdding: .day, value: 1, to: lastStart) else { return [:] }
        var map: [String: [CalendarEventCategory]] = [:]
        for event in events {
            for occurrence in event.occurrences(from: gridStart, to: gridEnd, limit: 60, calendar: calendar) {
                let startDay = calendar.startOfDay(for: occurrence.start)
                let coveredLast = occurrence.lastCoveredDay(calendar: calendar)
                var cursor = max(startDay, gridStart)
                var steps = 0
                while cursor <= coveredLast && cursor < gridEnd && steps < 42 {
                    let key = CalendarDate.key(cursor, calendar: calendar)
                    var list = map[key] ?? []
                    if !list.contains(event.category) {
                        list.append(event.category)
                    }
                    map[key] = list
                    guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
                    cursor = next
                    steps += 1
                }
            }
        }
        return map
    }

    /// 接下来最近的若干项日程（未结束的全天 / 跨天日程与尚未结束的普通日程），按最近发生排序，最多向后找 14 天
    static func upcomingOccurrences(
        after now: Date,
        snapshot: CalendarSharedSnapshot,
        withinDays days: Int = 14,
        limit: Int = 2,
        calendar: Calendar = .current
    ) -> [CalendarOccurrence] {
        let today = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: max(1, days), to: today) else { return [] }
        let list = snapshot.events.flatMap {
            $0.occurrences(from: today, to: end, limit: 40, calendar: calendar)
        }
        let upcoming = list.filter { occurrence in
            if occurrence.event.isAllDay {
                return occurrence.lastCoveredDay(calendar: calendar) >= today
            }
            return occurrence.end > now
        }
        let ordered = upcoming.sorted { lhs, rhs in
            max(lhs.start, now) < max(rhs.start, now)
        }
        return Array(ordered.prefix(max(0, limit)))
    }

    /// 接下来最近的一项日程（含今天正在进行中的全天 / 跨天日程）
    static func nextOccurrence(
        after now: Date,
        snapshot: CalendarSharedSnapshot,
        withinDays days: Int = 14,
        calendar: Calendar = .current
    ) -> CalendarOccurrence? {
        upcomingOccurrences(after: now, snapshot: snapshot, withinDays: days, limit: 1, calendar: calendar).first
    }

    /// 事件行右侧的时间文案：全天 / 进行中（跨天延续到当天）/ 开始时间
    static func timeLabel(
        for occurrence: CalendarOccurrence,
        on day: Date,
        calendar: Calendar = .current
    ) -> String {
        if occurrence.event.isAllDay { return "全天" }
        let dayStart = calendar.startOfDay(for: day)
        if occurrence.start < dayStart { return "进行中" }
        return CalendarDate.timeText(occurrence.start)
    }

    /// 下一项日程的日期时间文案，例如「1月3日 周六 09:00」或「1月3日 全天」
    static func nextText(for occurrence: CalendarOccurrence, calendar: Calendar = .current) -> String {
        if occurrence.event.isAllDay {
            return "\(CalendarDate.monthDayText(occurrence.start, calendar: calendar)) 全天"
        }
        return CalendarDate.dayTimeText(occurrence.start, calendar: calendar)
    }

    /// 相对当前的简短时间文案：今天 14:30 / 明天 09:00 / 后天 全天 / 1月5日 周二 09:00
    static func relativeText(
        for occurrence: CalendarOccurrence,
        from now: Date,
        calendar: Calendar = .current
    ) -> String {
        let nowDay = calendar.startOfDay(for: now)
        let targetDay = calendar.startOfDay(for: occurrence.start)
        let diff = calendar.dateComponents([.day], from: nowDay, to: targetDay).day ?? 0
        let dayText: String
        switch diff {
        case ..<1:
            dayText = "今天"
        case 1:
            dayText = "明天"
        case 2:
            dayText = "后天"
        default:
            dayText = "\(CalendarDate.monthDayText(targetDay, calendar: calendar)) \(CalendarDate.weekdayText(targetDay, calendar: calendar))"
        }
        if occurrence.event.isAllDay { return "\(dayText) 全天" }
        return "\(dayText) \(CalendarDate.timeText(occurrence.start))"
    }
}

// MARK: - 时间线

/// 日历小组件的时间线条目：当前日期 + 主 App 写入的共享快照
struct CalendarWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: CalendarSharedSnapshot
}

/// 日历小组件时间线提供者：一次生成未来 7 天条目。
///
/// 即使 App 未被唤醒、后台刷新被系统延后，跨过零点后系统也会切换到下一天对应的条目，
/// 日期、星期、月历高亮与农历都会自动更新；主 App 修改日程时会立即写入快照并刷新时间线。
struct CalendarWidgetProvider: TimelineProvider {

    func placeholder(in context: Context) -> CalendarWidgetEntry {
        CalendarWidgetEntry(date: Date(), snapshot: .demo)
    }

    func getSnapshot(in context: Context, completion: @escaping (CalendarWidgetEntry) -> Void) {
        let snapshot = context.isPreview ? CalendarSharedSnapshot.demo : CalendarSharedStore.load()
        completion(CalendarWidgetEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CalendarWidgetEntry>) -> Void) {
        let snapshot = CalendarSharedStore.load()
        let now = Date()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var entries: [CalendarWidgetEntry] = [CalendarWidgetEntry(date: now, snapshot: snapshot)]
        for offset in 1...6 {
            if let day = calendar.date(byAdding: .day, value: offset, to: today) {
                entries.append(CalendarWidgetEntry(date: day, snapshot: snapshot))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - 日历小组件视图（月历 + 今日日程）

/// 日历桌面小组件（小 / 中 / 大号）：今日日期、农历与今日日程，大号额外提供完整月历网格
struct CalendarWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CalendarWidgetEntry

    private var calendar: Calendar { Calendar.current }

    var body: some View {
        Group {
            if family == .systemLarge {
                largeView
            } else if family == .systemMedium {
                mediumView
            } else {
                smallView
            }
        }
        .containerBackground(for: .widget) {
            ZStack {
                LinearGradient(
                    colors: [WStyle.backgroundTop, WStyle.backgroundBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(WStyle.accent.opacity(0.10))
                    .frame(width: 150, height: 150)
                    .blur(radius: 34)
                    .offset(x: 86, y: -62)
                Circle()
                    .fill(WStyle.accentSoft.opacity(0.08))
                    .frame(width: 130, height: 130)
                    .blur(radius: 34)
                    .offset(x: -78, y: 70)
            }
        }
        .widgetURL(URL(string: "aurora://module/calendar"))
    }

    // MARK: - 小号（正方形）：顶部仅显示「日历」+ 节假日角标；下方日期 + 农历；底部日程或接下来

    private var smallView: some View {
        let day = calendar.component(.day, from: entry.date)
        let month = calendar.component(.month, from: entry.date)
        let weekday = CalendarDate.weekdayText(entry.date, calendar: calendar)
        let info = ChineseCalendarInfo.info(for: entry.date)
        let holiday = ChinaHolidayCalendar.info(for: entry.date, calendar: calendar)
        let events = todayOccurrences
        let upcoming = events.isEmpty ? nextItems(limit: 1) : []

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 5) {
                brandMark(title: "日历")
                Spacer(minLength: 4)
                if let holiday {
                    holidayPill(holiday, compact: true)
                }
            }

            HStack(alignment: .center, spacing: 8) {
                dayNumber(day, size: 40)
                VStack(alignment: .leading, spacing: 1.5) {
                    Text("\(String(month))月 · \(weekday)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(WStyle.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(info.ganZhiZodiac)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(WStyle.textSecondary)
                        .lineLimit(1)
                    Text(lunarLine(info))
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(WStyle.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 5)

            Spacer(minLength: 4)

            if !events.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(events.prefix(2))) { occurrence in
                        compactEventLine(occurrence, on: entry.date)
                    }
                    if events.count > 2 {
                        Text("还有 \(String(events.count - 2)) 项日程")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(WStyle.textTertiary)
                            .lineLimit(1)
                            .padding(.leading, 2)
                    }
                }
            } else if let next = upcoming.first {
                VStack(alignment: .leading, spacing: 3) {
                    sectionTitle("接下来")
                    upcomingLine(next)
                }
            } else {
                emptyNote("今天没有日程", subtitle: "未来两周暂无安排")
            }
        }
    }

    // MARK: - 中号（横向）：左侧日期卡，右侧今日日程；今天无日程时列出「接下来」

    private var mediumView: some View {
        let day = calendar.component(.day, from: entry.date)
        let month = calendar.component(.month, from: entry.date)
        let weekday = CalendarDate.weekdayText(entry.date, calendar: calendar)
        let info = ChineseCalendarInfo.info(for: entry.date)
        let holiday = ChinaHolidayCalendar.info(for: entry.date, calendar: calendar)
        let events = todayOccurrences
        let upcoming = events.isEmpty ? nextItems(limit: 2) : []

        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                brandMark(title: "日历")
                Spacer(minLength: 4)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    dayNumber(day, size: 40)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(String(month))月 · \(weekday)")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(WStyle.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(info.ganZhiZodiac)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(WStyle.textSecondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                Text(lunarLine(info))
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(WStyle.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                if let holiday {
                    holidayPill(holiday)
                        .padding(.top, 4)
                }
            }
            .frame(width: 116, alignment: .leading)

            Rectangle()
                .fill(WStyle.divider)
                .frame(width: 1)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 5) {
                sectionLabel(title: "今日日程", count: events.count)
                if events.isEmpty {
                    emptyNote("今天没有日程", subtitle: upcoming.isEmpty ? "未来两周暂无安排" : nil)
                    if let first = upcoming.first {
                        sectionTitle("接下来")
                        upcomingLine(first)
                        if upcoming.count > 1 {
                            upcomingLine(upcoming[1])
                        }
                    }
                    Spacer(minLength: 0)
                } else {
                    ForEach(Array(events.prefix(3))) { occurrence in
                        eventLine(occurrence, on: entry.date)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 大号（正方形）：月历网格 + 今日日程

    private var largeView: some View {
        let cells = gridCells
        let dots = CalendarWidgetData.dotMap(in: cells, events: entry.snapshot.events, calendar: calendar)
        let rows = stride(from: 0, to: cells.count, by: 7).map {
            Array(cells[$0..<min($0 + 7, cells.count)])
        }
        let events = todayOccurrences
        let holiday = ChinaHolidayCalendar.info(for: entry.date, calendar: calendar)
        let year = calendar.component(.year, from: entry.date)
        let month = calendar.component(.month, from: entry.date)

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                brandMark(title: "日历")
                if let holiday {
                    holidayPill(holiday)
                }
                Spacer(minLength: 0)
                // 用 String(...) 插值，避免 SwiftUI Text 把年份按数字格式化成「2,027」
                Text("\(String(year))年\(String(month))月")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(WStyle.textPrimary)
            }

            HStack(spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(WStyle.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }

            VStack(spacing: 1) {
                ForEach(Array(rows.indices), id: \.self) { index in
                    HStack(spacing: 0) {
                        ForEach(rows[index]) { cell in
                            monthCell(cell, dots: dots[cell.id] ?? [])
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            sectionLabel(title: "今日日程", count: events.count)
            if events.isEmpty {
                emptyPill("今天没有日程，享受轻松的一天")
            } else {
                VStack(spacing: 4) {
                    ForEach(Array(events.prefix(2))) { occurrence in
                        eventLine(occurrence, on: entry.date)
                    }
                }
                if events.count > 2 {
                    Text("还有 \(String(events.count - 2)) 项日程，点击查看全部")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(WStyle.textTertiary)
                        .lineLimit(1)
                }
            }
        }
    }

    // MARK: - 数据

    /// 当天（条目日期）的全部日程发生
    private var todayOccurrences: [CalendarOccurrence] {
        CalendarWidgetData.occurrences(on: entry.date, snapshot: entry.snapshot, calendar: calendar)
    }

    /// 接下来最近的若干项日程（今天无日程时用于填充卡片）
    private func nextItems(limit: Int) -> [CalendarOccurrence] {
        CalendarWidgetData.upcomingOccurrences(
            after: entry.date,
            snapshot: entry.snapshot,
            withinDays: 14,
            limit: limit,
            calendar: calendar
        )
    }

    /// 当前显示的月历网格（42 格，周一开始或周日开始跟随 App 设置）
    private var gridCells: [CalendarMonthCell] {
        let year = calendar.component(.year, from: entry.date)
        let month = calendar.component(.month, from: entry.date)
        return CalendarMonthGrid.cells(
            year: year,
            month: month,
            weekStartsOnMonday: entry.snapshot.weekStartsOnMonday,
            today: entry.date,
            showLunar: entry.snapshot.showLunar,
            calendar: calendar
        )
    }

    /// 星期表头（与月历网格的首列一致）
    private var weekdaySymbols: [String] {
        entry.snapshot.weekStartsOnMonday
            ? ["一", "二", "三", "四", "五", "六", "日"]
            : ["日", "一", "二", "三", "四", "五", "六"]
    }

    // MARK: - 组件

    /// 品牌图标：暖橙渐变圆角方块 + 白色日历符号
    private func brandIcon(_ size: CGFloat = 17) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [WStyle.accentBright, WStyle.accent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
            Image(systemName: "calendar")
                .font(.system(size: size * 0.52, weight: .bold))
                .foregroundStyle(WStyle.onAccent)
        }
    }

    /// 顶部品牌行：图标 + 简洁的组件名「日历」（小号不显示英文，避免被截断）
    private func brandMark(title: String) -> some View {
        HStack(spacing: 5) {
            brandIcon()
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(WStyle.textSecondary)
                .lineLimit(1)
        }
    }

    /// 大号日期数字
    private func dayNumber(_ day: Int, size: CGFloat) -> some View {
        Text(String(day))
            .font(.system(size: size, weight: .heavy, design: .rounded))
            .foregroundStyle(WStyle.textPrimary)
            .minimumScaleFactor(0.8)
            .lineLimit(1)
    }

    /// 节假日 / 调休补班胶囊：彩色圆形「休 / 班」徽标 + 名称；compact 用短名称（如「元旦」）
    private func holidayPill(_ holiday: ChinaHolidayInfo, compact: Bool = false) -> some View {
        HStack(spacing: 3) {
            Text(holiday.badgeText)
                .font(.system(size: 7.5, weight: .heavy, design: .rounded))
                .foregroundStyle(WStyle.onAccent)
                .frame(width: 13, height: 13)
                .background(holidayColor(holiday), in: Circle())
            Text(verbatim: compact ? holiday.name : holiday.detailText)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(holidayColor(holiday))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(.leading, 2.5)
        .padding(.trailing, 6)
        .padding(.vertical, 2)
        .background(holidayColor(holiday).opacity(0.12), in: Capsule())
    }

    private func holidayColor(_ holiday: ChinaHolidayInfo) -> Color {
        holiday.isHoliday ? WStyle.holiday : WStyle.makeup
    }

    /// 小节标题（如「接下来」）
    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 8.5, weight: .semibold))
            .foregroundStyle(WStyle.textTertiary)
            .lineLimit(1)
    }

    /// 日程分组标题：标题 + 数量（「2 项」/「无」）
    private func sectionLabel(title: String, count: Int) -> some View {
        let countText: String = count > 0 ? "\(String(count)) 项" : "无"
        return HStack(spacing: 5) {
            Text(title)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(WStyle.textTertiary)
            Text(countText)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(count > 0 ? WStyle.accent : WStyle.textTertiary)
            Spacer(minLength: 0)
        }
    }

    private func lunarLine(_ info: ChineseCalendarInfo) -> String {
        if let badge = info.badgeText {
            return "\(info.lunarText) · \(badge)"
        }
        return info.lunarText
    }

    /// 空状态提示块：图标 + 文案胶囊，可带一行更小的副标题
    private func emptyNote(_ title: String, subtitle: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(WStyle.accent)
                Text(title)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(WStyle.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WStyle.chip, in: Capsule())

            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(WStyle.textTertiary)
                    .lineLimit(1)
                    .padding(.leading, 3)
            }
        }
    }

    /// 单行空状态胶囊（大号使用）
    private func emptyPill(_ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "sparkles")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(WStyle.accent)
            Text(text)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(WStyle.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WStyle.chip, in: Capsule())
    }

    /// 单行紧凑日程条（小号使用）
    private func compactEventLine(_ occurrence: CalendarOccurrence, on day: Date) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(occurrence.event.category.color)
                .frame(width: 3, height: 13)
            Text(occurrence.event.title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(WStyle.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(CalendarWidgetData.timeLabel(for: occurrence, on: day, calendar: calendar))
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(WStyle.accent)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3.5)
        .background(WStyle.chip, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    /// 双行日程条（中号 / 大号使用）：分类色条 + 标题 + 时间与分类
    private func eventLine(_ occurrence: CalendarOccurrence, on day: Date) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(occurrence.event.category.color)
                .frame(width: 3, height: 21)
            VStack(alignment: .leading, spacing: 1) {
                Text(occurrence.event.title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(WStyle.textPrimary)
                    .lineLimit(1)
                Text("\(CalendarWidgetData.timeLabel(for: occurrence, on: day, calendar: calendar)) · \(occurrence.event.category.title)")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(WStyle.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(WStyle.chip, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    /// 「接下来」的日程条：分类色条 + 标题 + 相对时间（明天 09:00）与分类
    private func upcomingLine(_ occurrence: CalendarOccurrence) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(occurrence.event.category.color)
                .frame(width: 3, height: 21)
            VStack(alignment: .leading, spacing: 1) {
                Text(occurrence.event.title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(WStyle.textPrimary)
                    .lineLimit(1)
                Text("\(relativeText(occurrence)) · \(occurrence.event.category.title)")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(WStyle.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(WStyle.chip, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    /// 下一项日程的相对时间文案
    private func relativeText(_ occurrence: CalendarOccurrence) -> String {
        CalendarWidgetData.relativeText(for: occurrence, from: entry.date, calendar: calendar)
    }

    /// 月历单格：日期数字（今天渐变圆底）+ 农历 / 节日小字 + 日程分类圆点
    private func monthCell(_ cell: CalendarMonthCell, dots: [CalendarEventCategory]) -> some View {
        VStack(spacing: 0) {
            Text(String(cell.dayNumber))
                .font(.system(size: 10.5, weight: cell.isToday ? .heavy : (cell.isInMonth ? .semibold : .regular), design: .rounded))
                .foregroundStyle(dayNumberColor(cell))
                .frame(width: 16, height: 16)
                .background {
                    if cell.isToday {
                        Circle().fill(
                            LinearGradient(colors: [WStyle.accentBright, WStyle.accent], startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if let holiday = cell.holiday {
                        Text(holiday.badgeText)
                            .font(.system(size: 5.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(holidayColor(holiday))
                            .offset(x: 5, y: -1.5)
                            .opacity(cell.isInMonth ? 1 : 0.5)
                    }
                }
            Text(cell.lunarLabel)
                .font(.system(size: 5.5, weight: cell.festivalText != nil ? .bold : .regular))
                .foregroundStyle(lunarColor(cell))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(height: 7)
            HStack(spacing: 1.5) {
                ForEach(Array(dots.prefix(3)), id: \.self) { category in
                    Circle()
                        .fill(category.color)
                        .frame(width: 3, height: 3)
                }
            }
            .frame(height: 3)
        }
        .frame(maxWidth: .infinity)
    }

    private func dayNumberColor(_ cell: CalendarMonthCell) -> Color {
        if cell.isToday { return WStyle.onAccent }
        if cell.isInMonth {
            if let holiday = cell.holiday { return holidayColor(holiday) }
            return WStyle.textPrimary
        }
        return WStyle.textTertiary.opacity(0.55)
    }

    private func lunarColor(_ cell: CalendarMonthCell) -> Color {
        if cell.isToday { return WStyle.accent }
        if let holiday = cell.holiday, cell.isInMonth {
            return holiday.isHoliday ? holidayColor(holiday) : WStyle.textTertiary
        }
        if cell.festivalText != nil { return WStyle.accent.opacity(0.95) }
        if cell.isInMonth { return WStyle.textTertiary }
        return WStyle.textTertiary.opacity(0.45)
    }
}

// MARK: - 小组件定义

/// 日历桌面小组件（唯一的日历组件）：今日日期、农历节假日 / 调休补班与当天日程（大号含整月月历）
struct CalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AuroraCalendarWidget", provider: CalendarWidgetProvider()) { entry in
            CalendarWidgetView(entry: entry)
        }
        .configurationDisplayName("日历 · 日程与节假日")
        .description("查看今日日期、农历、法定节假日与调休补班、整月月历和当天日程，支持小号 / 中号 / 大号。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
