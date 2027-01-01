import SwiftUI

/// 日历模块 · 日程页（未来 30 天日程列表）。
///
/// - 顶部展示「下一项日程」与倒计时，方便快速知道最近要做什么；
/// - 支持按分类筛选，按日期分组展示全部即将到来的日程；
/// - 可新建 / 编辑 / 删除日程，点击日期标题进入当日详情页。
struct CalendarAgendaView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: CalendarRuntime

    /// 当前筛选：0 = 全部，1... = 对应分类
    @State private var filterIndex: Int = 0
    @State private var editorTarget: CalendarEditorTarget?

    private var selectedCategory: CalendarEventCategory? {
        guard filterIndex > 0 else { return nil }
        let index = filterIndex - 1
        let all = CalendarEventCategory.allCases
        return all.indices.contains(index) ? all[index] : nil
    }

    private var occurrences: [CalendarOccurrence] {
        runtime.upcomingOccurrences(days: 30, category: selectedCategory)
    }

    /// 按天分组（同一天的多个日程归到一组；跨天日程归到开始日或今天）
    private var groupedDays: [CalendarDayGroup] {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: runtime.today)
        var order: [Date] = []
        var dict: [Date: [CalendarOccurrence]] = [:]
        for occurrence in occurrences {
            let startDay = calendar.startOfDay(for: occurrence.start)
            let day = startDay < todayStart ? todayStart : startDay
            if dict[day] == nil {
                order.append(day)
            }
            dict[day, default: []].append(occurrence)
        }
        return order.map { CalendarDayGroup(day: $0, items: dict[$0] ?? []) }
    }

    var body: some View {
        ModulePage(
            eyebrow: "CALENDAR · 日程",
            title: "日程",
            subtitle: "共 \(runtime.events.count) 条日程 · 未来 30 天 \(occurrences.count) 项安排"
        ) {
            nextCard
            addRow
            filterRow
            if runtime.events.isEmpty {
                emptyCard
            } else if occurrences.isEmpty {
                noUpcomingCard
            } else {
                ForEach(groupedDays) { group in
                    daySection(group)
                }
            }
        }
        .sheet(item: $editorTarget) { target in
            CalendarEventEditorSheet(runtime: runtime, editing: target.event, defaultDate: target.date)
        }
    }

    // MARK: - 下一项日程

    @ViewBuilder
    private var nextCard: some View {
        if let next = runtime.nextOccurrence {
            AuroraCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(next.event.category.color)
                                .frame(width: 8, height: 8)
                            Text("下一项日程")
                                .font(theme.font(.caption, weight: .semibold))
                                .foregroundStyle(theme.textSecondary)
                        }
                        Spacer(minLength: 6)
                        Text(runtime.countdownText(to: next))
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(theme.accent.opacity(0.14), in: Capsule())
                    }

                    Text(next.event.title)
                        .font(.system(size: 22, weight: .bold, design: theme.fontDesign))
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        TagBadge(text: next.event.category.title, tint: next.event.category.color)
                        TagBadge(
                            text: "\(CalendarDate.monthDayText(next.start)) \(CalendarDate.weekdayText(next.start))",
                            tint: theme.accent
                        )
                        if next.event.isAllDay {
                            TagBadge(text: "全天", tint: theme.accentSecondary)
                        } else {
                            TagBadge(text: CalendarDate.timeText(next.start), tint: theme.accentSecondary)
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            editorTarget = CalendarEditorTarget(event: next.event, date: next.day)
                        } label: {
                            Label("编辑", systemImage: "square.and.pencil")
                        }
                        .buttonStyle(AuroraSecondaryButtonStyle(theme: theme, fullWidth: true))

                        Button {
                            router.push(.calendarDay(next.start))
                        } label: {
                            Label("查看当日", systemImage: "calendar.day.timeline.left")
                        }
                        .buttonStyle(AuroraSecondaryButtonStyle(theme: theme, fullWidth: true))
                    }
                }
            }
        }
    }

    // MARK: - 顶部新建入口

    private var addRow: some View {
        HStack(spacing: 10) {
            Text(runtime.events.isEmpty ? "还没有日程，点击右侧 + 添加" : "长按日程可编辑 / 删除，点击日期标题查看当日详情")
                .font(theme.font(.caption))
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            Button {
                Haptics.impact(.light)
                editorTarget = CalendarEditorTarget(event: nil, date: runtime.today)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(theme.onAccent)
                    .frame(width: 44, height: 44)
                    .background(theme.gradient, in: Circle())
                    .shadow(color: theme.accent.opacity(0.35), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("新建日程")
        }
    }

    // MARK: - 分类筛选

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(
                    title: "全部",
                    symbol: "square.grid.2x2.fill",
                    tint: theme.accent,
                    isSelected: filterIndex == 0
                ) {
                    filterIndex = 0
                }
                ForEach(CalendarEventCategory.allCases) { category in
                    filterChip(
                        title: category.title,
                        symbol: category.symbol,
                        tint: category.color,
                        isSelected: selectedCategory == category
                    ) {
                        let index = CalendarEventCategory.allCases.firstIndex(of: category) ?? 0
                        filterIndex = index + 1
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func filterChip(
        title: String,
        symbol: String,
        tint: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                action()
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(theme.font(.caption, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? theme.onAccent : tint)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(
                isSelected ? AnyShapeStyle(tint) : AnyShapeStyle(tint.opacity(0.14)),
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 空状态

    private var emptyCard: some View {
        AuroraCard(padding: 20) {
            VStack(spacing: 10) {
                Image(systemName: "calendar.badge.plus")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(theme.accent)
                Text("还没有日程")
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                Text("点击右上角 + 添加第一条日程，可设置分类、重复规则与提醒时间；到点由系统本地通知提醒你。")
                    .font(theme.font(.caption))
                    .foregroundStyle(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    editorTarget = CalendarEditorTarget(event: nil, date: runtime.today)
                } label: {
                    Label("新建日程", systemImage: "plus.circle.fill")
                }
                .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var noUpcomingCard: some View {
        AuroraCard(padding: 20) {
            VStack(spacing: 8) {
                Image(systemName: selectedCategory == nil ? "calendar" : "line.3.horizontal.decrease.circle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(theme.accent)
                Text(selectedCategory == nil ? "未来 30 天没有日程" : "「\(selectedCategory?.title ?? "")」分类未来 30 天没有日程")
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                Text("可以切换筛选分类，或在日历页选择其他日期添加日程。")
                    .font(theme.font(.caption))
                    .foregroundStyle(theme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 按天分组

    private func daySection(_ group: CalendarDayGroup) -> some View {
        let info = ChineseCalendarInfo.info(for: group.day)
        let isToday = Calendar.current.isDate(group.day, inSameDayAs: runtime.today)
        var subtitleParts: [String] = ["农历\(info.lunarText)"]
        if let badge = info.badgeText {
            subtitleParts.append(badge)
        }
        if let holiday = ChinaHolidayCalendar.info(for: group.day) {
            subtitleParts.append("\(holiday.badgeText) · \(holiday.detailText)")
        }
        subtitleParts.append("\(group.items.count) 项")
        let title = (isToday ? "今天 · " : "") + "\(CalendarDate.monthDayText(group.day)) · \(CalendarDate.weekdayText(group.day))"
        let subtitle = subtitleParts.joined(separator: " · ")

        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: title,
                subtitle: subtitle,
                actionTitle: "当日详情",
                action: {
                    Haptics.selection()
                    router.push(.calendarDay(group.day))
                }
            )
            AuroraCard(padding: 12) {
                VStack(spacing: 8) {
                    ForEach(group.items) { occurrence in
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
        }
    }
}
