import SwiftUI

/// 专注模块 · 任务页
struct FocusTasksView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: FocusRuntime

    @State private var newTitle: String = ""
    @State private var newTag: String = ""
    /// 新任务的预计用时（秒），默认 25 分钟，可自定义时 / 分 / 秒
    @State private var newDurationSeconds: Int = 25 * 60
    @State private var showNewDurationPicker = false
    @State private var editingTask: FocusTask?

    private var canAdd: Bool {
        !newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ModulePage(
            eyebrow: "FOCUS · 任务",
            title: "任务清单",
            subtitle: "\(runtime.pendingTasks.count) 项进行中 · \(runtime.doneTasks.count) 项已完成"
        ) {
            addCard
            if runtime.tasks.isEmpty {
                AuroraCard(padding: 20) {
                    VStack(spacing: 8) {
                        Image(systemName: "checklist")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(theme.accent)
                        Text("还没有任务")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("在上方输入一个任务名称，点击「添加」创建第一个任务")
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                if !runtime.tasks.isEmpty {
                    Text("点任务右侧的播放按钮可为该任务单独计时，计时结束自动完成；长按可编辑、置顶或删除")
                        .font(theme.font(.caption2))
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !runtime.pendingTasks.isEmpty {
                    section(title: "进行中", tasks: runtime.pendingTasks)
                }
                if !runtime.doneTasks.isEmpty {
                    section(title: "已完成", tasks: runtime.doneTasks)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: runtime.tasks)
        .sheet(item: $editingTask) { task in
            FocusTaskEditorSheet(runtime: runtime, task: task)
        }
        .sheet(isPresented: $showNewDurationPicker) {
            TaskDurationSheet(seconds: $newDurationSeconds)
                .environment(\.auroraTheme, theme)
        }
    }

    // MARK: - 新增任务

    private var addCard: some View {
        AuroraCard(padding: 14) {
            VStack(spacing: 10) {
                AuroraTextField(placeholder: "添加一个新任务…", text: $newTitle)
                HStack(spacing: 10) {
                    // 预计用时按钮：点击后自定义时 / 分 / 秒
                    Button {
                        Haptics.selection()
                        showNewDurationPicker = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "clock.fill")
                                .font(.system(size: 12, weight: .semibold))
                            Text(FocusTimeFormat.clock(seconds: newDurationSeconds))
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                        }
                        .foregroundStyle(theme.accent)
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .background(theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("自定义预计用时")
                    AuroraTextField(placeholder: "标签（如：工作）", text: $newTag)
                }
                Button {
                    runtime.addTask(title: newTitle, tag: newTag, estimateSeconds: newDurationSeconds)
                    newTitle = ""
                    newTag = ""
                } label: {
                    Label("添加", systemImage: "plus")
                }
                .buttonStyle(AuroraPrimaryButtonStyle(theme: theme, fullWidth: true))
                .opacity(canAdd ? 1 : 0.5)
                .disabled(!canAdd)
            }
        }
    }

    // MARK: - 分组列表

    private func section(title: String, tasks: [FocusTask]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title, subtitle: "\(tasks.count) 项")
            AuroraCard(padding: 14) {
                VStack(spacing: 6) {
                    ForEach(tasks) { task in
                        FocusTaskRow(
                            task: task,
                            onToggle: { runtime.toggleTask(task) },
                            onDelete: { runtime.deleteTask(task) },
                            onEdit: { editingTask = task },
                            onTogglePin: { runtime.toggleTaskPin(task) },
                            onOpen: { router.push(.focusTask(task)) },
                            onStart: { runtime.startTask(task) }
                        )
                        if task.id != tasks.last?.id {
                            Divider().overlay(theme.cardBorder)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 时 / 分 / 秒选择控件

/// 时 / 分 / 秒三列滚轮选择器（任务预计用时、每日目标共用）
struct TimeComponentPicker: View {
    @Environment(\.auroraTheme) private var theme
    @Binding var hours: Int
    @Binding var minutes: Int
    @Binding var seconds: Int
    var maxHours: Int = 12
    /// 是否显示秒列（每日目标只需要时 / 分）
    var showsSeconds: Bool = true

    var body: some View {
        HStack(spacing: 0) {
            wheel(title: "时", selection: $hours, range: 0...maxHours)
            wheel(title: "分", selection: $minutes, range: 0...59)
            if showsSeconds {
                wheel(title: "秒", selection: $seconds, range: 0...59)
            }
        }
        .frame(height: 170)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.track.opacity(0.5))
        )
    }

    private func wheel(title: String, selection: Binding<Int>, range: ClosedRange<Int>) -> some View {
        VStack(spacing: 2) {
            Picker(title, selection: selection) {
                ForEach(range, id: \.self) { value in
                    Text("\(value) \(title)")
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .tag(value)
                }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            .clipped()
        }
    }
}

/// 预计用时选择弹层：自定义时 / 分 / 秒，最小 1 秒
struct TaskDurationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @Binding var seconds: Int

    @State private var hours: Int
    @State private var minutes: Int
    @State private var secs: Int

    init(seconds: Binding<Int>) {
        _seconds = seconds
        let parts = FocusTimeFormat.components(seconds: seconds.wrappedValue)
        _hours = State(initialValue: parts.hours)
        _minutes = State(initialValue: parts.minutes)
        _secs = State(initialValue: parts.seconds)
    }

    private var totalSeconds: Int {
        max(1, hours * 3600 + minutes * 60 + secs)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                VStack(spacing: 16) {
                    Text(FocusTimeFormat.duration(seconds: totalSeconds))
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.accent)
                        .monospacedDigit()
                    TimeComponentPicker(hours: $hours, minutes: $minutes, seconds: $secs)
                    Button {
                        Haptics.selection()
                        seconds = totalSeconds
                        dismiss()
                    } label: {
                        Label("确定", systemImage: "checkmark.circle.fill")
                    }
                    .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            .navigationTitle("预计用时 · 时 / 分 / 秒")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .tint(theme.accent)
        }
        .presentationDetents([.height(380)])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - 编辑任务弹层

/// 编辑任务弹层
struct FocusTaskEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: FocusRuntime
    let task: FocusTask

    @State private var title: String
    @State private var tag: String
    @State private var hours: Int
    @State private var minutes: Int
    @State private var secs: Int

    init(runtime: FocusRuntime, task: FocusTask) {
        self.runtime = runtime
        self.task = task
        _title = State(initialValue: task.title)
        _tag = State(initialValue: task.tag)
        let parts = FocusTimeFormat.components(seconds: task.estimateSeconds)
        _hours = State(initialValue: parts.hours)
        _minutes = State(initialValue: parts.minutes)
        _secs = State(initialValue: parts.seconds)
    }

    private var totalSeconds: Int {
        max(1, hours * 3600 + minutes * 60 + secs)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        AuroraTextField(placeholder: "任务名称", text: $title)
                        AuroraTextField(placeholder: "标签（如：工作）", text: $tag)

                        AuroraCard(padding: 14) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Label("预计用时", systemImage: "clock.fill")
                                        .font(theme.font(.subheadline, weight: .semibold))
                                        .foregroundStyle(theme.textPrimary)
                                    Spacer()
                                    Text(FocusTimeFormat.duration(seconds: totalSeconds))
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(theme.accent)
                                        .monospacedDigit()
                                }
                                TimeComponentPicker(hours: $hours, minutes: $minutes, seconds: $secs)
                            }
                        }

                        Button {
                            guard canSave else { return }
                            save()
                        } label: {
                            Label("保存修改", systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
                        .disabled(!canSave)
                        .opacity(canSave ? 1 : 0.5)
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("编辑任务")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .tint(theme.accent)
        }
        .presentationDetents([.large])
    }

    private func save() {
        var updated = task
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.title = trimmedTitle
        let trimmedTag = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.tag = trimmedTag.isEmpty ? "随手记" : trimmedTag
        updated.estimateSeconds = totalSeconds
        runtime.updateTask(updated)
        dismiss()
    }
}
