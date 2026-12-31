import SwiftUI

/// 训练详情：课程信息 + 训练结构 + 开始 / 结束按钮
struct PulseWorkoutDetail: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme
    let referenceID: String

    private var runtime: PulseRuntime? { env.runtime as? PulseRuntime }
    private var workout: PulseWorkout? {
        runtime?.workouts.first(where: { $0.id == referenceID })
    }
    private var isActive: Bool {
        runtime?.activeWorkout?.id == referenceID
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let workout {
                AuroraCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(theme.gradient)
                                    .frame(width: 60, height: 60)
                                Image(systemName: workout.symbol)
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(theme.onAccent)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(workout.name)
                                    .font(.system(size: 22, weight: .bold, design: theme.fontDesign))
                                    .foregroundStyle(theme.textPrimary)
                                Text(workout.detail)
                                    .font(theme.font(.footnote))
                                    .foregroundStyle(theme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        HStack(spacing: 12) {
                            StatTile(
                                title: "时长",
                                value: "\(workout.minutes)",
                                unit: "分钟",
                                symbol: "clock.fill",
                                tint: theme.accent
                            )
                            StatTile(
                                title: "消耗",
                                value: "\(workout.kcal)",
                                unit: "千卡",
                                symbol: "flame.fill",
                                tint: theme.warning
                            )
                        }

                        if let runtime {
                            if isActive {
                                Button {
                                    runtime.stopWorkout()
                                } label: {
                                    Label("结束训练", systemImage: "stop.fill")
                                }
                                .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
                            } else {
                                Button {
                                    runtime.startWorkout(workout)
                                } label: {
                                    Label("开始训练并同步灵动岛", systemImage: "play.fill")
                                }
                                .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
                            }
                        }
                    }
                }

                AuroraCard {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "训练结构")
                        ForEach(workout.steps.indices, id: \.self) { index in
                            stepRow(index: index + 1, text: workout.steps[index])
                        }
                    }
                }
            } else {
                AuroraCard {
                    Text("训练课程不存在")
                        .font(theme.font(.subheadline))
                        .foregroundStyle(theme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
        }
    }

    private func stepRow(index: Int, text: String) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Text("\(index)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(theme.accent)
                .frame(width: 24, height: 24)
                .background(theme.accent.opacity(0.14), in: Circle())
            Text(text)
                .font(theme.font(.subheadline))
                .foregroundStyle(theme.textSecondary)
            Spacer(minLength: 0)
        }
    }
}

/// 心率详情：实时曲线 + 区间分布
struct PulseHeartDetail: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme

    private var runtime: PulseRuntime? { env.runtime as? PulseRuntime }

    private var currentZoneIndex: Int {
        guard let bpm = runtime?.heartRate else { return 0 }
        switch bpm {
        case ..<65: return 0
        case 65..<100: return 1
        case 100..<140: return 2
        default: return 3
        }
    }

    private let zones: [(title: String, range: String, symbol: String)] = [
        ("静息区间", "< 65 BPM", "moon.zzz.fill"),
        ("日常活动", "65 – 99 BPM", "figure.walk"),
        ("燃脂区间", "100 – 139 BPM", "flame.fill"),
        ("心肺强化", "≥ 140 BPM", "bolt.heart.fill")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AuroraCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(runtime?.heartRate ?? 0)")
                            .font(.system(size: 54, weight: .heavy, design: .rounded))
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                        Text("BPM")
                            .font(theme.font(.headline, weight: .semibold))
                            .foregroundStyle(theme.accent)
                        Spacer()
                        Text(runtime?.heartZoneText ?? "—")
                            .font(theme.font(.caption, weight: .semibold))
                            .foregroundStyle(theme.danger)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(theme.danger.opacity(0.14), in: Capsule())
                    }
                    SparklineView(
                        values: runtime?.samples ?? [],
                        colors: [theme.accent, theme.accentSecondary]
                    )
                    .frame(height: 140)
                }
            }

            HStack(spacing: 12) {
                StatTile(
                    title: "静息心率",
                    value: "\(runtime?.restingHeartRate ?? 0)",
                    unit: "BPM",
                    symbol: "moon.zzz.fill",
                    tint: theme.accentSecondary
                )
                StatTile(
                    title: "平均心率",
                    value: "\(runtime?.averageHeartRate ?? 0)",
                    unit: "BPM",
                    symbol: "heart.fill",
                    tint: theme.danger
                )
            }

            AuroraCard {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "区间分布", subtitle: "当前所处区间会高亮显示")
                    ForEach(zones.indices, id: \.self) { index in
                        zoneRow(index: index)
                    }
                }
            }
        }
    }

    private func zoneRow(index: Int) -> some View {
        let zone = zones[index]
        let isCurrent = index == currentZoneIndex
        return HStack(spacing: 12) {
            Image(systemName: zone.symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isCurrent ? theme.onAccent : theme.accent)
                .frame(width: 34, height: 34)
                .background(isCurrent ? AnyShapeStyle(theme.gradient) : AnyShapeStyle(theme.accent.opacity(0.14)), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(zone.title)
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                Text(zone.range)
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
            }
            Spacer(minLength: 6)
            if isCurrent {
                TagBadge(text: "当前", tint: theme.accent, filled: true)
            }
        }
        .padding(.vertical, 4)
    }
}
