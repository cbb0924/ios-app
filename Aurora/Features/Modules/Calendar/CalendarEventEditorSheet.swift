import SwiftUI

/// 日历弹层的打开目标：新建（`event == nil`，默认日期 `date`）或编辑已有日程
struct CalendarEditorTarget: Identifiable {
    let id = UUID()
    let event: CalendarEvent?
    let date: Date
}

/// 新建 / 编辑日程弹层。
///
/// 包含标题、分类、全天开关、开始 / 结束时间、重复规则、提醒时机与备注。
/// 保存后由 `CalendarRuntime` 统一规范化、持久化、重排本地通知提醒并刷新桌面小组件。
struct CalendarEventEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: CalendarRuntime
    let editing: CalendarEvent?
    let defaultDate: Date

    @State private var title: String
    @State private var notes: String
    @State private var category: CalendarEventCategory
    @State private var isAllDay: Bool
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var repeatRule: CalendarRepeatRule
    @State private var reminder: CalendarReminderOption
    @State private var showDeleteConfirm = false

    private let calendar = Calendar.current

    init(runtime: CalendarRuntime, editing: CalendarEvent?, defaultDate: Date) {
        self.runtime = runtime
        self.editing = editing
        self.defaultDate = defaultDate
        let calendar = Calendar.current
        let baseStart: Date
        let baseEnd: Date
        if let editing {
            baseStart = editing.startDate
            baseEnd = editing.endDate
        } else {
            let day = calendar.startOfDay(for: defaultDate)
            let now = Date()
            let hour = calendar.component(.hour, from: now)
            let start: Date
            if calendar.isDate(defaultDate, inSameDayAs: now), hour < 23 {
                // 今天新建：默认落在下一个整点
                start = calendar.date(bySettingHour: hour + 1, minute: 0, second: 0, of: day) ?? day
            } else if calendar.isDate(defaultDate, inSameDayAs: now) {
                // 今天已接近零点：默认明天上午 9 点
                let tomorrow = calendar.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
                start = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
            } else {
                // 其他日期新建：默认当天上午 9 点
                start = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
            }
            baseStart = start
            baseEnd = calendar.date(byAdding: .hour, value: 1, to: start) ?? start.addingTimeInterval(3600)
        }
        _title = State(initialValue: editing?.title ?? "")
        _notes = State(initialValue: editing?.notes ?? "")
        _category = State(initialValue: editing?.category ?? .work)
        _isAllDay = State(initialValue: editing?.isAllDay ?? false)
        _startDate = State(initialValue: baseStart)
        _endDate = State(initialValue: baseEnd)
        _repeatRule = State(initialValue: editing?.repeatRule ?? .never)
        _reminder = State(initialValue: editing?.reminder ?? runtime.defaultReminder)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 重复规则分段选择器的绑定
    private var repeatIndex: Binding<Int> {
        Binding(
            get: {
                CalendarRepeatRule.allCases.firstIndex(of: repeatRule) ?? 0
            },
            set: { newValue in
                let all = CalendarRepeatRule.allCases
                let index = clamp(newValue, lower: 0, upper: all.count - 1)
                repeatRule = all[index]
            }
        )
    }

    /// 日期选择器需要显示的组件：全天只选日期，普通日程选日期 + 时间
    private var datePickerComponents: DatePickerComponents {
        isAllDay ? .date : [.date, .hourAndMinute]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        AuroraTextField(placeholder: "日程标题，例如：项目周会", text: $title)

                        categorySection
                        timeCard
                        repeatSection
                        reminderSection
                        AuroraTextField(placeholder: "备注（可选）", text: $notes)

                        Button {
                            guard canSave else { return }
                            save()
                        } label: {
                            Label(editing == nil ? "保存日程" : "保存修改", systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
                        .disabled(!canSave)
                        .opacity(canSave ? 1 : 0.5)
                        .padding(.top, 4)

                        if editing != nil {
                            deleteButton
                        }

                        Text("提醒由系统本地通知按时触发，不需要 App 在后台常驻；重复日程的提醒会在每次打开日历或零点后台刷新时自动续排。")
                            .font(theme.font(.caption2))
                            .foregroundStyle(theme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle(editing == nil ? "新建日程" : "编辑日程")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .tint(theme.accent)
            .onChange(of: isAllDay) { _, newValue in
                adjustDatesForAllDay(newValue)
            }
            .onChange(of: startDate) { _, newValue in
                if isAllDay {
                    if endDate < newValue { endDate = newValue }
                } else if endDate <= newValue {
                    endDate = newValue.addingTimeInterval(3600)
                }
            }
            .confirmationDialog(
                "删除这条日程？",
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("删除日程", role: .destructive) {
                    if let target = self.editing {
                        runtime.deleteEvent(target)
                    }
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除后不可恢复，对应的日程提醒也会一并取消。")
            }
        }
        .presentationDetents([.large])
    }

    // MARK: - 分类

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("分类")
                .font(theme.font(.caption, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(CalendarEventCategory.allCases) { item in
                    categoryChip(item)
                }
            }
        }
    }

    private func categoryChip(_ item: CalendarEventCategory) -> some View {
        let isSelected = item == category
        return Button {
            Haptics.selection()
            category = item
        } label: {
            HStack(spacing: 5) {
                Image(systemName: item.symbol)
                    .font(.system(size: 11, weight: .bold))
                Text(item.title)
                    .font(theme.font(.caption, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? theme.onAccent : item.color)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(
                isSelected ? AnyShapeStyle(item.color) : AnyShapeStyle(item.color.opacity(0.14)),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(item.color.opacity(isSelected ? 0 : 0.28), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 时间

    private var timeCard: some View {
        AuroraCard(padding: 14) {
            VStack(spacing: 12) {
                SidebarToggleRow(
                    symbol: "sun.max.fill",
                    title: "全天",
                    subtitle: "全天日程不显示具体时间，跨天时会连续覆盖每一天",
                    isOn: $isAllDay
                )
                Divider().overlay(theme.cardBorder)
                datePickerRow(title: "开始", symbol: "play.circle.fill", selection: $startDate)
                Divider().overlay(theme.cardBorder)
                datePickerRow(title: "结束", symbol: "stop.circle.fill", selection: $endDate)
            }
        }
    }

    private func datePickerRow(title: String, symbol: String, selection: Binding<Date>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 22)
            Text(title)
                .font(theme.font(.subheadline, weight: .medium))
                .foregroundStyle(theme.textPrimary)
            Spacer(minLength: 6)
            DatePicker(
                title,
                selection: selection,
                displayedComponents: datePickerComponents
            )
            .labelsHidden()
            .datePickerStyle(.compact)
        }
    }

    /// 切换「全天」时调整起止时间：全天对齐到零点，普通日程改为 09:00 起 1 小时
    private func adjustDatesForAllDay(_ allDay: Bool) {
        if allDay {
            let start = calendar.startOfDay(for: startDate)
            var end = calendar.startOfDay(for: endDate)
            if end < start { end = start }
            startDate = start
            endDate = end
        } else {
            let day = calendar.startOfDay(for: startDate)
            let start = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
            startDate = start
            endDate = calendar.date(byAdding: .hour, value: 1, to: start) ?? start.addingTimeInterval(3600)
        }
    }

    // MARK: - 重复

    private var repeatSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("重复")
                .font(theme.font(.caption, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
            PillSelector(options: CalendarRepeatRule.allCases.map { $0.title }, selection: repeatIndex)
            if repeatRule != .never {
                Text(repeatHint)
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var repeatHint: String {
        switch repeatRule {
        case .never:
            return ""
        case .daily:
            return "每天重复一次，从开始日期起生效"
        case .weekly:
            return "每\(CalendarDate.weekdayText(startDate))重复一次，从开始日期起生效"
        case .monthly:
            return "每月 \(calendar.component(.day, from: startDate)) 日重复一次，从开始日期起生效"
        case .yearly:
            return "每年 \(calendar.component(.month, from: startDate)) 月 \(calendar.component(.day, from: startDate)) 日重复一次"
        }
    }

    // MARK: - 提醒

    private var reminderSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("提醒")
                .font(theme.font(.caption, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(CalendarReminderOption.allCases) { option in
                        reminderChip(option)
                    }
                }
                .padding(.vertical, 2)
            }
            Text("选择「不提醒」不会发送通知；其他选项会在日程开始前由系统通知提醒你。")
                .font(theme.font(.caption2))
                .foregroundStyle(theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func reminderChip(_ option: CalendarReminderOption) -> some View {
        let isSelected = option == reminder
        return Button {
            Haptics.selection()
            reminder = option
        } label: {
            HStack(spacing: 5) {
                Image(systemName: option == .none ? "bell.slash.fill" : "bell.fill")
                    .font(.system(size: 11, weight: .bold))
                Text(option.title)
                    .font(theme.font(.caption, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? theme.onAccent : theme.textSecondary)
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(
                isSelected
                    ? AnyShapeStyle(LinearGradient(colors: [theme.accent, theme.accentSecondary], startPoint: .leading, endPoint: .trailing))
                    : AnyShapeStyle(theme.track.opacity(0.6)),
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 删除

    private var deleteButton: some View {
        Button {
            Haptics.impact(.light)
            showDeleteConfirm = true
        } label: {
            Label("删除日程", systemImage: "trash")
                .font(theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(theme.danger)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(theme.danger.opacity(0.14), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 保存

    private func save() {
        guard canSave else { return }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        var event: CalendarEvent
        if let existing = self.editing {
            event = existing
        } else {
            event = CalendarEvent(title: trimmedTitle, startDate: startDate, endDate: endDate)
        }
        event.title = trimmedTitle
        event.notes = trimmedNotes
        event.category = category
        event.isAllDay = isAllDay
        event.startDate = startDate
        event.endDate = endDate
        event.repeatRule = repeatRule
        event.reminder = reminder

        if editing != nil {
            runtime.updateEvent(event)
        } else {
            runtime.addEvent(event)
        }

        // 带了提醒且提醒功能开启时：请求通知权限（首次会弹系统授权框），被拒绝时给出提示
        if reminder != .none, runtime.remindersEnabled {
            Task {
                let granted = await runtime.requestReminderPermissionIfNeeded()
                if !granted {
                    runtime.toastMessage = "通知权限未开启，请到系统设置中允许「小笼包」发送通知"
                }
            }
        }
        dismiss()
    }
}
