import SwiftUI
import WidgetKit

// MARK: - 样式

/// 日历小组件专属配色（与 App 内日历模块的墨蓝夜空 + 暖橙主题保持一致；扩展不引用主工程主题，故独立定义）
enum CalendarWidgetStyle {
    static let accent = Color(hex: 0xFFB454)
    static let accentSoft = Color(hex: 0x6FA8FF)
    static let onAccent = Color(hex: 0x141C2E)
    static let backgroundTop = Color(hex: 0x0B1222)
    static let backgroundBottom = Color(hex: 0x18233C)
    static let textPrimary = Color(hex: 0xF4F7FF)
    static let textSecondary = Color(hex: 0xA7B6D4)
    static let textTertiary = Color(hex: 0x7183A6)
    static let chip = Color.white.opacity(0.09)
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

    /// 接下来最近的一项日程（含今天正在进行中的全天 / 跨天日程），最多向后找 14 天
    static func nextOccurrence(
        after now: Date,
        snapshot: CalendarSharedSnapshot,
        withinDays days: Int = 14,
        calendar: Calendar = .current
    ) -> CalendarOccurrence? {
        let today = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: max(1, days), to: today) else { return nil }
        let list = snapshot.events.flatMap {
            $0.occurrences(from: today, to: end, limit: 40, calendar: calendar)
        }
        let upcoming = list.filter { occurrence in
            if occurrence.event.isAllDay {
                return occurrence.lastCoveredDay(calendar: calendar) >= today
            }
            return occurrence.end > now
        }
        return upcoming.min { lhs, rhs in
            max(lhs.start, now) < max(rhs.start, now)
        }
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

    /// 下一项日程的日期时间文案，例如「1月3日 周六 09:00」或「1月1日 全天」
    static func nextText(for occurrence: CalendarOccurrence, calendar: Calendar = .current) -> String {
        if occurrence.event.isAllDay {
            return "\(CalendarDate.monthDayText(occurrence.start, calendar: calendar)) 全天"
        }
        return CalendarDate.dayTimeText(occurrence.start, calendar: calendar)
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
                    .fill(WStyle.accent.opacity(0.22))
                    .frame(width: 140, height: 140)
                    .blur(radius: 30)
                    .offset(x: 84, y: -60)
            }
        }
        .widgetURL(URL(string: "aurora://module/calendar"))
    }

    // MARK: - 小号

    private var smallView: some View {
        let day = calendar.component(.day, from: entry.date)
        let month = calendar.component(.month, from: entry.date)
        let weekday = CalendarDate.weekdayText(entry.date, calendar: calendar)
        let info = ChineseCalendarInfo.info(for: entry.date)
        let events = todayOccurrences

        return VStack(alignment: .leading, spacing: 4) {
            headerBadge
            HStack(alignment: .center, spacing: 7) {
                Text("\(day)")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundStyle(WStyle.textPrimary)
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(month)月 · \(weekday)")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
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
            Spacer(minLength: 0)
            if events.isEmpty {
                emptyPill("今天没有日程")
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(events.prefix(2))) { occurrence in
                        compactEventLine(occurrence, on: entry.date)
                    }
                }
            }
        }
    }

    // MARK: - 中号

    private var mediumView: some View {
        let day = calendar.component(.day, from: entry.date)
        let month = calendar.component(.month, from: entry.date)
        let weekday = CalendarDate.weekdayText(entry.date, calendar: calendar)
        let info = ChineseCalendarInfo.info(for: entry.date)
        let events = todayOccurrences

        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                headerBadge
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(day)")
                        .font(.system(size: 42, weight: .heavy, design: .rounded))
                        .foregroundStyle(WStyle.textPrimary)
                        .minimumScaleFactor(0.8)
                        .lineLimit(1)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(month)月 · \(weekday)")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(WStyle.textPrimary)
                            .lineLimit(1)
                        Text(info.ganZhiZodiac)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(WStyle.textSecondary)
                            .lineLimit(1)
                    }
                }
                Text(lunarLine(info))
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(WStyle.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 112, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                sectionLabel(title: "今日日程", count: events.count)
                if events.isEmpty {
                    emptyPill("今天没有日程")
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

    // MARK: - 大号

    private var largeView: some View {
        let cells = gridCells
        let dots = CalendarWidgetData.dotMap(in: cells, events: entry.snapshot.events, calendar: calendar)
        let rows = stride(from: 0, to: cells.count, by: 7).map {
            Array(cells[$0..<min($0 + 7, cells.count)])
        }
        let events = todayOccurrences
        let year = calendar.component(.year, from: entry.date)
        let month = calendar.component(.month, from: entry.date)

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                brandIcon
                Text("日历 · Calendar")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(WStyle.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("\(year)年\(month)月")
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
                    Text("还有 \(events.count - 2) 项日程，点击查看全部")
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

    private var brandIcon: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [WStyle.accent, WStyle.accentSoft], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 20, height: 20)
            Image(systemName: "calendar")
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(WStyle.onAccent)
        }
    }

    private var headerBadge: some View {
        HStack(spacing: 6) {
            brandIcon
            Text("日历 · Calendar")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(WStyle.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    private func sectionLabel(title: String, count: Int) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(WStyle.textTertiary)
            Text(count > 0 ? "\(count) 项" : "无")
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

    /// 单行紧凑日程条（小号 / 每日卡片使用）
    private func compactEventLine(_ occurrence: CalendarOccurrence, on day: Date) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(occurrence.event.category.color)
                .frame(width: 3, height: 13)
            Text(occurrence.event.title)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(WStyle.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(CalendarWidgetData.timeLabel(for: occurrence, on: day, calendar: calendar))
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                .foregroundStyle(WStyle.accent)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(WStyle.chip, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    /// 双行日程条（中号 / 大号使用）：分类色条 + 标题 + 时间与分类
    private func eventLine(_ occurrence: CalendarOccurrence, on day: Date) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(occurrence.event.category.color)
                .frame(width: 3, height: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(occurrence.event.title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(WStyle.textPrimary)
                    .lineLimit(1)
                Text("\(CalendarWidgetData.timeLabel(for: occurrence, on: day, calendar: calendar)) · \(occurrence.event.category.title)")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(WStyle.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(WStyle.chip, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    /// 月历单格：日期数字（今天渐变圆底）+ 农历 / 节日小字 + 日程分类圆点
    private func monthCell(_ cell: CalendarMonthCell, dots: [CalendarEventCategory]) -> some View {
        VStack(spacing: 0) {
            Text("\(cell.dayNumber)")
                .font(.system(size: 10.5, weight: cell.isToday ? .heavy : (cell.isInMonth ? .semibold : .regular), design: .rounded))
                .foregroundStyle(dayNumberColor(cell))
                .frame(width: 16, height: 16)
                .background {
                    if cell.isToday {
                        Circle().fill(
                            LinearGradient(colors: [WStyle.accent, WStyle.accentSoft], startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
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
        if cell.isInMonth { return WStyle.textPrimary }
        return WStyle.textTertiary.opacity(0.55)
    }

    private func lunarColor(_ cell: CalendarMonthCell) -> Color {
        if cell.isToday { return WStyle.accent }
        if cell.festivalText != nil { return WStyle.accent.opacity(0.95) }
        if cell.isInMonth { return WStyle.textTertiary }
        return WStyle.textTertiary.opacity(0.45)
    }
}

// MARK: - 日历 · 每日卡片视图

/// 日历每日卡片（小 / 中号）：今日日期、农历、干支生肖与今日日程，今天没有日程时提示接下来的一项
struct CalendarDailyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CalendarWidgetEntry

    private var calendar: Calendar { Calendar.current }

    var body: some View {
        Group {
            if family == .systemMedium {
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
                    .fill(WStyle.accent.opacity(0.22))
                    .frame(width: 130, height: 130)
                    .blur(radius: 28)
                    .offset(x: 78, y: -56)
                Circle()
                    .fill(WStyle.accentSoft.opacity(0.14))
                    .frame(width: 110, height: 110)
                    .blur(radius: 30)
                    .offset(x: -66, y: 70)
            }
        }
        .widgetURL(URL(string: "aurora://module/calendar"))
    }

    // MARK: - 小号

    private var smallView: some View {
        let day = calendar.component(.day, from: entry.date)
        let month = calendar.component(.month, from: entry.date)
        let weekday = CalendarDate.weekdayText(entry.date, calendar: calendar)
        let info = ChineseCalendarInfo.info(for: entry.date)
        let events = todayOccurrences

        return VStack(alignment: .leading, spacing: 4) {
            headerBadge()
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(day)")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundStyle(WStyle.textPrimary)
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(month)月 · \(weekday)")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(WStyle.textPrimary)
                        .lineLimit(1)
                    Text(info.ganZhiZodiac)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(WStyle.textSecondary)
                        .lineLimit(1)
                }
            }
            Text(lunarLine(info))
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .foregroundStyle(WStyle.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            if events.isEmpty {
                emptyPill("今天没有日程")
            } else {
                compactEventLine(events[0], on: entry.date)
                if events.count > 1 {
                    Text("另有 \(events.count - 1) 项日程")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(WStyle.textTertiary)
                        .lineLimit(1)
                }
            }
        }
    }

    // MARK: - 中号

    private var mediumView: some View {
        let day = calendar.component(.day, from: entry.date)
        let month = calendar.component(.month, from: entry.date)
        let weekday = CalendarDate.weekdayText(entry.date, calendar: calendar)
        let info = ChineseCalendarInfo.info(for: entry.date)
        let events = todayOccurrences
        let next = CalendarWidgetData.nextOccurrence(after: entry.date, snapshot: entry.snapshot, calendar: calendar)

        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                headerBadge(info: info)
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(day)")
                        .font(.system(size: 42, weight: .heavy, design: .rounded))
                        .foregroundStyle(WStyle.textPrimary)
                        .minimumScaleFactor(0.8)
                        .lineLimit(1)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(month)月 · \(weekday)")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(WStyle.textPrimary)
                            .lineLimit(1)
                        Text(info.ganZhiZodiac)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(WStyle.textSecondary)
                            .lineLimit(1)
                    }
                }
                Text(lunarLine(info))
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(WStyle.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 112, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                sectionLabel(title: "今日日程", count: events.count)
                if events.isEmpty {
                    emptyPill(todayEmptyText)
                    if let next = next {
                        nextCard(next)
                    } else {
                        Spacer(minLength: 0)
                    }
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

    // MARK: - 数据

    /// 当天（条目日期）的全部日程发生
    private var todayOccurrences: [CalendarOccurrence] {
        CalendarWidgetData.occurrences(on: entry.date, snapshot: entry.snapshot, calendar: calendar)
    }

    /// 空态的俏皮提示：周末 / 工作日略有不同
    private var todayEmptyText: String {
        let weekday = calendar.component(.weekday, from: entry.date)
        return (weekday == 1 || weekday == 7) ? "今天没有安排，好好休息" : "今天没有安排，专注当下"
    }

    // MARK: - 组件

    private func lunarLine(_ info: ChineseCalendarInfo) -> String {
        if let badge = info.badgeText {
            return "\(info.lunarText) · \(badge)"
        }
        return info.lunarText
    }

    /// 顶部品牌行；传入 `info` 时在右侧额外展示节日 / 节气角标（小号空间有限，角标已并入农历文案）
    private func headerBadge(info: ChineseCalendarInfo? = nil) -> some View {
        HStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [WStyle.accent, WStyle.accentSoft], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 20, height: 20)
                Image(systemName: "calendar")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(WStyle.onAccent)
            }
            Text("日历 · Calendar")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(WStyle.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let badge = info?.badgeText {
                Text(badge)
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .foregroundStyle(WStyle.accent)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(WStyle.chip, in: Capsule())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }

    private func sectionLabel(title: String, count: Int) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(WStyle.textTertiary)
            Text(count > 0 ? "\(count) 项" : "无")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(count > 0 ? WStyle.accent : WStyle.textTertiary)
            Spacer(minLength: 0)
        }
    }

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

    private func compactEventLine(_ occurrence: CalendarOccurrence, on day: Date) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(occurrence.event.category.color)
                .frame(width: 3, height: 13)
            Text(occurrence.event.title)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(WStyle.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(CalendarWidgetData.timeLabel(for: occurrence, on: day, calendar: calendar))
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                .foregroundStyle(WStyle.accent)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(WStyle.chip, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func eventLine(_ occurrence: CalendarOccurrence, on day: Date) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(occurrence.event.category.color)
                .frame(width: 3, height: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(occurrence.event.title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(WStyle.textPrimary)
                    .lineLimit(1)
                Text("\(CalendarWidgetData.timeLabel(for: occurrence, on: day, calendar: calendar)) · \(occurrence.event.category.title)")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(WStyle.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(WStyle.chip, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    /// 今日无日程时展示的「接下来」卡片
    private func nextCard(_ occurrence: CalendarOccurrence) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("接下来")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(WStyle.textTertiary)
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(occurrence.event.category.color)
                    .frame(width: 3, height: 12)
                Text(occurrence.event.title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(WStyle.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            Text(CalendarWidgetData.nextText(for: occurrence, calendar: calendar))
                .font(.system(size: 8.5, weight: .medium))
                .foregroundStyle(WStyle.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WStyle.chip, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

// MARK: - 小组件定义

/// 日历桌面小组件：今日日期与日程（大号含整月月历）
struct CalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AuroraCalendarWidget", provider: CalendarWidgetProvider()) { entry in
            CalendarWidgetView(entry: entry)
        }
        .configurationDisplayName("日历 · 月历与日程")
        .description("在桌面查看今日日期、农历、整月月历与当天日程，支持小号 / 中号 / 大号。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

/// 日历 · 每日卡片：今日日期、农历、干支生肖与今日日程
struct CalendarDailyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AuroraCalendarDailyWidget", provider: CalendarWidgetProvider()) { entry in
            CalendarDailyWidgetView(entry: entry)
        }
        .configurationDisplayName("日历 · 每日卡片")
        .description("今日日期、农历、干支生肖、节日节气与今日日程安排。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
