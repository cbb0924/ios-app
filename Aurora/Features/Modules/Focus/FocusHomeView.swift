import SwiftUI

/// 专注模块 · 概览页
struct FocusHomeView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: FocusRuntime

    @State private var editingTask: FocusTask?
    @State private var showGoalEditor = false

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<11: return "早上好"
        case 11..<13: return "中午好"
        case 13..<18: return "下午好"
        case 18..<23: return "晚上好"
        default: return "夜深了"
        }
    }

    var body: some View {
        ModulePage(
            eyebrow: "FOCUS · 专注",
            title: greeting,
            subtitle: "今日已专注 \(runtime.focusMinutesToday) 分钟 · 累计完成 \(runtime.completedSessions) 个番茄"
        ) {
            timerCard
            statRow
            goalCard
            tasksPreview
            insightCard
        }
        .sheet(item: $editingTask) { task in
            FocusTaskEditorSheet(runtime: runtime, task: task)
        }
        .sheet(isPresented: $showGoalEditor) {
            DailyGoalSheet(runtime: runtime)
                .environment(\.auroraTheme, theme)
        }
    }

    // MARK: - 番茄钟卡片

    private var timerCard: some View {
        AuroraCard {
            VStack(spacing: 18) {
                HStack {
                    Label(runtime.phase.title, systemImage: runtime.phase.symbol)
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(theme.accent.opacity(0.12), in: Capsule())
                    Spacer()
                    Text("\(Int(runtime.progress * 100))%")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.textTertiary)
                        .monospacedDigit()
                }

                ZStack {
                    RingProgressView(
                        progress: runtime.progress,
                        lineWidth: 16,
                        colors: [theme.accent, theme.accentSecondary],
                        track: theme.track
                    )
                    .frame(width: 212, height: 212)
                    VStack(spacing: 6) {
                        Text(runtime.remainingText)
                            .font(.system(size: runtime.remainingText.count > 5 ? 36 : 44, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                        if let task = runtime.activeTask, runtime.phase == .focus {
                            Text("正在计时：\(task.title)")
                                .font(theme.font(.caption, weight: .semibold))
                                .foregroundStyle(theme.accent)
                                .lineLimit(1)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 3)
                                .background(theme.accent.opacity(0.12), in: Capsule())
                        } else {
                            Text(runtime.phase == .focus ? "保持专注" : "放松一下")
                                .font(theme.font(.caption, weight: .medium))
                                .foregroundStyle(theme.textSecondary)
                        }
                    }
                }
                .padding(.vertical, 2)

                HStack(spacing: 12) {
                    Button {
                        runtime.resetTimer()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .buttonStyle(AuroraIconButtonStyle(theme: theme))
                    .accessibilityLabel("重置计时")

                    Button {
                        runtime.toggleTimer()
                    } label: {
                        Label(
                            runtime.isTimerRunning ? "暂停专注" : "开始专注",
                            systemImage: runtime.isTimerRunning ? "pause.fill" : "play.fill"
                        )
                    }
                    .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))

                    Button {
                        runtime.skipPhase()
                    } label: {
                        Image(systemName: "forward.end.fill")
                    }
                    .buttonStyle(AuroraIconButtonStyle(theme: theme))
                    .accessibilityLabel("跳过当前阶段")
                }
            }
        }
    }

    // MARK: - 数据概览

    private var statRow: some View {
        HStack(spacing: 12) {
            StatTile(title: "今日专注", value: "\(runtime.focusMinutesToday)", unit: "分钟", symbol: "flame.fill", tint: theme.accent)
            StatTile(title: "完成任务", value: "\(runtime.doneTasks.count)/\(runtime.tasks.count)", unit: "项", symbol: "checkmark.circle.fill", tint: theme.success)
        }
    }

    // MARK: - 今日目标

    private var goalCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("今日目标")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                    Text("\(runtime.focusMinutesToday) / \(runtime.dailyGoalMinutes) 分钟")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.accent)
                        .monospacedDigit()
                    Button {
                        Haptics.selection()
                        showGoalEditor = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(theme.accent)
                            .frame(width: 28, height: 28)
                            .background(theme.accent.opacity(0.12), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("修改每日目标")
                }
                ProgressBar(
                    value: runtime.todayGoalProgress,
                    height: 10,
                    colors: [theme.accent, theme.accentSecondary],
                    track: theme.track
                )
                Text(goalHint)
                    .font(theme.font(.caption))
                    .foregroundStyle(theme.textSecondary)
            }
        }
    }

    private var goalHint: String {
        if runtime.todayGoalProgress >= 1 {
            return "今日目标已达成，保持这个节奏"
        }
        return "再专注 \(max(0, runtime.dailyGoalMinutes - runtime.focusMinutesToday)) 分钟即可达成今日目标（点右上角可自定义目标分钟数）"
    }

    // MARK: - 今日任务预览

    private var tasksPreview: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "今日任务", subtitle: "\(runtime.pendingTasks.count) 项待完成", actionTitle: "全部") {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    router.selectedTab = .focusTasks
                }
            }
            AuroraCard(padding: 14) {
                VStack(spacing: 6) {
                    if runtime.pendingTasks.isEmpty {
                        Text(runtime.tasks.isEmpty ? "还没有任务，去任务页添加第一个吧" : "今天的任务都完成了，休息一下吧")
                            .font(theme.font(.subheadline))
                            .foregroundStyle(theme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 14)
                    } else {
                        ForEach(Array(runtime.pendingTasks.prefix(3))) { task in
                            FocusTaskRow(
                                task: task,
                                onToggle: { runtime.toggleTask(task) },
                                onDelete: { runtime.deleteTask(task) },
                                onEdit: { editingTask = task },
                                onTogglePin: { runtime.toggleTaskPin(task) },
                                onOpen: { router.push(.focusTask(task)) },
                                onStart: { runtime.startTask(task) }
                            )
                            if task.id != runtime.pendingTasks.prefix(3).last?.id {
                                Divider().overlay(theme.cardBorder)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 洞察卡片

    private var insightCard: some View {
        AuroraCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(theme.accent)
                    Text("专注洞察")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                }
                Text(runtime.lastInsight)
                    .font(theme.font(.subheadline))
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    router.push(.focusInsight())
                } label: {
                    Label("查看 7 天趋势", systemImage: "chart.bar.xaxis")
                }
                .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
            }
        }
    }
}

/// 每日目标设置弹层：自由设置每天想专注多少小时 / 分钟
struct DailyGoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: FocusRuntime

    @State private var hours: Int
    @State private var minutes: Int

    init(runtime: FocusRuntime) {
        self.runtime = runtime
        let parts = FocusTimeFormat.components(seconds: max(1, runtime.dailyGoalMinutes) * 60)
        _hours = State(initialValue: parts.hours)
        _minutes = State(initialValue: parts.minutes)
    }

    private var totalMinutes: Int {
        max(1, hours * 60 + minutes)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                VStack(spacing: 16) {
                    Text("每日目标：\(totalMinutes) 分钟")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.accent)
                        .monospacedDigit()
                    HStack(spacing: 0) {
                        TimeComponentPicker(
                            hours: $hours,
                            minutes: $minutes,
                            seconds: .constant(0),
                            maxHours: 24,
                            showsSeconds: false
                        )
                    }
                    .frame(height: 170)
                    Button {
                        Haptics.selection()
                        runtime.dailyGoalMinutes = totalMinutes
                        dismiss()
                    } label: {
                        Label("保存目标", systemImage: "checkmark.circle.fill")
                    }
                    .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            .navigationTitle("每日专注目标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .tint(theme.accent)
        }
        .presentationDetents([.height(360)])
        .presentationDragIndicator(.visible)
    }
}
