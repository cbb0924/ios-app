import SwiftUI

/// 专注模块 · 任务页
struct FocusTasksView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: FocusRuntime

    @State private var newTitle: String = ""
    @State private var newTag: String = ""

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
            if !runtime.pendingTasks.isEmpty {
                section(title: "进行中", tasks: runtime.pendingTasks)
            }
            if !runtime.doneTasks.isEmpty {
                section(title: "已完成", tasks: runtime.doneTasks)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: runtime.tasks)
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
