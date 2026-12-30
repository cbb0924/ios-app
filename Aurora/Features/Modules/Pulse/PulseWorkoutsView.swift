import SwiftUI

/// 律动模块 · 训练页
struct PulseWorkoutsView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: PulseRuntime

    var body: some View {
        ModulePage(
            eyebrow: "PULSE · 训练",
            title: "训练课程",
            subtitle: "选择一套训练，开始后自动同步到灵动岛与锁屏"
        ) {
            if runtime.activeWorkout != nil {
                activeBanner
            }
            ForEach(PulseWorkout.samples) { workout in
                workoutCard(workout)
            }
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
                        Text(workout.name)
                            .font(theme.font(.headline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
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
    }
}
