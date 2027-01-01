import Combine
import SwiftUI

/// 日历模块 · 日历页（月视图 + 选中日日程列表）。
///
/// - 自定义 6×7 月历网格：今天高亮、选中日描边、农历 / 节气 / 节日小字、分类色圆点；
/// - 左右滑动或点箭头切换月份，「今天」一键回到今天；
/// - 选中任意一天即可查看当天日程，支持新建、编辑、删除与进入当日详情页。
struct CalendarMonthView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: CalendarRuntime

    /// 当前显示的月份（该月 1 日零点）
    @State private var displayMonth: Date = CalendarMonthView.startOfMonth(Date())
    /// 当前选中的日期（当天零点）
    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var editorTarget: CalendarEditorTarget?

    private let calendar = Calendar.current

    private static func startOfMonth(_ date: Date) -> Date {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: date)
        return cal.date(from: comps) ?? date
    }

    // MARK: - 派生数据

    private var monthComponents: (year: Int, month: Int) {
        let comps = calendar.dateComponents([.year, .month], from: displayMonth)
        return (comps.year ?? 2026, comps.month ?? 1)
    }

    private var gridCells: [CalendarMonthCell] {
        let comps = monthComponents
        return CalendarMonthGrid.cells(
            year: comps.year,
            month: comps.month,
            weekStartsOnMonday: runtime.weekStartsOnMonday,
            today: runtime.today,
            showLunar: runtime.showLunar,
            calendar: calendar
        )
    }

    private var weekdayHeaders: [String] {
        let base = ["日", "一", "二", "三", "四", "五", "六"]
        return runtime.weekStartsOnMonday ? Array(base.dropFirst()) + ["日"] : base
    }

    private var selectedOccurrences: [CalendarOccurrence] {
        runtime.occurrences(on: selectedDate)
    }

    private var monthOccurrenceCount: Int {
        runtime.occurrenceCount(inMonthOf: displayMonth)
    }

    /// 月历网格覆盖范围内的日程圆点：日期键 → 当天出现的分类列表（去重）
    private func makeDots(cells: [CalendarMonthCell]) -> [String: [CalendarEventCategory]] {
        guard let first = cells.first?.date, let last = cells.last?.date else { return [:] }
        let start = calendar.startOfDay(for: first)
        guard let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: last)) else { return [:] }
        let map = runtime.occurrencesByDay(from: start, to: end)
        var result: [String: [CalendarEventCategory]] = [:]
        for (key, occurrences) in map {
            var seen = Set<CalendarEventCategory>()
            var ordered: [CalendarEventCategory] = []
            for occ in occurrences where !seen.contains(occ.event.category) {
                seen.insert(occ.event.category)
                ordered.append(occ.event.category)
            }
            result[key] = ordered
        }
        return result
    }

    private var todayLine: String {
        let info = ChineseCalendarInfo.info(for: runtime.today)
        var parts: [String] = [
            "今天",
            CalendarDate.monthDayText(runtime.today),
            CalendarDate.weekdayText(runtime.today),
            "农历\(info.lunarText)"
        ]
        if let badge = info.badgeText {
            parts.append(badge)
        }
        if let holiday = ChinaHolidayCalendar.info(for: runtime.today, calendar: calendar) {
            parts.append(holiday.detailText)
        }
        return parts.joined(separator: " · ")
    }

    private var selectedDayLunarLine: String {
        let info = ChineseCalendarInfo.info(for: selectedDate)
        var line = "农历\(info.lunarText) · \(info.ganZhiZodiac) · 共 \(selectedOccurrences.count) 项日程"
        if let badge = info.badgeText {
            line += " · \(badge)"
        }
        if let holiday = ChinaHolidayCalendar.info(for: selectedDate, calendar: calendar) {
            line += " · \(holiday.detailText)"
        }
        return line
    }

    // MARK: - 视图

    var body: some View {
        let comps = monthComponents
        let cells = gridCells
        let dots = makeDots(cells: cells)

        ModulePage(
            eyebrow: "CALENDAR · 日历",
            title: "\(comps.year)年\(comps.month)月",
            subtitle: todayLine
        ) {
            calendarCard(cells: cells, dots: dots)
            summaryTiles
            selectedDaySection
        }
        .sheet(item: $editorTarget) { target in
            CalendarEventEditorSheet(runtime: runtime, editing: target.event, defaultDate: target.date)
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarJumpToToday)) { _ in
            jumpToToday()
        }
        .onReceive(NotificationCenter.default.publisher(for: .calendarQuickAdd)) { _ in
            openNewEvent(on: selectedDate)
        }
        .onChange(of: runtime.today) { oldToday, newToday in
            // 跨天后如果之前选中的是“昨天”，自动跟随到今天
            if calendar.isDate(selectedDate, inSameDayAs: oldToday) {
                selectedDate = calendar.startOfDay(for: newToday)
                displayMonth = Self.startOfMonth(newToday)
            }
        }
    }

    // MARK: - 月历卡片

    private func calendarCard(cells: [CalendarMonthCell], dots: [String: [CalendarEventCategory]]) -> some View {
        AuroraCard(padding: 14) {
            VStack(spacing: 10) {
                monthNavRow
                weekdayRow
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
                    ForEach(cells) { cell in
                        dayCell(cell, categories: dots[cell.id] ?? [])
                    }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 30)
                        .onEnded { value in
                            let dx = value.translation.width
                            let dy = value.translation.height
                            guard abs(dx) > 50, abs(dx) > abs(dy) else { return }
                            shiftMonth(by: dx < 0 ? 1 : -1)
                        }
                )
                Text("点按日期查看当天日程，左右滑动切换月份")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.textTertiary)
            }
        }
    }

    private var monthNavRow: some View {
        HStack(spacing: 10) {
            navButton(symbol: "chevron.left") {
                shiftMonth(by: -1)
            }
            Spacer(minLength: 0)
            VStack(spacing: 1) {
                // 用 String(...) 插值，避免 SwiftUI Text 把年份按数字格式化成「2,027」
                Text("\(String(monthComponents.year))年\(String(monthComponents.month))月")
                    .font(.system(size: 17, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.textPrimary)
                Text("共 \(monthOccurrenceCount) 项日程")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
            }
            Spacer(minLength: 0)
            Button {
                Haptics.selection()
                jumpToToday()
            } label: {
                Text("今天")
                    .font(theme.font(.caption, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(theme.accent.opacity(0.14), in: Capsule())
            }
            .buttonStyle(.plain)
            navButton(symbol: "chevron.right") {
                shiftMonth(by: 1)
            }
        }
    }

    private func navButton(symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(theme.textSecondary)
                .frame(width: 32, height: 32)
                .background(theme.track, in: Circle())
        }
        .buttonStyle(.plain)
    }

    private var weekdayRow: some View {
        HStack(spacing: 2) {
            ForEach(weekdayHeaders.indices, id: \.self) { index in
                let title = weekdayHeaders[index]
                let isWeekend = title == "六" || title == "日"
                Text(title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(isWeekend ? theme.accent : theme.textTertiary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func dayCell(_ cell: CalendarMonthCell, categories: [CalendarEventCategory]) -> some View {
        let isSelected = calendar.isDate(cell.date, inSameDayAs: selectedDate)
        let isToday = cell.isToday
        let isWeekend = cell.weekday == 1 || cell.weekday == 7
        return Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                selectedDate = cell.date
                if !cell.isInMonth {
                    displayMonth = Self.startOfMonth(cell.date)
                }
            }
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    if isToday {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [theme.accent, theme.accentSecondary],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 30, height: 30)
                    } else if isSelected {
                        Circle()
                            .fill(theme.accent.opacity(0.16))
                            .frame(width: 30, height: 30)
                            .overlay(Circle().strokeBorder(theme.accent.opacity(0.55), lineWidth: 1))
                    }
                    Text("\(cell.dayNumber)")
                        .font(.system(size: 15, weight: isToday || isSelected ? .bold : .medium, design: .rounded))
                        .foregroundStyle(numberColor(of: cell, isToday: isToday, isSelected: isSelected, isWeekend: isWeekend))
                        .monospacedDigit()
                }
                .frame(height: 30)
                .overlay(alignment: .topTrailing) {
                    if let holiday = cell.holiday {
                        holidayBadge(holiday)
                            .offset(x: 7, y: -3)
                            .opacity(cell.isInMonth ? 1 : 0.5)
                    }
                }

                Text(cell.lunarLabel)
                    .font(.system(size: 8, weight: cell.festivalText == nil ? .regular : .semibold))
                    .foregroundStyle(lunarColor(of: cell, isToday: isToday))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .frame(height: 11)

                HStack(spacing: 2) {
                    ForEach(Array(categories.prefix(3)), id: \.self) { category in
                        Circle()
                            .fill(category.color)
                            .frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected && !isToday ? theme.accent.opacity(0.08) : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(cell.dayNumber)日 \(cell.lunarLabel)")
    }

    private func numberColor(of cell: CalendarMonthCell, isToday: Bool, isSelected: Bool, isWeekend: Bool) -> Color {
        if isToday { return theme.onAccent }
        if !cell.isInMonth { return theme.textTertiary.opacity(0.55) }
        if isSelected { return theme.accent }
        if let holiday = cell.holiday { return holidayTint(holiday) }
        if isWeekend { return theme.accent }
        return theme.textPrimary
    }

    private func lunarColor(of cell: CalendarMonthCell, isToday: Bool) -> Color {
        if cell.festivalText != nil {
            if let holiday = cell.holiday, holiday.isHoliday { return holidayTint(holiday) }
            return theme.accent
        }
        if isToday { return theme.accent }
        if let holiday = cell.holiday, cell.isInMonth {
            return holidayTint(holiday)
        }
        if !cell.isInMonth { return theme.textTertiary.opacity(0.5) }
        return theme.textTertiary
    }

    /// 节假日角标配色：放假用珊瑚红「休」，调休补班用雾蓝「班」
    private func holidayTint(_ holiday: ChinaHolidayInfo) -> Color {
        holiday.isHoliday ? theme.danger : theme.accentSecondary
    }

    /// 日期右上角的「休 / 班」小圆角标
    private func holidayBadge(_ holiday: ChinaHolidayInfo) -> some View {
        Text(holiday.badgeText)
            .font(.system(size: 7.5, weight: .heavy, design: .rounded))
            .foregroundStyle(holidayTint(holiday))
            .frame(width: 13, height: 13)
            .background(theme.cardFill, in: Circle())
            .overlay(Circle().strokeBorder(holidayTint(holiday).opacity(0.55), lineWidth: 0.8))
    }

    // MARK: - 统计小卡

    private var summaryTiles: some View {
        HStack(spacing: 12) {
            StatTile(
                title: "今日日程",
                value: "\(runtime.occurrences(on: runtime.today).count)",
                unit: "项",
                symbol: "calendar.day.timeline.left",
                tint: theme.accent
            )
            StatTile(
                title: "本月日程",
                value: "\(monthOccurrenceCount)",
                unit: "项",
                symbol: "calendar",
                tint: theme.accentSecondary
            )
        }
    }

    // MARK: - 选中日日程

    private var selectedDaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "\(CalendarDate.monthDayText(selectedDate)) · \(CalendarDate.weekdayText(selectedDate))",
                subtitle: selectedDayLunarLine,
                actionTitle: "当日详情",
                action: {
                    Haptics.selection()
                    router.push(.calendarDay(selectedDate))
                }
            )

            if selectedOccurrences.isEmpty {
                AuroraCard(padding: 18) {
                    VStack(spacing: 10) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(theme.accent)
                        Text("这一天还没有日程")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("添加一个日程，可设置提醒时间与重复规则，到点由系统本地通知提醒你")
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            openNewEvent(on: selectedDate)
                        } label: {
                            Label("新建日程", systemImage: "plus.circle.fill")
                        }
                        .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                AuroraCard(padding: 12) {
                    VStack(spacing: 8) {
                        ForEach(selectedOccurrences) { occurrence in
                            CalendarEventRow(
                                occurrence: occurrence,
                                onTap: { router.push(.calendarEvent(occurrence.event)) },
                                onEdit: {
                                    editorTarget = CalendarEditorTarget(event: occurrence.event, date: occurrence.day)
                                },
                                onDelete: {
                                    runtime.deleteEvent(occurrence.event)
                                }
                            )
                        }
                    }
                }
                Button {
                    openNewEvent(on: selectedDate)
                } label: {
                    Label("在 \(CalendarDate.monthDayText(selectedDate)) 添加日程", systemImage: "plus")
                }
                .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
            }
        }
    }

    // MARK: - 操作

    private func openNewEvent(on date: Date) {
        Haptics.impact(.light)
        editorTarget = CalendarEditorTarget(event: nil, date: date)
    }

    private func shiftMonth(by value: Int) {
        guard let next = calendar.date(byAdding: .month, value: value, to: displayMonth) else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            let targetMonth = Self.startOfMonth(next)
            displayMonth = targetMonth
            // 切月后选中日移到新月份的同一天（该月没有这一天则取当月最后一天）
            let comps = calendar.dateComponents([.year, .month], from: targetMonth)
            let day = calendar.component(.day, from: selectedDate)
            let maxDay = calendar.range(of: .day, in: .month, for: targetMonth)?.count ?? 28
            var target = DateComponents()
            target.year = comps.year
            target.month = comps.month
            target.day = min(day, maxDay)
            if let date = calendar.date(from: target) {
                selectedDate = calendar.startOfDay(for: date)
            }
        }
    }

    private func jumpToToday() {
        let now = runtime.today
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            displayMonth = Self.startOfMonth(now)
            selectedDate = calendar.startOfDay(for: now)
        }
    }
}
