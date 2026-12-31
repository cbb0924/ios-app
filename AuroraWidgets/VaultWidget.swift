import SwiftUI
import WidgetKit

/// 账本小组件的时间线条目
struct VaultEntry: TimelineEntry {
    let date: Date
    let totalAssets: Double
    let monthExpense: Double
    let budgetProgress: Double
    let monthlySpend: [Double]
}

/// 账本小组件的时间线提供者
struct VaultProvider: TimelineProvider {
    func placeholder(in context: Context) -> VaultEntry {
        VaultEntry(
            date: Date(),
            totalAssets: 131658.7,
            monthExpense: 6420,
            budgetProgress: 0.8,
            monthlySpend: [5200, 6100, 4800, 7200, 5600, 6420]
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (VaultEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VaultEntry>) -> Void) {
        let now = Date()
        let entry = VaultEntry(
            date: now,
            totalAssets: 131658.7,
            monthExpense: 6420,
            budgetProgress: 0.8,
            monthlySpend: [5200, 6100, 4800, 7200, 5600, 6420]
        )
        let refresh = Calendar.current.date(byAdding: .minute, value: 60, to: now) ?? now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

/// 账本小组件视图（小号 / 中号）
struct VaultWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VaultEntry

    private let accent = Color(hex: 0xAA7A2F)
    private let accent2 = Color(hex: 0x7E5D25)
    private let textPrimary = Color(hex: 0x261F15)
    private let textSecondary = Color(hex: 0x6F6351)
    private let textTertiary = Color(hex: 0xA99B84)
    private let track = Color(hex: 0xEBE0CB)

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
                    colors: [Color(hex: 0xFBF7EF), Color(hex: 0xF1E7D4)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(Color(hex: 0xE9D7AE).opacity(0.6))
                    .frame(width: 150, height: 150)
                    .blur(radius: 26)
                    .offset(x: 84, y: -70)
            }
        }
        .widgetURL(URL(string: "aurora://module/vault"))
    }

    // MARK: - 小号

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 24, height: 24)
                    Image(systemName: "banknote.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                }
                Text("账本 · Vault")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(textSecondary)
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            Text("总资产（元）")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(textSecondary)
            Text(shortCurrency(entry.totalAssets))
                .font(.system(size: 28, weight: .bold, design: .serif))
                .foregroundStyle(textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            TextStyleRow(title: "本月预算已用", value: "\(Int(entry.budgetProgress * 100))%", accent: accent, secondary: textTertiary)
                .padding(.top, 6)
            WidgetBar(value: entry.budgetProgress, colors: [accent, accent2], track: track, height: 5)
                .padding(.top, 4)
        }
    }

    // MARK: - 中号

    private var mediumView: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Image(systemName: "banknote.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(accent)
                    Text("总资产（元）")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(textSecondary)
                }
                Text(formatFull(entry.totalAssets))
                    .font(.system(size: 26, weight: .bold, design: .serif))
                    .foregroundStyle(textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("本月支出 ¥\(Int(entry.monthExpense))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(textSecondary)
                Spacer(minLength: 0)
                WidgetBar(value: entry.budgetProgress, colors: [accent, accent2], track: track, height: 5)
                Text("预算已用 \(Int(entry.budgetProgress * 100))%")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(accent)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            WidgetColumns(
                values: entry.monthlySpend,
                labels: ["3", "4", "5", "6", "7", "8"],
                highlight: accent,
                normal: accent.opacity(0.22),
                labelColor: textTertiary
            )
            .frame(width: 118)
        }
    }

    // MARK: - 格式化

    private func shortCurrency(_ value: Double) -> String {
        if value >= 10000 {
            return String(format: "¥%.2f万", value / 10000)
        }
        return String(format: "¥%.0f", value)
    }

    private func formatFull(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        let text = formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
        return "¥\(text)"
    }

    // MARK: - 大号

    private var largeView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 32, height: 32)
                    Image(systemName: "banknote.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("账本 · Vault")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(textSecondary)
                    Text("资产与月度概览")
                        .font(.system(size: 15, weight: .bold, design: .serif))
                        .foregroundStyle(textPrimary)
                }
                Spacer(minLength: 0)
                Text("近 6 个月支出")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(textTertiary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("总资产（元）")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(textSecondary)
                Text(formatFull(entry.totalAssets))
                    .font(.system(size: 30, weight: .bold, design: .serif))
                    .foregroundStyle(textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("本月支出")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(textSecondary)
                    Text("¥\(Int(entry.monthExpense))")
                        .font(.system(size: 19, weight: .bold, design: .serif))
                        .foregroundStyle(textPrimary)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 3) {
                    Text("本月预算已用")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(textSecondary)
                    Text("\(Int(entry.budgetProgress * 100))%")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                }
            }

            WidgetBar(value: entry.budgetProgress, colors: [accent, accent2], track: track, height: 6)

            Spacer(minLength: 0)

            WidgetColumns(
                values: entry.monthlySpend,
                labels: ["3", "4", "5", "6", "7", "8"],
                highlight: accent,
                normal: accent.opacity(0.22),
                labelColor: textTertiary
            )
        }
    }
}

/// 一行文字说明（左侧标题、右侧数值）
private struct TextStyleRow: View {
    let title: String
    let value: String
    let accent: Color
    let secondary: Color

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(secondary)
            Spacer(minLength: 0)
            Text(value)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
        }
    }
}

/// 账本桌面小组件
struct VaultWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AuroraVaultWidget", provider: VaultProvider()) { entry in
            VaultWidgetView(entry: entry)
        }
        .configurationDisplayName("账本 · 资产与预算")
        .description("在桌面查看总资产、本月支出、预算进度与近 6 个月支出趋势，支持小号 / 中号 / 大号。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
