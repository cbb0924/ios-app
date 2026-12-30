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
            if family == .systemMedium {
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
}

/// 律动桌面小组件
struct PulseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AuroraPulseWidget", provider: PulseProvider()) { entry in
            PulseWidgetView(entry: entry)
        }
        .configurationDisplayName("律动 · 心率与圆环")
        .description("在桌面查看实时心率曲线与今日活动圆环进度。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
