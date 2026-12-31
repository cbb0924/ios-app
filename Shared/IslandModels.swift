import Foundation
import SwiftUI

// MARK: - 内容类型

/// 灵动岛组件的内容类型：决定卡片与灵动岛中展示的核心信息。
enum IslandContentKind: String, Codable, CaseIterable, Identifiable {
    /// 双图标（左图标 + 右图标）
    case icons
    /// 日期（多种格式可选）
    case date
    /// 农历日历（公历日 + 农历 + 节日 + 节气 + 干支生肖）
    case calendar
    /// 倒计时（到指定日期）
    case countdown
    /// 时钟（时间 + 日期）
    case clock
    /// 自定义文字签名
    case text
    /// 实时网速（下行 / 上行，每 10 秒采样）
    case network
    /// 内存状态（总内存 / 可用内存 / 已用内存）
    case memory

    var id: String { rawValue }

    /// 中文名称
    var title: String {
        switch self {
        case .icons: return "双图标"
        case .date: return "日期"
        case .calendar: return "农历日历"
        case .countdown: return "倒计时"
        case .clock: return "时钟"
        case .text: return "文字签名"
        case .network: return "网速"
        case .memory: return "内存"
        }
    }

    /// 类型图标（SF Symbol）
    var symbol: String {
        switch self {
        case .icons: return "face.smiling.inverse"
        case .date: return "calendar"
        case .calendar: return "calendar.badge.clock"
        case .countdown: return "hourglass"
        case .clock: return "clock.fill"
        case .text: return "text.quote"
        case .network: return "wifi"
        case .memory: return "memorychip"
        }
    }

    /// 简短说明
    var summary: String {
        switch self {
        case .icons: return "左右各放一个可爱图标"
        case .date: return "支持 8 种日期格式"
        case .calendar: return "农历、节日、节气、干支"
        case .countdown: return "距离目标日期还有多久"
        case .clock: return "实时时间与日期"
        case .text: return "自定义标题与副标题"
        case .network: return "实时下行 / 上行网速，每 10 秒采样"
        case .memory: return "总内存与可用内存，每 10 秒采样"
        }
    }

    /// 是否需要网速 / 内存这类系统实时读数
    var usesSystemMetrics: Bool {
        self == .network || self == .memory
    }
}

// MARK: - 日期格式

/// 组件支持的日期显示格式（全部按简体中文输出）。
enum IslandDateFormat: String, Codable, CaseIterable, Identifiable {
    /// 2026年12月31日 星期四
    case fullDate
    /// 12月31日 周四
    case monthDayWeekday
    /// 2026年12月31日
    case yearMonthDay
    /// 12月31日
    case monthDay
    /// 14:05
    case timeHM
    /// 14:05:32
    case timeHMS
    /// 12月31日 14:05
    case monthDayTime
    /// 星期四
    case weekday

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fullDate: return "年月日 + 星期"
        case .monthDayWeekday: return "月日 + 周几"
        case .yearMonthDay: return "年月日"
        case .monthDay: return "月日"
        case .timeHM: return "时:分"
        case .timeHMS: return "时:分:秒"
        case .monthDayTime: return "月日 + 时间"
        case .weekday: return "仅星期"
        }
    }

    /// DateFormatter 格式串
    var format: String {
        switch self {
        case .fullDate: return "yyyy年M月d日 EEEE"
        case .monthDayWeekday: return "M月d日 EEE"
        case .yearMonthDay: return "yyyy年M月d日"
        case .monthDay: return "M月d日"
        case .timeHM: return "HH:mm"
        case .timeHMS: return "HH:mm:ss"
        case .monthDayTime: return "M月d日 HH:mm"
        case .weekday: return "EEEE"
        }
    }

    /// 是否是纯时间格式
    var isTimeOnly: Bool {
        self == .timeHM || self == .timeHMS
    }

    /// 格式化器缓存：DateFormatter 创建成本很高，预览每秒刷新时复用同一实例可显著减少卡顿
    private static let formatterLock = NSLock()
    private static var formatterCache: [String: DateFormatter] = [:]

    /// 取得（或创建）指定格式串的格式化器
    private static func formatter(for format: String) -> DateFormatter {
        formatterLock.lock()
        defer { formatterLock.unlock() }
        if let cached = formatterCache[format] { return cached }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = format
        formatterCache[format] = formatter
        return formatter
    }

    /// 按当前设备时区格式化日期（加锁保证多线程安全）
    func text(for date: Date) -> String {
        let formatter = Self.formatter(for: format)
        Self.formatterLock.lock()
        defer { Self.formatterLock.unlock() }
        return formatter.string(from: date)
    }
}

// MARK: - 配色

/// 组件配色方案：决定卡片渐变背景与文字颜色。
enum IslandPalette: String, Codable, CaseIterable, Identifiable {
    case peach
    case mint
    case sky
    case lemon
    case lavender
    case cream
    case ink
    case matcha

    var id: String { rawValue }

    var title: String {
        switch self {
        case .peach: return "蜜桃"
        case .mint: return "薄荷"
        case .sky: return "天空"
        case .lemon: return "柠檬"
        case .lavender: return "香芋"
        case .cream: return "奶油"
        case .ink: return "墨黑"
        case .matcha: return "抹茶"
        }
    }

    /// 渐变起始色
    var topHex: UInt32 {
        switch self {
        case .peach: return 0xFFE3EC
        case .mint: return 0xE0FBF3
        case .sky: return 0xDFF0FF
        case .lemon: return 0xFFF6D6
        case .lavender: return 0xECE5FF
        case .cream: return 0xFFF7EF
        case .ink: return 0x1C1C22
        case .matcha: return 0xE9F6DF
        }
    }

    /// 渐变结束色
    var bottomHex: UInt32 {
        switch self {
        case .peach: return 0xFFF1DC
        case .mint: return 0xD9F2FF
        case .sky: return 0xEAF4FF
        case .lemon: return 0xFFFBEA
        case .lavender: return 0xF7ECFF
        case .cream: return 0xFFF1F1
        case .ink: return 0x2B2B33
        case .matcha: return 0xF4FBE9
        }
    }

    /// 主文字颜色
    var textHex: UInt32 {
        switch self {
        case .peach: return 0x4A2B33
        case .mint: return 0x173B36
        case .sky: return 0x17324D
        case .lemon: return 0x4A3B10
        case .lavender: return 0x2E2350
        case .cream: return 0x4A3527
        case .ink: return 0xF7F7FB
        case .matcha: return 0x263B1E
        }
    }

    /// 次级文字颜色
    var secondaryHex: UInt32 {
        switch self {
        case .peach: return 0x8B6470
        case .mint: return 0x4E7C74
        case .sky: return 0x4F7391
        case .lemon: return 0x8A7A45
        case .lavender: return 0x6E628F
        case .cream: return 0x8D7A6B
        case .ink: return 0xB9BCCB
        case .matcha: return 0x5E7A52
        }
    }

    /// 强调色（图标、角标、高亮）
    var accentHex: UInt32 {
        switch self {
        case .peach: return 0xF2608E
        case .mint: return 0x2BB89E
        case .sky: return 0x4C97F0
        case .lemon: return 0xE8A51F
        case .lavender: return 0x8A6BF2
        case .cream: return 0xE08A52
        case .ink: return 0xF8D86B
        case .matcha: return 0x6FA855
        }
    }

    var backgroundColors: [Color] { [Color(hex: topHex), Color(hex: bottomHex)] }
    var textColor: Color { Color(hex: textHex) }
    var secondaryColor: Color { Color(hex: secondaryHex) }
    var accentColor: Color { Color(hex: accentHex) }
}

// MARK: - 图标目录

/// 图标槽位：`id` 同时是 `Shared/IslandAssets.xcassets` 中的图片资源名。
/// 用户往资源目录里添加同名图片即可直接生效；图片不存在时自动回退到 SF Symbol。
/// 用户新增的自定义图标记录（对应一张保存在本机的图片）。
///
/// `id` 是图标槽位名（例如 `island_custom_ab12cd34`），会写进组件配置的
/// `leadingIcon` / `trailingIcon` 中，实时活动与桌面卡片按同一 ID 引用。
struct IslandCustomIconRecord: Codable, Identifiable, Hashable {
    /// 槽位名（唯一）
    let id: String
    /// 用户给图标起的名字
    var name: String
    /// 创建时间
    var createdAt: Date
}

struct IslandIconOption: Identifiable, Hashable {
    let id: String
    let title: String
    let symbol: String
}

/// 内置图标槽位目录（12 个可替换图片位）
enum IslandIconCatalog {
    static let options: [IslandIconOption] = [
        IslandIconOption(id: "island_cat", title: "小猫", symbol: "cat.fill"),
        IslandIconOption(id: "island_bunny", title: "兔子", symbol: "hare.fill"),
        IslandIconOption(id: "island_bear", title: "小熊", symbol: "teddybear.fill"),
        IslandIconOption(id: "island_star", title: "星星", symbol: "star.fill"),
        IslandIconOption(id: "island_moon", title: "月亮", symbol: "moon.stars.fill"),
        IslandIconOption(id: "island_sun", title: "太阳", symbol: "sun.max.fill"),
        IslandIconOption(id: "island_cloud", title: "云朵", symbol: "cloud.fill"),
        IslandIconOption(id: "island_flower", title: "花朵", symbol: "camera.macro"),
        IslandIconOption(id: "island_heart", title: "爱心", symbol: "heart.fill"),
        IslandIconOption(id: "island_paw", title: "爪印", symbol: "pawprint.fill"),
        IslandIconOption(id: "island_sparkle", title: "闪光", symbol: "sparkles"),
        IslandIconOption(id: "island_leaf", title: "叶子", symbol: "leaf.fill")
    ]

    /// 查询图标的回退 SF Symbol 名称（自定义图标没有图片数据时回退到通用图片符号）
    static func symbol(for id: String) -> String {
        options.first { $0.id == id }?.symbol ?? "photo.fill"
    }

    /// 查询图标的中文名称（自定义图标由界面从记录中读取名称）
    static func title(for id: String) -> String {
        options.first { $0.id == id }?.title ?? "自定义图标"
    }

    /// 是否为内置默认图标
    static func isDefault(_ id: String) -> Bool {
        options.contains { $0.id == id }
    }
}

// MARK: - 胶囊布局 / 图标尺寸

/// 灵动岛胶囊内的图文排列方式。
enum IslandCapsuleLayout: String, Codable, CaseIterable, Identifiable {
    /// 图标在左、文字在右（默认）
    case iconLeading
    /// 文字信息在左、图标在右
    case iconTrailing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .iconLeading: return "图标在左"
        case .iconTrailing: return "图标在右"
        }
    }

    /// 简短说明（附在选项下方）
    var detail: String {
        switch self {
        case .iconLeading: return "图标在左 · 文字在右"
        case .iconTrailing: return "文字在左 · 图标在右"
        }
    }
}

/// 灵动岛内图标大小的可调范围与默认值（「我的 → 灵动岛偏好」中设置）
enum IslandIconMetrics {
    /// 最小图标尺寸（pt）
    static let minSize: CGFloat = 14
    /// 最大图标尺寸（pt）
    static let maxSize: CGFloat = 26
    /// 默认紧凑态图标尺寸（pt）
    static let defaultSize: CGFloat = 18
}

// MARK: - 组件模型

/// 用户自定义的灵动岛 / 组件卡片配置。
/// 纯数据结构（Codable + Hashable），可直接作为实时活动的状态在 App 与扩展之间传递。
struct IslandComponent: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    /// 组件名称（在工坊与灵动岛展开态展示）
    var name: String = "新组件"
    /// 内容类型
    var kind: IslandContentKind = .calendar
    /// 主图标槽位（同时也是 Shared/IslandAssets.xcassets 中的资源名）
    var leadingIcon: String = "island_cat"
    /// 副图标槽位（双图标模式 / 展开态右侧）
    var trailingIcon: String = "island_star"
    /// 自定义标题（文字签名使用）
    var title: String = ""
    /// 自定义副标题（文字签名 / 双图标说明使用）
    var subtitle: String = ""
    /// 日期格式
    var dateFormat: IslandDateFormat = .monthDayWeekday
    /// 倒计时目标日期
    var targetDate: Date = Date().addingTimeInterval(60 * 60 * 24 * 30)
    /// 配色方案
    var palette: IslandPalette = .peach
    /// 是否置顶
    var isPinned: Bool = false
    /// 创建时间
    var createdAt: Date = Date()
    /// 胶囊布局（可选以兼容旧数据；nil 视作「图标在左」）
    var capsuleLayout: IslandCapsuleLayout? = nil
    /// 胶囊留白区域的动效（可选以兼容旧数据；nil 视作默认「呼吸」）
    var animation: IslandAnimationStyle? = nil

    /// 实际生效的留白动效：未设置时默认「呼吸」，让新旧组件都自带一点灵动感
    var resolvedAnimation: IslandAnimationStyle { animation ?? .breathe }

    /// 是否采用「文字在左、图标在右」的胶囊布局（双图标组件没有文字信息，始终不反向）
    var isIconTrailing: Bool {
        capsuleLayout == .iconTrailing && kind != .icons
    }

    /// 首次进入模块时预置的示例组件（可自由编辑 / 删除）
    static var templates: [IslandComponent] {
        let now = Date()
        return [
            IslandComponent(
                name: "猫咪日历",
                kind: .calendar,
                leadingIcon: "island_cat",
                trailingIcon: "island_star",
                title: "",
                subtitle: "",
                dateFormat: .monthDayWeekday,
                targetDate: now.addingTimeInterval(60 * 60 * 24 * 30),
                palette: .peach,
                isPinned: true,
                createdAt: now
            ),
            IslandComponent(
                name: "今日日期",
                kind: .date,
                leadingIcon: "island_sun",
                trailingIcon: "island_cloud",
                title: "",
                subtitle: "",
                dateFormat: .fullDate,
                targetDate: now.addingTimeInterval(60 * 60 * 24 * 30),
                palette: .mint,
                isPinned: false,
                createdAt: now.addingTimeInterval(-1)
            ),
            IslandComponent(
                name: "目标倒计时",
                kind: .countdown,
                leadingIcon: "island_sparkle",
                trailingIcon: "island_heart",
                title: "距离目标",
                subtitle: "",
                dateFormat: .yearMonthDay,
                targetDate: now.addingTimeInterval(60 * 60 * 24 * 30),
                palette: .sky,
                isPinned: false,
                createdAt: now.addingTimeInterval(-2)
            ),
            IslandComponent(
                name: "双图标",
                kind: .icons,
                leadingIcon: "island_cat",
                trailingIcon: "island_bunny",
                title: "小笼包",
                subtitle: "今天也要开心",
                dateFormat: .monthDayWeekday,
                targetDate: now.addingTimeInterval(60 * 60 * 24 * 30),
                palette: .lavender,
                isPinned: false,
                createdAt: now.addingTimeInterval(-3)
            ),
            IslandComponent(
                name: "夜间时钟",
                kind: .clock,
                leadingIcon: "island_moon",
                trailingIcon: "island_star",
                title: "",
                subtitle: "",
                dateFormat: .timeHM,
                targetDate: now.addingTimeInterval(60 * 60 * 24 * 30),
                palette: .ink,
                isPinned: false,
                createdAt: now.addingTimeInterval(-4)
            ),
            IslandComponent(
                name: "每日一句",
                kind: .text,
                leadingIcon: "island_flower",
                trailingIcon: "island_leaf",
                title: "心想事成",
                subtitle: "慢慢来，会很快",
                dateFormat: .monthDayWeekday,
                targetDate: now.addingTimeInterval(60 * 60 * 24 * 30),
                palette: .lemon,
                isPinned: false,
                createdAt: now.addingTimeInterval(-5)
            ),
            IslandComponent(
                name: "实时网速",
                kind: .network,
                leadingIcon: "island_cloud",
                trailingIcon: "island_sparkle",
                title: "",
                subtitle: "",
                dateFormat: .monthDayWeekday,
                targetDate: now.addingTimeInterval(60 * 60 * 24 * 30),
                palette: .sky,
                isPinned: false,
                createdAt: now.addingTimeInterval(-6)
            ),
            IslandComponent(
                name: "内存状态",
                kind: .memory,
                leadingIcon: "island_star",
                trailingIcon: "island_paw",
                title: "",
                subtitle: "",
                dateFormat: .monthDayWeekday,
                targetDate: now.addingTimeInterval(60 * 60 * 24 * 30),
                palette: .mint,
                isPinned: false,
                createdAt: now.addingTimeInterval(-7)
            )
        ]
    }
}

// MARK: - 渲染数据

/// 某个组件在指定时刻需要展示的全部文案，供 App 预览、锁屏卡片与灵动岛共享。
struct IslandRenderInfo: Equatable {
    /// 主文案（大号字）
    let primary: String
    /// 副文案（小号字）
    let secondary: String
    /// 角标（节日 / 节气）
    let badge: String?
    /// 公历日，例如 "31"
    let dayNumber: String
    /// 公历月日，例如 "12月31日"
    let monthDayText: String
    /// 星期全称，例如 "星期四"
    let weekdayFull: String
    /// 星期简称，例如 "周四"
    let weekdayShort: String
    /// 农历文本，例如 "冬月初二"
    let lunarText: String
    /// 干支 + 生肖，例如 "丙午马年"
    let ganZhiZodiac: String
    /// 公历完整日期（供倒计时目标等使用）
    let fullDateText: String
}

extension IslandComponent {

    /// 复用公历日历实例，避免每次渲染都重新创建
    private static let gregorian = Calendar(identifier: .gregorian)
    /// 星期全称
    private static let weekdaysFull = ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"]
    /// 星期简称
    private static let weekdaysShort = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]

    /// 计算该组件在指定时刻的展示文案
    /// - Parameters:
    ///   - date: 计算时刻
    ///   - metrics: 系统实时读数（仅网速 / 内存组件使用）
    func renderInfo(at date: Date, metrics: IslandSystemMetrics = IslandSystemMetrics()) -> IslandRenderInfo {
        let gregorian = Self.gregorian
        let month = gregorian.component(.month, from: date)
        let day = gregorian.component(.day, from: date)
        let weekdayIndex = gregorian.component(.weekday, from: date) - 1
        let weekdayFull = Self.weekdaysFull[min(max(weekdayIndex, 0), 6)]
        let weekdayShort = Self.weekdaysShort[min(max(weekdayIndex, 0), 6)]
        let monthDayText = "\(month)月\(day)日"
        let fullDateText = dateFormat == .yearMonthDay ? dateFormat.text(for: date) : IslandDateFormat.yearMonthDay.text(for: date)

        let lunar = ChineseCalendarInfo.info(for: date)
        // 网速 / 内存组件与日期无关，不展示节日节气角标
        let badge: String? = kind.usesSystemMetrics ? nil : lunar.badgeText

        var primary = ""
        var secondary = ""

        switch kind {
        case .icons:
            primary = title.isEmpty ? name : title
            secondary = subtitle
        case .date:
            primary = dateFormat.text(for: date)
            secondary = lunar.lunarText + " · " + lunar.ganZhiZodiac
        case .calendar:
            primary = "\(day)"
            secondary = lunar.lunarText
        case .countdown:
            let interval = targetDate.timeIntervalSince(date)
            if interval <= 0 {
                primary = "已到达"
                secondary = "目标 " + IslandDateFormat.yearMonthDay.text(for: targetDate)
            } else {
                let days = Int(ceil(interval / 86400))
                primary = "\(days) 天"
                let prefix = title.trimmingCharacters(in: .whitespacesAndNewlines)
                secondary = (prefix.isEmpty ? "距离目标" : prefix) + " " + IslandDateFormat.yearMonthDay.text(for: targetDate)
            }
        case .clock:
            primary = dateFormat == .timeHMS
                ? IslandDateFormat.timeHMS.text(for: date)
                : IslandDateFormat.timeHM.text(for: date)
            secondary = dateFormat.isTimeOnly
                ? "\(monthDayText) \(weekdayShort)"
                : dateFormat.text(for: date)
        case .text:
            primary = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? name : title
            secondary = subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? lunar.lunarText : subtitle
        case .network:
            if metrics.hasNetworkSample {
                primary = "↓ " + IslandMetricsFormat.speed(metrics.downloadBytesPerSecond)
                secondary = "↑ " + IslandMetricsFormat.speed(metrics.uploadBytesPerSecond)
            } else {
                primary = "— —"
                secondary = "正在采集网速…"
            }
        case .memory:
            if metrics.hasMemoryData {
                let total = metrics.totalMemoryBytes
                let available = min(metrics.availableMemoryBytes, total)
                let used = total > available ? total - available : 0
                primary = "可用 " + IslandMetricsFormat.memory(available)
                secondary = "总内存 " + IslandMetricsFormat.memory(total) + " · 已用 " + IslandMetricsFormat.memory(used)
            } else {
                primary = "— —"
                secondary = "正在读取内存…"
            }
        }

        return IslandRenderInfo(
            primary: primary,
            secondary: secondary,
            badge: badge,
            dayNumber: "\(day)",
            monthDayText: monthDayText,
            weekdayFull: weekdayFull,
            weekdayShort: weekdayShort,
            lunarText: lunar.lunarText,
            ganZhiZodiac: lunar.ganZhiZodiac,
            fullDateText: fullDateText
        )
    }

    /// 灵动岛紧凑态右侧的简短文本（图标类组件返回空字符串，由视图改用图标展示）
    func compactTrailingText(at date: Date, metrics: IslandSystemMetrics = IslandSystemMetrics()) -> String {
        let info = renderInfo(at: date, metrics: metrics)
        switch kind {
        case .icons:
            return ""
        case .calendar:
            return info.lunarText
        case .countdown:
            return info.primary.replacingOccurrences(of: " ", with: "")
        case .date:
            // 紧凑态用最短的等价表述，避免长日期撑宽灵动岛胶囊
            switch dateFormat {
            case .weekday:
                return info.weekdayShort
            case .timeHM, .timeHMS:
                return info.primary
            case .monthDayTime:
                return "\(Self.compactMonthDay(at: date)) \(IslandDateFormat.timeHM.text(for: date))"
            case .fullDate, .monthDayWeekday, .yearMonthDay, .monthDay:
                return Self.compactMonthDay(at: date)
            }
        case .clock:
            // 时钟紧凑态只显示到分钟
            return IslandDateFormat.timeHM.text(for: date)
        case .text:
            // 自定义文字最多显示 4 个字，避免长标题撑宽胶囊
            return String(info.primary.prefix(4))
        case .network:
            return metrics.hasNetworkSample ? IslandMetricsFormat.compactSpeed(metrics.downloadBytesPerSecond) : "—"
        case .memory:
            return metrics.hasMemoryData ? IslandMetricsFormat.compactMemory(metrics.availableMemoryBytes) : "—"
        }
    }

    /// 紧凑态月日短格式，例如「12/31」
    private static func compactMonthDay(at date: Date) -> String {
        let gregorian = Self.gregorian
        return "\(gregorian.component(.month, from: date))/\(gregorian.component(.day, from: date))"
    }

    /// 实时活动状态刷新用的指纹：文案变化时才更新 ActivityKit 状态，减少无意义刷新
    func liveFingerprint(at date: Date, metrics: IslandSystemMetrics = IslandSystemMetrics()) -> String {
        let info = renderInfo(at: date, metrics: metrics)
        let trailing = compactTrailingText(at: date, metrics: metrics)
        let badge = info.badge ?? ""
        return "\(info.primary)|\(info.secondary)|\(trailing)|\(badge)|\(palette.rawValue)|\(kind.rawValue)"
    }
}
