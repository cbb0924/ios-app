import AppIntents
import SwiftUI
import WidgetKit

// MARK: - 可选配置项（AppIntents 枚举）

/// 桌面卡片可选的内容类型
enum IslandWidgetKindOption: String, AppEnum {
    case icons
    case date
    case calendar
    case countdown
    case clock
    case text
    case network
    case memory

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "内容类型"
    static var caseDisplayRepresentations: [IslandWidgetKindOption: DisplayRepresentation] = [
        .icons: DisplayRepresentation(title: "双图标"),
        .date: DisplayRepresentation(title: "日期"),
        .calendar: DisplayRepresentation(title: "农历日历"),
        .countdown: DisplayRepresentation(title: "倒计时"),
        .clock: DisplayRepresentation(title: "时钟"),
        .text: DisplayRepresentation(title: "文字签名"),
        .network: DisplayRepresentation(title: "网速"),
        .memory: DisplayRepresentation(title: "内存")
    ]
}

/// 桌面卡片可选的图标槽位（与 Shared/IslandAssets.xcassets 中的资源名一一对应）
enum IslandWidgetIconOption: String, AppEnum {
    case cat = "island_cat"
    case bunny = "island_bunny"
    case bear = "island_bear"
    case star = "island_star"
    case moon = "island_moon"
    case sun = "island_sun"
    case cloud = "island_cloud"
    case flower = "island_flower"
    case heart = "island_heart"
    case paw = "island_paw"
    case sparkle = "island_sparkle"
    case leaf = "island_leaf"

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "图标"
    static var caseDisplayRepresentations: [IslandWidgetIconOption: DisplayRepresentation] = [
        .cat: DisplayRepresentation(title: "小猫"),
        .bunny: DisplayRepresentation(title: "兔子"),
        .bear: DisplayRepresentation(title: "小熊"),
        .star: DisplayRepresentation(title: "星星"),
        .moon: DisplayRepresentation(title: "月亮"),
        .sun: DisplayRepresentation(title: "太阳"),
        .cloud: DisplayRepresentation(title: "云朵"),
        .flower: DisplayRepresentation(title: "花朵"),
        .heart: DisplayRepresentation(title: "爱心"),
        .paw: DisplayRepresentation(title: "爪印"),
        .sparkle: DisplayRepresentation(title: "闪光"),
        .leaf: DisplayRepresentation(title: "叶子")
    ]
}

/// 桌面卡片可选的日期格式
enum IslandWidgetDateFormatOption: String, AppEnum {
    case fullDate
    case monthDayWeekday
    case yearMonthDay
    case monthDay
    case timeHM
    case timeHMS
    case monthDayTime
    case weekday

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "日期格式"
    static var caseDisplayRepresentations: [IslandWidgetDateFormatOption: DisplayRepresentation] = [
        .fullDate: DisplayRepresentation(title: "年月日 + 星期"),
        .monthDayWeekday: DisplayRepresentation(title: "月日 + 周几"),
        .yearMonthDay: DisplayRepresentation(title: "年月日"),
        .monthDay: DisplayRepresentation(title: "月日"),
        .timeHM: DisplayRepresentation(title: "时:分"),
        .timeHMS: DisplayRepresentation(title: "时:分:秒"),
        .monthDayTime: DisplayRepresentation(title: "月日 + 时间"),
        .weekday: DisplayRepresentation(title: "仅星期")
    ]
}

/// 桌面卡片可选的配色
enum IslandWidgetPaletteOption: String, AppEnum {
    case peach
    case mint
    case sky
    case lemon
    case lavender
    case cream
    case ink
    case matcha

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "配色"
    static var caseDisplayRepresentations: [IslandWidgetPaletteOption: DisplayRepresentation] = [
        .peach: DisplayRepresentation(title: "蜜桃"),
        .mint: DisplayRepresentation(title: "薄荷"),
        .sky: DisplayRepresentation(title: "天空"),
        .lemon: DisplayRepresentation(title: "柠檬"),
        .lavender: DisplayRepresentation(title: "香芋"),
        .cream: DisplayRepresentation(title: "奶油"),
        .ink: DisplayRepresentation(title: "墨黑"),
        .matcha: DisplayRepresentation(title: "抹茶")
    ]
}

// MARK: - 卡片配置 Intent

/// 桌面「灵动岛卡片」小组件的配置项：
/// 不依赖 App Group，用户在桌面长按小组件即可选择内容类型、图标、文案、日期格式与配色。
struct IslandWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "灵动岛卡片"
    static var description = IntentDescription("自定义卡片的内容类型、图标、文案、日期格式与配色。")

    @Parameter(title: "内容类型")
    var kind: IslandWidgetKindOption?

    @Parameter(title: "主图标")
    var leadingIcon: IslandWidgetIconOption?

    @Parameter(title: "副图标（双图标时使用）")
    var trailingIcon: IslandWidgetIconOption?

    @Parameter(title: "标题 / 文案")
    var text: String?

    @Parameter(title: "副标题")
    var subtitle: String?

    @Parameter(title: "日期格式")
    var dateFormat: IslandWidgetDateFormatOption?

    @Parameter(title: "配色")
    var palette: IslandWidgetPaletteOption?

    @Parameter(title: "倒计时目标（yyyy-MM-dd）")
    var targetDateText: String?

    init() {}
}

// MARK: - 时间线

/// 桌面卡片时间线条目
struct IslandWidgetEntry: TimelineEntry {
    let date: Date
    let spec: IslandComponent
    /// 网速 / 内存读数（生成时间线时现场采样）
    var metrics: IslandSystemMetrics = IslandSystemMetrics()
}

/// 桌面卡片时间线提供者
struct IslandWidgetProvider: AppIntentTimelineProvider {

    func placeholder(in context: Context) -> IslandWidgetEntry {
        IslandWidgetEntry(date: Date(), spec: IslandComponent.templates[0])
    }

    func snapshot(for configuration: IslandWidgetIntent, in context: Context) async -> IslandWidgetEntry {
        IslandWidgetEntry(date: Date(), spec: Self.makeSpec(from: configuration))
    }

    func timeline(for configuration: IslandWidgetIntent, in context: Context) async -> Timeline<IslandWidgetEntry> {
        let spec = Self.makeSpec(from: configuration)

        // 网速 / 内存：在生成时间线时现场采样一次（桌面小组件受系统刷新预算限制，无法高频更新）
        var metrics = IslandSystemMetrics()
        if spec.kind.usesSystemMetrics {
            var sampler = IslandMetricsSampler()
            _ = sampler.sample(at: Date())
            if spec.kind == .network {
                // 网速需要两次采样的差值，间隔 0.5 秒取第二次读数
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            metrics = sampler.sample(at: Date())
        }

        // 时钟 / 倒计时 / 网速每分钟刷新一次；内存 5 分钟；其余内容 15 分钟即可
        let refreshMinutes: Int
        switch spec.kind {
        case .clock, .countdown, .network:
            refreshMinutes = 1
        case .memory:
            refreshMinutes = 5
        default:
            refreshMinutes = 15
        }
        let now = Date()
        let refresh = Calendar.current.date(byAdding: .minute, value: refreshMinutes, to: now) ?? now.addingTimeInterval(60)
        return Timeline(entries: [IslandWidgetEntry(date: now, spec: spec, metrics: metrics)], policy: .after(refresh))
    }

    /// 把配置项转换成组件模型
    static func makeSpec(from configuration: IslandWidgetIntent) -> IslandComponent {
        var spec = IslandComponent()
        spec.name = "灵动岛卡片"
        if let kind = configuration.kind, let parsed = IslandContentKind(rawValue: kind.rawValue) {
            spec.kind = parsed
        }
        spec.leadingIcon = configuration.leadingIcon?.rawValue ?? "island_cat"
        spec.trailingIcon = configuration.trailingIcon?.rawValue ?? "island_star"

        let trimmedTitle = configuration.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        spec.title = trimmedTitle.isEmpty ? Self.defaultTitle(for: spec.kind) : trimmedTitle

        let trimmedSubtitle = configuration.subtitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedSubtitle.isEmpty {
            spec.subtitle = trimmedSubtitle
        }

        if let format = configuration.dateFormat, let parsed = IslandDateFormat(rawValue: format.rawValue) {
            spec.dateFormat = parsed
        }
        if let palette = configuration.palette, let parsed = IslandPalette(rawValue: palette.rawValue) {
            spec.palette = parsed
        }

        let rawDate = configuration.targetDateText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !rawDate.isEmpty {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.dateFormat = "yyyy-MM-dd"
            if let date = formatter.date(from: rawDate) {
                spec.targetDate = date
            }
        }
        return spec
    }

    /// 未填写文案时各类型的默认标题
    static func defaultTitle(for kind: IslandContentKind) -> String {
        switch kind {
        case .icons: return "小笼包"
        case .text: return "心想事成"
        case .countdown: return "距离目标"
        case .date, .calendar, .clock, .network, .memory: return ""
        }
    }
}

// MARK: - 桌面卡片视图

/// 桌面「灵动岛卡片」小组件视图
struct IslandWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: IslandWidgetEntry

    var body: some View {
        IslandCardView(spec: entry.spec, date: entry.date, compact: family == .systemSmall, metrics: entry.metrics)
            .containerBackground(for: .widget) {
                Color(hex: entry.spec.palette.topHex)
            }
            .widgetURL(URL(string: "aurora://module/island"))
    }
}

/// 灵动岛卡片：可自由配置内容类型、图标、日期格式与配色的桌面小组件
struct IslandCardWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "AuroraIslandCardWidget",
            intent: IslandWidgetIntent.self,
            provider: IslandWidgetProvider()
        ) { entry in
            IslandWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("灵动岛卡片")
        .description("自定义内容、图标、日期格式与配色的桌面卡片，支持日期、农历日历、倒计时、时钟、双图标、文字签名、网速与内存。")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
