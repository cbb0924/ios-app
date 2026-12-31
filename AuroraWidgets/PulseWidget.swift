import SwiftUI
import WidgetKit

/// 律动小组件的时间线条目
struct PulseEntry: TimelineEntry {
    let date: Date
    let heartRate: Int
    let average: Int
    let samples: [Double]
    let moveGoal: Double
    let exerciseGoal: Double
    let standGoal: Double
}

/// 律动小组件的时间线提供者
struct PulseProvider: TimelineProvider {
    private static let sampleValues: [Double] = [66, 70, 68, 74, 79, 75, 71, 73, 77, 80, 76, 72, 70, 74, 78, 75]

    func placeholder(in context: Context) -> PulseEntry {
        PulseEntry(
            date: Date(),
            heartRate: 72,
            average: 74,
            samples: Self.sampleValues,
            moveGoal: 0.62,
            exerciseGoal: 0.48,
            standGoal: 0.58
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (PulseEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PulseEntry>) -> Void) {
        let now = Date()
        let entry = PulseEntry(
            date: now,
            heartRate: 72,
            average: 74,
            samples: Self.sampleValues,
            moveGoal: 0.62,
            exerciseGoal: 0.48,
            standGoal: 0.58
        )
        let refresh = Calendar.current.date(byAdding: .minute, value: 20, to: now) ?? now.addingTimeInterval(1200)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

/// 律动小组件视图（小号 / 中号）
struct PulseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PulseEntry

    private let accent = Color(hex: 0xB6FF3B)
    private let accent2 = Color(hex: 0x2EE6C5)
    private let textPrimary = Color(hex: 0xF2F6FF)
    private let textSecondary = Color(hex: 0x94A1BC)
    private let textTertiary = Color(hex: 0x5F6D88)
    private let track = Color.white.opacity(0.1)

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
                    colors: [Color(hex: 0x070B14), Color(hex: 0x111C31)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(accent.opacity(0.16))
                    .frame(width: 140, height: 140)
                    .blur(radius: 30)
                    .offset(x: 80, y: 60)
            }
        }
        .widgetURL(URL(string: "aurora://module/pulse"))
    }

    // MARK: - 小号

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 24, height: 24)
                    Image(systemName: "bolt.heart.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color(hex: 0x06110A))
                }
                Text("律动 · Pulse")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(textSecondary)
                Spacer(minLength: 0)
                Image(systemName: "heart.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(hex: 0xFF5C7A))
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(entry.heartRate)")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundStyle(textPrimary)
                Text("BPM")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(accent)
            }
            Text("实时心率 · 平均 \(entry.average)")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(textSecondary)
            WidgetSparkline(values: entry.samples, colors: [accent, accent2])
                .frame(height: 30)
                .padding(.top, 4)
        }
    }

    // MARK: - 中号

    private var mediumView: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFF5C7A))
                    Text("实时心率")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(textSecondary)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(entry.heartRate)")
                        .font(.system(size: 38, weight: .heavy, design: .rounded))
                        .foregroundStyle(textPrimary)
                    Text("BPM")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(accent)
                }
                WidgetSparkline(values: entry.samples, colors: [accent, accent2])
                    .frame(height: 42)
                    .padding(.top, 4)
            }
            VStack(alignment: .leading, spacing: 10) {
                goalRow(title: "活动", value: entry.moveGoal)
                goalRow(title: "训练", value: entry.exerciseGoal)
                goalRow(title: "站立", value: entry.standGoal)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func goalRow(title: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(textSecondary)
                Spacer(minLength: 0)
                Text("\(Int(value * 100))%")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
            }
            WidgetBar(value: value, colors: [accent, accent2], track: track, height: 5)
        }
    }

    // MARK: - 大号

    private var largeView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 32, height: 32)
                    Image(systemName: "bolt.heart.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(hex: 0x06110A))
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("律动 · Pulse")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(textSecondary)
                    Text("今日运动概览")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(textPrimary)
                }
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFF5C7A))
                    Text("\(entry.heartRate) BPM")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(textPrimary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.08), in: Capsule())
            }

            HStack(spacing: 14) {
                largeRing(title: "活动", value: entry.moveGoal)
                largeRing(title: "训练", value: entry.exerciseGoal)
                largeRing(title: "站立", value: entry.standGoal)
                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("心率曲线")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(textSecondary)
                    Spacer(minLength: 0)
                    Text("平均 \(entry.average) BPM")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(accent)
                }
                WidgetSparkline(values: entry.samples, colors: [accent, accent2])
                    .frame(height: 46)
            }

            Spacer(minLength: 0)

            VStack(spacing: 8) {
                goalRow(title: "活动", value: entry.moveGoal)
                goalRow(title: "训练", value: entry.exerciseGoal)
                goalRow(title: "站立", value: entry.standGoal)
            }
        }
    }

    private func largeRing(title: String, value: Double) -> some View {
        VStack(spacing: 6) {
            ZStack {
                WidgetRing(progress: value, colors: [accent, accent2], track: track, lineWidth: 7)
                Text("\(Int(value * 100))%")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(textPrimary)
            }
            .frame(width: 68, height: 68)
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(textSecondary)
        }
    }
}

/// 律动桌面小组件
struct PulseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AuroraPulseWidget", provider: PulseProvider()) { entry in
            PulseWidgetView(entry: entry)
        }
        .configurationDisplayName("律动 · 心率与圆环")
        .description("在桌面查看实时心率曲线与今日活动圆环进度，支持小号 / 中号 / 大号。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
