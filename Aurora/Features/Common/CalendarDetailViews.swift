import SwiftUI

// MARK: - 某一天的日程详情

/// 日历日详情页：大日期卡片 + 农历 / 干支 / 节气节日 + 当天全部日程。
struct CalendarDayDetail: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    let referenceID: String

    @State private var editorTarget: CalendarEditorTarget?

    private var runtime: CalendarRuntime? { env.runtime as? CalendarRuntime }

    private var date: Date {
        CalendarDate.date(fromKey: referenceID) ?? Date()
    }

    private var occurrences: [CalendarOccurrence] {
        runtime?.occurrences(on: date) ?? []
    }

    var body: some View {
        let calendar = Calendar.current
        let info = ChineseCalendarInfo.info(for: date)
        let holiday = ChinaHolidayCalendar.info(for: date, calendar: calendar)
        let reminderCount = occurrences.filter { $0.event.reminder != .none }.count

        VStack(alignment: .leading, spacing: 16) {
            AuroraCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(calendar.component(.day, from: date))")
                            .font(.system(size: 54, weight: .heavy, design: .rounded))
                            .foregroundStyle(theme.accent)
                            .monospacedDigit()
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(String(calendar.component(.year, from: date)))年\(CalendarDate.monthDayText(date))")
                                .font(.system(size: 17, weight: .bold, design: theme.fontDesign))
                                .foregroundStyle(theme.textPrimary)
                            Text("\(CalendarDate.weekdayText(date)) · 农历\(info.lunarText)")
                                .font(theme.font(.subheadline, weight: .medium))
                                .foregroundStyle(theme.textSecondary)
                            Text(info.ganZhiZodiac)
                                .font(theme.font(.caption))
                                .foregroundStyle(theme.textTertiary)
                        }
                        Spacer(minLength: 0)
                    }

                    if info.badgeText != nil || holiday != nil {
                        HStack(spacing: 6) {
                            if let holiday {
                                TagBadge(
                                    text: "\(holiday.badgeText) · \(holiday.detailText)",
                                    tint: holiday.isHoliday ? theme.danger : theme.accentSecondary,
                                    filled: true
                                )
                            }
                            if let festival = info.festival {
                                TagBadge(text: festival, tint: theme.accent)
                            }
                            if let term = info.solarTerm {
                                TagBadge(text: term, tint: theme.accentSecondary)
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        StatTile(
                            title: "当天日程",
                            value: "\(occurrences.count)",
                            unit: "项",
                            symbol: "calendar.day.timeline.left",
                            tint: theme.accent
                        )
                        StatTile(
                            title: "带提醒",
                            value: "\(reminderCount)",
                            unit: "项",
                            symbol: "bell.fill",
                            tint: theme.accentSecondary
                        )
                    }
                }
            }

            SectionHeader(
                title: "当天日程",
                subtitle: occurrences.isEmpty ? "这一天还没有安排" : "共 \(occurrences.count) 项 · 全天日程优先展示"
            )

            if occurrences.isEmpty {
                AuroraCard(padding: 18) {
                    VStack(spacing: 10) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(theme.accent)
                        Text("这一天还没有日程")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("添加日程后可以设置提醒与重复规则，到点由系统本地通知提醒你")
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            editorTarget = CalendarEditorTarget(event: nil, date: date)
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
                        ForEach(occurrences) { occurrence in
                            CalendarEventRow(
                                occurrence: occurrence,
                                onTap: { router.push(.calendarEvent(occurrence.event)) },
                                onEdit: {
                                    editorTarget = CalendarEditorTarget(event: occurrence.event, date: occurrence.day)
                                },
                                onDelete: {
                                    runtime?.deleteEvent(occurrence.event)
                                }
                            )
                        }
                    }
                }
                Button {
                    editorTarget = CalendarEditorTarget(event: nil, date: date)
                } label: {
                    Label("在 \(CalendarDate.monthDayText(date)) 添加日程", systemImage: "plus")
                }
                .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
            }
        }
        .sheet(item: $editorTarget) { target in
            if let runtime {
                CalendarEventEditorSheet(runtime: runtime, editing: target.event, defaultDate: target.date)
            }
        }
    }
}

// MARK: - 单条日程详情

/// 日程详情页：完整时间 / 重复 / 提醒 / 备注信息，可编辑或删除。
struct CalendarEventDetail: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    let referenceID: String

    @State private var editorTarget: CalendarEditorTarget?
    @State private var showDeleteConfirm = false

    private var runtime: CalendarRuntime? { env.runtime as? CalendarRuntime }

    private var event: CalendarEvent? {
        runtime?.events.first { $0.id.uuidString == referenceID }
    }

    var body: some View {
        if let event {
            VStack(alignment: .leading, spacing: 16) {
                AuroraCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(event.category.color.opacity(0.18))
                                    .frame(width: 46, height: 46)
                                Image(systemName: event.category.symbol)
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(event.category.color)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    TagBadge(text: event.category.title, tint: event.category.color)
                                    if event.isRepeating {
                                        TagBadge(text: event.repeatRule.title, tint: theme.accent)
                                    }
                                    if event.isAllDay {
                                        TagBadge(text: "全天", tint: theme.accentSecondary)
                                    }
                                }
                                Text(event.title)
                                    .font(.system(size: 21, weight: .bold, design: theme.fontDesign))
                                    .foregroundStyle(theme.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }

                        Divider().overlay(theme.cardBorder)

                        infoRow(symbol: "clock.fill", title: "时间", value: timeRangeText(event))
                        if let occurrence = nextOccurrenceText(event) {
                            infoRow(symbol: "calendar.badge.clock", title: "下次发生", value: occurrence)
                        }
                        infoRow(
                            symbol: "bell.fill",
                            title: "提醒",
                            value: event.reminder == .none ? "不提醒" : event.reminder.title
                        )
                        if !event.notes.isEmpty {
                            infoRow(symbol: "text.alignleft", title: "备注", value: event.notes)
                        }
                        infoRow(
                            symbol: "clock.arrow.circlepath",
                            title: "创建时间",
                            value: "\(CalendarDate.monthDayText(event.createdAt)) \(CalendarDate.timeText(event.createdAt))"
                        )
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        Haptics.selection()
                        editorTarget = CalendarEditorTarget(event: event, date: event.startDate)
                    } label: {
                        Label("编辑日程", systemImage: "square.and.pencil")
                    }
                    .buttonStyle(AuroraPrimaryButtonStyle(theme: theme, fullWidth: true))

                    Button {
                        Haptics.impact(.light)
                        showDeleteConfirm = true
                    } label: {
                        Label("删除", systemImage: "trash")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.danger)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(theme.danger.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .sheet(item: $editorTarget) { target in
                if let runtime {
                    CalendarEventEditorSheet(runtime: runtime, editing: target.event, defaultDate: target.date)
                }
            }
            .alert("删除这条日程？", isPresented: $showDeleteConfirm) {
                Button("删除", role: .destructive) {
                    runtime?.deleteEvent(event)
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除后不可恢复，对应的日程提醒也会一并取消。")
            }
        } else {
            AuroraCard {
                Text("这条日程不存在或已被删除")
                    .font(theme.font(.subheadline))
                    .foregroundStyle(theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    // MARK: - 辅助

    private func infoRow(symbol: String, title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 22)
            Text(title)
                .font(theme.font(.subheadline, weight: .medium))
                .foregroundStyle(theme.textSecondary)
                .frame(width: 60, alignment: .leading)
            Text(value)
                .font(theme.font(.subheadline))
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    /// 完整的时间描述
    private func timeRangeText(_ event: CalendarEvent) -> String {
        let calendar = Calendar.current
        let startDay = calendar.startOfDay(for: event.startDate)
        let lastDay = event.lastDay(calendar: calendar)
        let daySpan = calendar.dateComponents([.day], from: startDay, to: lastDay).day ?? 0
        if event.isAllDay {
            let startText = "\(CalendarDate.monthDayText(event.startDate)) \(CalendarDate.weekdayText(event.startDate))"
            if daySpan > 0 {
                return "\(startText) – \(CalendarDate.monthDayText(lastDay))（全天 · 连续 \(daySpan + 1) 天）"
            }
            return "\(startText)（全天）"
        }
        let startTime = "\(CalendarDate.monthDayText(event.startDate)) \(CalendarDate.weekdayText(event.startDate)) \(CalendarDate.timeText(event.startDate))"
        let endDaySame = calendar.isDate(event.endDate, inSameDayAs: event.startDate)
        if endDaySame {
            return "\(startTime) – \(CalendarDate.timeText(event.endDate))"
        }
        return "\(startTime) – \(CalendarDate.monthDayText(event.endDate)) \(CalendarDate.timeText(event.endDate))"
    }

    /// 下一次发生的时间描述（仅重复日程展示）
    private func nextOccurrenceText(_ event: CalendarEvent) -> String? {
        guard event.isRepeating else { return nil }
        let calendar = Calendar.current
        let now = Date()
        let start = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: 366, to: start) else { return nil }
        guard let next = event.occurrences(from: start, to: end, limit: 1, calendar: calendar).first else {
            return "未来一年内暂无"
        }
        if event.isAllDay {
            return "\(CalendarDate.monthDayText(next.start)) \(CalendarDate.weekdayText(next.start))（全天）"
        }
        return "\(CalendarDate.monthDayText(next.start)) \(CalendarDate.weekdayText(next.start)) \(CalendarDate.timeText(next.start))"
    }
}
