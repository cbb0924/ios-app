import SwiftUI
import WidgetKit

/// 专注小组件的时间线条目
struct FocusEntry: TimelineEntry {
    let date: Date
    let minutesToday: Int
    let sessions: Int
    let goalProgress: Double
    let nextTask: String
}

/// 专注小组件的时间线提供者
struct FocusProvider: TimelineProvider {
    func placeholder(in context: Context) -> FocusEntry {
        FocusEntry(
            date: Date(),
            minutesToday: 112,
            sessions: 3,
            goalProgress: 0.62,
            nextTask: "整理产品需求文档"
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (FocusEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FocusEntry>) -> Void) {
        let now = Date()
        let entry = FocusEntry(
            date: now,
            minutesToday: 112,
            sessions: 3,
            goalProgress: 0.62,
            nextTask: "整理产品需求文档"
        )
        let refresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

/// 专注小组件视图（小号 / 中号）
struct FocusWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FocusEntry

    private let accent = Color(hex: 0x5B5BF6)
    private let accent2 = Color(hex: 0x9B7BFF)
    private let textPrimary = Color(hex: 0x171A2E)
    private let textSecondary = Color(hex: 0x5C6380)
    private let textTertiary = Color(hex: 0x9BA1BA)
    private let track = Color(hex: 0xE8EAF6)

    var body: some View {
        Group {
            if family == .systemLarge {
                largeView
            } else if family == .systemMedium {
                mediumView
            } else {
                smallView
            }
        }
        .containerBackground(for: .widget) {
            ZStack {
                LinearGradient(
                    colors: [Color(hex: 0xF1F2FF), Color(hex: 0xFAF8FF)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(accent.opacity(0.16))
                    .frame(width: 150, height: 150)
                    .blur(radius: 28)
                    .offset(x: 86, y: -64)
            }
        }
        .widgetURL(URL(string: "aurora://module/focus"))
    }

    // MARK: - 小号

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 24, height: 24)
                    Image(systemName: "timer")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                }
                Text("专注 · Focus")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(textSecondary)
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(entry.minutesToday)")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(textPrimary)
                Text("分钟")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(textSecondary)
            }
            Text("今日专注 · \(entry.sessions) 个番茄")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(textSecondary)
                .lineLimit(1)
            WidgetBar(value: entry.goalProgress, colors: [accent, accent2], track: track)
                .padding(.top, 8)
        }
    }

    // MARK: - 中号

    private var mediumView: some View {
        HStack(spacing: 16) {
            ZStack {
                WidgetRing(progress: entry.goalProgress, colors: [accent, accent2], track: track, lineWidth: 8)
                VStack(spacing: 0) {
                    Text("\(entry.minutesToday)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(textPrimary)
                    Text("分钟")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(textTertiary)
                }
            }
            .frame(width: 92, height: 92)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "timer")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(accent)
                    Text("今日专注 · 目标 180 分钟")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(textSecondary)
                }
                Text("\(Int(entry.goalProgress * 100))% 已达成")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(textPrimary)
                HStack(spacing: 5) {
                    Image(systemName: "checklist")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(accent)
                    Text("下一项：\(entry.nextTask)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(textSecondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.85), in: Capsule())
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - 大号

    private var largeView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 34, height: 34)
                    Image(systemName: "timer")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("专注 · Focus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(textSecondary)
                    Text("今日专注进度")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(textPrimary)
                }
                Spacer(minLength: 0)
                Text("\(Int(entry.goalProgress * 100))%")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
            }

            HStack(alignment: .center, spacing: 18) {
                ZStack {
                    WidgetRing(progress: entry.goalProgress, colors: [accent, accent2], track: track, lineWidth: 10)
                    VStack(spacing: 0) {
                        Text("\(entry.minutesToday)")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(textPrimary)
                        Text("分钟")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(textTertiary)
                    }
                }
                .frame(width: 108, height: 108)

                VStack(alignment: .leading, spacing: 8) {
                    largeStatRow(title: "已完成番茄", value: "\(entry.sessions) 个")
                    largeStatRow(title: "今日目标", value: "180 分钟")
                    largeStatRow(title: "距离目标", value: "\(max(0, 180 - entry.minutesToday)) 分钟")
                    HStack(spacing: 5) {
                        Image(systemName: "checklist")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(accent)
                        Text("下一项：\(entry.nextTask)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(textSecondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.85), in: Capsule())
                }
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 6) {
                Text("目标达成度")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(textTertiary)
                WidgetBar(value: entry.goalProgress, colors: [accent, accent2], track: track, height: 7)
            }
        }
    }

    private func largeStatRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(textSecondary)
            Spacer(minLength: 0)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(textPrimary)
        }
    }
}

/// 专注桌面小组件
struct FocusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AuroraFocusWidget", provider: FocusProvider()) { entry in
            FocusWidgetView(entry: entry)
        }
        .configurationDisplayName("专注 · 今日进度")
        .description("在桌面查看今日专注时长、番茄数量与下一项任务，支持小号 / 中号 / 大号。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
