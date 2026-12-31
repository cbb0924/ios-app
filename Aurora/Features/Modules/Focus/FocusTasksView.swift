import SwiftUI

/// 专注模块 · 任务页
struct FocusTasksView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: FocusRuntime

    @State private var newTitle: String = ""
    @State private var newTag: String = ""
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
                    Text("长按任意任务可编辑、置顶或删除")
                        .font(theme.font(.caption2))
                        .foregroundStyle(theme.textTertiary)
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
    }

    // MARK: - 新增任务

    private var addCard: some View {
        AuroraCard(padding: 14) {
            VStack(spacing: 10) {
                AuroraTextField(placeholder: "添加一个新任务…", text: $newTitle)
                HStack(spacing: 10) {
                    AuroraTextField(placeholder: "标签（如：工作）", text: $newTag)
                        .frame(width: 150)
                    Button {
                        runtime.addTask(title: newTitle, tag: newTag, estimateMinutes: 25)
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
                            onOpen: { router.push(.focusTask(task)) }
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

/// 编辑任务弹层
struct FocusTaskEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: FocusRuntime
    let task: FocusTask

    @State private var title: String
    @State private var tag: String
    @State private var minutes: Double

    init(runtime: FocusRuntime, task: FocusTask) {
        self.runtime = runtime
        self.task = task
        _title = State(initialValue: task.title)
        _tag = State(initialValue: task.tag)
        _minutes = State(initialValue: Double(min(max(task.estimateMinutes, 5), 120)))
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
                            SidebarSliderRow(
                                symbol: "clock.fill",
                                title: "预计用时",
                                value: $minutes,
                                range: 5...120,
                                step: 5,
                                valueText: "\(Int(minutes)) 分钟"
                            )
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
        updated.estimateMinutes = max(5, Int(minutes))
        runtime.updateTask(updated)
        dismiss()
    }
}
