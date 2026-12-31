import SwiftUI

/// 律动模块 · 训练页
struct PulseWorkoutsView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: PulseRuntime

    @State private var showEditor = false
    @State private var editingWorkout: PulseWorkout?

    var body: some View {
        ModulePage(
            eyebrow: "PULSE · 训练",
            title: "训练课程",
            subtitle: "自定义你的训练课程，开始后自动同步到灵动岛与锁屏"
        ) {
            if runtime.activeWorkout != nil {
                activeBanner
            }

            HStack(spacing: 10) {
                Text(runtime.workouts.isEmpty ? "还没有课程，点击右侧 + 添加" : "共 \(runtime.workouts.count) 套课程 · 长按可编辑 / 置顶 / 删除")
                    .font(theme.font(.caption))
                    .foregroundStyle(theme.textSecondary)
                Spacer(minLength: 6)
                Button {
                    Haptics.impact(.light)
                    showEditor = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(theme.onAccent)
                        .frame(width: 44, height: 44)
                        .background(theme.gradient, in: Circle())
                        .shadow(color: theme.accent.opacity(0.35), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("添加训练课程")
            }

            if runtime.workouts.isEmpty {
                AuroraCard(padding: 20) {
                    VStack(spacing: 10) {
                        Image(systemName: "figure.run.circle")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(theme.accent)
                        Text("还没有训练课程")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("点击右上角 + 添加一套属于你自己的训练课程（名称、时长、消耗、强度都由你定义）")
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                ForEach(runtime.sortedWorkouts) { workout in
                    workoutCard(workout)
                }
            }
        }
        .sheet(isPresented: $showEditor) {
            WorkoutEditorSheet(runtime: runtime)
        }
        .sheet(item: $editingWorkout) { workout in
            WorkoutEditorSheet(runtime: runtime, editing: workout)
        }
    }

    // MARK: - 进行中的训练

    private var activeBanner: some View {
        AuroraCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 8, height: 8)
                    Text("正在训练 · \(runtime.activeWorkout?.name ?? "")")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                    Text("剩余 \(runtime.remainingWorkoutText)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.accent)
                        .monospacedDigit()
                }
                ProgressBar(
                    value: runtime.workoutProgress,
                    height: 10,
                    colors: [theme.accent, theme.accentSecondary],
                    track: theme.track
                )
                HStack {
                    Text("已用时 \(runtime.elapsedText) · 实时心率 \(runtime.heartRate) BPM")
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                    Spacer()
                    Button {
                        runtime.stopWorkout()
                    } label: {
                        Label("结束训练", systemImage: "stop.fill")
                    }
                    .buttonStyle(.plain)
                    .font(theme.font(.caption, weight: .semibold))
                    .foregroundStyle(theme.danger)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(theme.danger.opacity(0.14), in: Capsule())
                }
            }
        }
    }

    // MARK: - 课程卡片

    private func workoutCard(_ workout: PulseWorkout) -> some View {
        let isActive = runtime.activeWorkout?.id == workout.id
        return AuroraCard(padding: 14) {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(theme.gradient)
                            .frame(width: 48, height: 48)
                        Image(systemName: workout.symbol)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(theme.onAccent)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            if workout.isPinned {
                                Image(systemName: "pin.fill")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(theme.accent)
                            }
                            Text(workout.name)
                                .font(theme.font(.headline, weight: .semibold))
                                .foregroundStyle(theme.textPrimary)
                                .lineLimit(1)
                        }
                        Text(workout.detail)
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    Button {
                        Haptics.selection()
                        router.push(.pulseWorkout(workout))
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(theme.textTertiary)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("查看训练详情")
                }

                HStack(spacing: 8) {
                    TagBadge(text: "\(workout.minutes) 分钟", tint: theme.accent)
                    TagBadge(text: "\(workout.kcal) 千卡", tint: theme.warning)
                    TagBadge(text: workout.level, tint: theme.accentSecondary)
                    Spacer(minLength: 4)
                    Button {
                        if isActive {
                            runtime.stopWorkout()
                        } else {
                            runtime.startWorkout(workout)
                        }
                    } label: {
                        Text(isActive ? "结束" : "开始")
                            .font(theme.font(.caption, weight: .bold))
                            .foregroundStyle(isActive ? theme.danger : theme.onAccent)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background {
                                if isActive {
                                    Capsule().fill(theme.danger.opacity(0.16))
                                } else {
                                    Capsule().fill(
                                        LinearGradient(
                                            colors: [theme.accent, theme.accentSecondary],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .contextMenu {
            Button {
                editingWorkout = workout
            } label: {
                Label("编辑", systemImage: "square.and.pencil")
            }
            Button {
                runtime.toggleWorkoutPin(workout)
            } label: {
                Label(workout.isPinned ? "取消置顶" : "置顶", systemImage: workout.isPinned ? "pin.slash" : "pin")
            }
            Button(role: .destructive) {
                runtime.deleteWorkout(workout)
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }
}

/// 添加 / 编辑训练课程弹层
struct WorkoutEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: PulseRuntime
    let editing: PulseWorkout?

    @State private var name: String
    @State private var detail: String
    @State private var minutesText: String
    @State private var kcalText: String
    @State private var levelIndex: Int
    @State private var symbol: String

    init(runtime: PulseRuntime, editing: PulseWorkout? = nil) {
        self.runtime = runtime
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _detail = State(initialValue: editing?.detail ?? "")
        _minutesText = State(initialValue: editing.map { "\($0.minutes)" } ?? "20")
        _kcalText = State(initialValue: editing.map { "\($0.kcal)" } ?? "150")
        let level = editing?.level ?? "中强度"
        _levelIndex = State(initialValue: PulseWorkout.levelOptions.firstIndex(of: level) ?? 1)
        _symbol = State(initialValue: editing?.symbol ?? PulseWorkout.symbolOptions[0])
    }

    private var parsedMinutes: Int? {
        let value = Int(minutesText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let value, value > 0 else { return nil }
        return value
    }

    private var parsedKcal: Int? {
        let value = Int(kcalText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let value, value >= 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedMinutes != nil && parsedKcal != nil
    }

    private var levelBinding: Binding<Int> {
        Binding(
            get: { clamp(levelIndex, lower: 0, upper: PulseWorkout.levelOptions.count - 1) },
            set: { levelIndex = $0 }
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        AuroraTextField(placeholder: "课程名称，例如：晨间慢跑", text: $name)
                        AuroraTextField(placeholder: "训练简介，例如：配速 6'00\" · 约 3 公里", text: $detail)

                        HStack(spacing: 10) {
                            AuroraTextField(placeholder: "时长（分钟）", text: $minutesText, keyboard: .numberPad)
                            AuroraTextField(placeholder: "消耗（千卡）", text: $kcalText, keyboard: .numberPad)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("训练强度")
                                .font(theme.font(.caption, weight: .semibold))
                                .foregroundStyle(theme.textSecondary)
                            PillSelector(options: PulseWorkout.levelOptions, selection: levelBinding)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("课程图标")
                                .font(theme.font(.caption, weight: .semibold))
                                .foregroundStyle(theme.textSecondary)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 8)], spacing: 8) {
                                ForEach(PulseWorkout.symbolOptions, id: \.self) { item in
                                    symbolChip(item)
                                }
                            }
                        }

                        Button {
                            guard canSave else { return }
                            save()
                        } label: {
                            Label(editing == nil ? "保存课程" : "保存修改", systemImage: "checkmark.circle.fill")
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
            .navigationTitle(editing == nil ? "添加训练课程" : "编辑训练课程")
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

    private func symbolChip(_ item: String) -> some View {
        let isSelected = item == symbol
        return Button {
            Haptics.selection()
            symbol = item
        } label: {
            Image(systemName: item)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isSelected ? theme.onAccent : theme.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .background(
                    isSelected ? AnyShapeStyle(theme.gradient) : AnyShapeStyle(theme.track.opacity(0.5)),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
        }
        .buttonStyle(.plain)
    }

    private func save() {
        guard let minutes = parsedMinutes, let kcal = parsedKcal else { return }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalDetail = trimmedDetail.isEmpty ? "自定义训练 · \(minutes) 分钟" : trimmedDetail
        let level = PulseWorkout.levelOptions[clamp(levelIndex, lower: 0, upper: PulseWorkout.levelOptions.count - 1)]
        if editing != nil {
            var updated = editing!
            updated.name = trimmedName
            updated.detail = finalDetail
            updated.minutes = minutes
            updated.kcal = kcal
            updated.level = level
            updated.symbol = symbol
            runtime.updateWorkout(updated)
        } else {
            runtime.addWorkout(
                name: trimmedName,
                symbol: symbol,
                minutes: minutes,
                kcal: kcal,
                level: level,
                detail: finalDetail
            )
        }
        dismiss()
    }
}
