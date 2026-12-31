import SwiftUI
import WidgetKit

/// 三个模块的每日卡片配色与提示
enum ModuleDailyKind: String {
    case focus
    case pulse
    case vault

    var moduleID: ModuleID {
        switch self {
        case .focus: return .focus
        case .pulse: return .pulse
        case .vault: return .vault
        }
    }

    var title: String { moduleID.displayName }
    var englishName: String { moduleID.englishName }
    var symbol: String { moduleID.symbol }
    var isDark: Bool { moduleID.isDark }

    var accent: Color { Color(hex: moduleID.accentHex) }
    var accent2: Color { Color(hex: moduleID.secondaryHex) }
    var onAccent: Color { Color(hex: moduleID.onAccentHex) }

    var backgroundTop: Color {
        switch self {
        case .focus: return Color(hex: 0xF1F2FF)
        case .pulse: return Color(hex: 0x070B14)
        case .vault: return Color(hex: 0xFBF7EF)
        }
    }

    var backgroundBottom: Color {
        switch self {
        case .focus: return Color(hex: 0xFAF8FF)
        case .pulse: return Color(hex: 0x111C31)
        case .vault: return Color(hex: 0xF1E7D4)
        }
    }

    var textPrimary: Color {
        switch self {
        case .focus: return Color(hex: 0x171A2E)
        case .pulse: return Color(hex: 0xF2F6FF)
        case .vault: return Color(hex: 0x261F15)
        }
    }

    var textSecondary: Color {
        switch self {
        case .focus: return Color(hex: 0x5C6380)
        case .pulse: return Color(hex: 0x94A1BC)
        case .vault: return Color(hex: 0x6F6351)
        }
    }

    var textTertiary: Color {
        switch self {
        case .focus: return Color(hex: 0x9BA1BA)
        case .pulse: return Color(hex: 0x5F6D88)
        case .vault: return Color(hex: 0xA99B84)
        }
    }

    var chipBackground: Color {
        switch self {
        case .focus: return Color.white.opacity(0.85)
        case .pulse: return Color.white.opacity(0.08)
        case .vault: return Color.white.opacity(0.72)
        }
    }

    /// 每日小提示：按星期（周日...周六）取对应一条
    var tips: [String] {
        switch self {
        case .focus:
            return [
                "今天先做最重要的一件事",
                "25 分钟专注 + 5 分钟休息",
                "把手机放到伸手够不到的地方",
                "一次只做一件事，做完再切换",
                "开始比完美更重要",
                "给任务清单留一点余量",
                "回顾今天完成的专注时段"
            ]
        case .pulse:
            return [
                "今天走够 6000 步就很棒",
                "训练前先热身 5 分钟",
                "久坐一小时就起来活动一下",
                "记得补水，少喝含糖饮料",
                "睡前做 5 分钟拉伸放松",
                "心率二区最适合打基础",
                "给身体留一天恢复时间"
            ]
        case .vault:
            return [
                "先记一笔，再决定要不要花",
                "把支出分成「必要」和「想要」",
                "每月发薪先存下 10%",
                "大额支出隔夜再决定",
                "检查一下自动续费订阅",
                "给预算留 10% 弹性空间",
                "月末复盘这个月的三类支出"
            ]
        }
    }
}

/// 每日卡片时间线条目
struct ModuleDailyEntry: TimelineEntry {
    let date: Date
    let kind: ModuleDailyKind
}

/// 每日卡片时间线提供者：一次性生成未来 7 天的条目，每天自动切换日期与农历
struct ModuleDailyProvider: TimelineProvider {
    let kind: ModuleDailyKind

    func placeholder(in context: Context) -> ModuleDailyEntry {
        ModuleDailyEntry(date: Date(), kind: kind)
    }

    func getSnapshot(in context: Context, completion: @escaping (ModuleDailyEntry) -> Void) {
        completion(ModuleDailyEntry(date: Date(), kind: kind))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ModuleDailyEntry>) -> Void) {
        let now = Date()
        var entries: [ModuleDailyEntry] = [ModuleDailyEntry(date: now, kind: kind)]
        let calendar = Calendar.current
        for offset in 1...6 {
            if let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) {
                entries.append(ModuleDailyEntry(date: day, kind: kind))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

/// 三个模块共用的每日卡片视图（日期 + 农历 + 节气节日 + 每日提示）
struct ModuleDailyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ModuleDailyEntry

    private var kind: ModuleDailyKind { entry.kind }

    var body: some View {
        let info = ChineseCalendarInfo.info(for: entry.date)
        let gregorian = Calendar(identifier: .gregorian)
        let month = gregorian.component(.month, from: entry.date)
        let day = gregorian.component(.day, from: entry.date)
        let weekdayIndex = max(0, min(6, gregorian.component(.weekday, from: entry.date) - 1))
        let weekdayNames = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let weekday = weekdayNames[weekdayIndex]
        let tip = kind.tips[weekdayIndex]

        return Group {
            if family == .systemMedium {
                mediumView(info: info, month: month, day: day, weekday: weekday, tip: tip, weekdayIndex: weekdayIndex)
            } else {
                smallView(info: info, month: month, day: day, weekday: weekday, tip: tip)
            }
        }
        .padding(14)
        .containerBackground(for: .widget) {
            ZStack {
                LinearGradient(colors: [kind.backgroundTop, kind.backgroundBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle()
                    .fill(kind.accent.opacity(kind.isDark ? 0.16 : 0.15))
                    .frame(width: 130, height: 130)
                    .blur(radius: 26)
                    .offset(x: 78, y: -56)
            }
        }
        .widgetURL(URL(string: "aurora://module/\(kind.rawValue)"))
    }

    // MARK: - 小号

    private func smallView(info: ChineseCalendarInfo, month: Int, day: Int, weekday: String, tip: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            headerRow(info: info)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(day)")
                    .font(.system(size: 38, weight: .heavy, design: .rounded))
                    .foregroundStyle(kind.textPrimary)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(month)月 · \(weekday)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(kind.textPrimary)
                    Text(info.ganZhiZodiac)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(kind.textSecondary)
                }
            }
            Text(lunarLine(info))
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(kind.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            tipPill(tip)
        }
    }

    // MARK: - 中号

    private func mediumView(info: ChineseCalendarInfo, month: Int, day: Int, weekday: String, tip: String, weekdayIndex: Int) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                headerRow(info: info)
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(day)")
                        .font(.system(size: 42, weight: .heavy, design: .rounded))
                        .foregroundStyle(kind.textPrimary)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(month)月 · \(weekday)")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(kind.textPrimary)
                        Text(info.ganZhiZodiac)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(kind.textSecondary)
                    }
                }
                Text(lunarLine(info))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(kind.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                tipPill(tip)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("接下来几天")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(kind.textTertiary)
                ForEach(0..<4) { offset in
                    tipLine(kind.tips[(weekdayIndex + offset) % 7], highlighted: offset == 0)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
    }

    // MARK: - 组件

    private func lunarLine(_ info: ChineseCalendarInfo) -> String {
        if let badge = info.badgeText {
            return "\(info.lunarText) · \(badge)"
        }
        return info.lunarText
    }

    private func headerRow(info: ChineseCalendarInfo) -> some View {
        HStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [kind.accent, kind.accent2], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 22, height: 22)
                Image(systemName: kind.symbol)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(kind.onAccent)
            }
            Text("\(kind.title) · \(kind.englishName)")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(kind.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let badge = info.badgeText {
                Text(badge)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(kind.accent)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(kind.chipBackground, in: Capsule())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }

    private func tipPill(_ tip: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkles")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(kind.accent)
            Text(tip)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(kind.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(kind.chipBackground, in: Capsule())
    }

    private func tipLine(_ text: String, highlighted: Bool) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(highlighted ? kind.accent : kind.textTertiary.opacity(0.5))
                .frame(width: 5, height: 5)
            Text(text)
                .font(.system(size: 10, weight: highlighted ? .bold : .medium, design: .rounded))
                .foregroundStyle(highlighted ? kind.textPrimary : kind.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }
}

// MARK: - 三个模块的每日卡片小组件

/// 专注 · 每日卡片
struct FocusDailyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AuroraFocusDailyWidget", provider: ModuleDailyProvider(kind: .focus)) { entry in
            ModuleDailyWidgetView(entry: entry)
        }
        .configurationDisplayName("专注 · 每日卡片")
        .description("今日日期、农历、节气节日与每日专注小提示。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// 律动 · 每日卡片
struct PulseDailyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AuroraPulseDailyWidget", provider: ModuleDailyProvider(kind: .pulse)) { entry in
            ModuleDailyWidgetView(entry: entry)
        }
        .configurationDisplayName("律动 · 每日卡片")
        .description("今日日期、农历、节气节日与每日运动小提示。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// 账本 · 每日卡片
struct VaultDailyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AuroraVaultDailyWidget", provider: ModuleDailyProvider(kind: .vault)) { entry in
            ModuleDailyWidgetView(entry: entry)
        }
        .configurationDisplayName("账本 · 每日卡片")
        .description("今日日期、农历、节气节日与每日记账小提示。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
