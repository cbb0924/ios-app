import Foundation
import SwiftUI

/// 专注洞察详情：近 7 天柱状图 + 数据卡片 + 建议
struct FocusInsightDetail: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme

    private var runtime: FocusRuntime? { env.runtime as? FocusRuntime }

    private var weekly: (values: [Double], labels: [String]) {
        runtime?.weeklyFocus ?? (values: [0, 0, 0, 0, 0, 0, 0], labels: ["日", "一", "二", "三", "四", "五", "六"])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AuroraCard {
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "近 7 天专注时长", subtitle: "单位：分钟")
                    BarChartView(
                        values: weekly.values,
                        labels: weekly.labels,
                        highlightIndex: max(0, weekly.values.count - 1)
                    )
                }
            }

            HStack(spacing: 12) {
                StatTile(
                    title: "累计番茄",
                    value: "\(runtime?.completedSessions ?? 0)",
                    unit: "个",
                    symbol: "timer",
                    tint: theme.accent
                )
                StatTile(
                    title: "今日专注",
                    value: "\(runtime?.focusMinutesToday ?? 0)",
                    unit: "分钟",
                    symbol: "flame.fill",
                    tint: theme.warning
                )
            }

            AuroraCard {
                VStack(alignment: .leading, spacing: 10) {
                    Label("洞察建议", systemImage: "sparkles")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    Text(runtime?.lastInsight ?? "保持规律节奏，专注效率会更高。")
                        .font(theme.font(.subheadline))
                        .foregroundStyle(theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("累计专注 \(runtime?.totalFocusMinutes ?? 0) 分钟，近 7 天专注记录会显示在上方柱状图中。")
                        .font(theme.font(.footnote))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// 任务详情：任务信息 + 建议步骤
struct FocusTaskDetail: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme
    let referenceID: String

    private var runtime: FocusRuntime? { env.runtime as? FocusRuntime }
    private var task: FocusTask? {
        runtime?.tasks.first { $0.id.uuidString == referenceID }
    }

    var body: some View {
        if let task, let runtime {
            VStack(alignment: .leading, spacing: 16) {
                AuroraCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 8) {
                            TagBadge(text: task.tag, tint: theme.accent)
                            TagBadge(
                                text: task.isDone ? "已完成" : "进行中",
                                tint: task.isDone ? theme.success : theme.warning
                            )
                        }
                        Text(task.title)
                            .font(.system(size: 22, weight: .bold, design: theme.fontDesign))
                            .foregroundStyle(theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 12) {
                            StatTile(
                                title: "预计用时",
                                value: FocusTimeFormat.clock(seconds: task.estimateSeconds),
                                unit: "",
                                symbol: "clock.fill",
                                tint: theme.accent
                            )
                            StatTile(
                                title: "建议番茄",
                                value: "\(max(1, Int(ceil(Double(task.estimateSeconds) / 1500.0))))",
                                unit: "个",
                                symbol: "timer",
                                tint: theme.warning
                            )
                        }
                        if !task.isDone {
                            Button {
                                runtime.startTask(task)
                                Haptics.notify(.success)
                            } label: {
                                Label("为这个任务开始计时", systemImage: "play.fill")
                            }
                            .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
                        }
                        Button {
                            runtime.toggleTask(task)
                        } label: {
                            Label(
                                task.isDone ? "标记为未完成" : "标记为已完成",
                                systemImage: task.isDone ? "arrow.uturn.backward.circle.fill" : "checkmark.circle.fill"
                            )
                        }
                        .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
                    }
                }

                AuroraCard {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "执行建议")
                        suggestionRow(index: 1, text: "先用 5 分钟拆解任务，明确最小可交付成果")
                        suggestionRow(index: 2, text: "开启一个 \(task.estimateText) 的专注计时")
                        suggestionRow(index: 3, text: "完成后回到任务列表打勾，并记录实际用时")
                    }
                }
            }
        } else {
            AuroraCard {
                Text("任务不存在或已被删除")
                    .font(theme.font(.subheadline))
                    .foregroundStyle(theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private func suggestionRow(index: Int, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(index)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(theme.accent)
                .frame(width: 24, height: 24)
                .background(theme.accent.opacity(0.14), in: Circle())
            Text(text)
                .font(theme.font(.subheadline))
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
