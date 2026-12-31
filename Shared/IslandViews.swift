import SwiftUI
import UIKit

// MARK: - 图标尺寸环境值

/// 环境值：灵动岛 / 预览中图标的显示尺寸（pt）。
/// 主 App 在「我的 → 灵动岛偏好」调节后即时生效；实时活动扩展从 `ContentState.iconSize` 注入。
private struct IslandIconSizeKey: EnvironmentKey {
    static let defaultValue: CGFloat = IslandIconMetrics.defaultSize
}

extension EnvironmentValues {
    var islandIconSize: CGFloat {
        get { self[IslandIconSizeKey.self] }
        set { self[IslandIconSizeKey.self] = newValue }
    }
}

// MARK: - 常驻刷新环境值

/// 环境值：是否处于「会被系统挂起」的实时活动（灵动岛 / 锁屏）中。
///
/// 实时活动的扩展进程没有常驻计时器，App 退到后台后视图不会重新求值：
/// - `Text(Date(), style: .time)` 在实时活动里**不会**自动走动，会停在下发状态的那一刻；
/// - iOS 18+ 的 `Text(.currentDate, format:)`（`TimeDataSource`）由系统在分钟 / 秒边界自动刷新，
///   且输出格式完全由 `Date.FormatStyle` 决定（可以只显示「时:分」，不会带秒）；
/// - iOS 17 只有 `Text(timerInterval:)` 会被系统持续推进，而它固定显示到秒。
///
/// 因此实时活动里把该环境值置为 `true`：时钟 / 含时间的日期交给 `IslandSystemClockText`，
/// iOS 18+ 按组件设置显示（「时:分」不带秒），iOS 17 退化为格式正确的静态时间；
/// 桌面小组件仍用 `.time` / 计时文本（由系统按分钟刷新，不会停）。
private struct IslandTickingClockKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var islandTickingClock: Bool {
        get { self[IslandTickingClockKey.self] }
        set { self[IslandTickingClockKey.self] = newValue }
    }
}

// MARK: - 图标视图

/// 组件图标视图：
/// 优先使用环境中的自定义（用户上传）图标 → 其次加载 `Shared/IslandAssets.xcassets` 中与 `iconID` 同名的图片
/// → 都没有时自动回退到 `IslandIconCatalog` 中的 SF Symbol，保证任何情况下都有图标可显示。
struct IslandIconView: View {
    let iconID: String
    var size: CGFloat
    var tint: Color

    @Environment(\.islandCustomIcons) private var customIcons

    var body: some View {
        Group {
            if iconID.isEmpty {
                EmptyView()
            } else if let data = customIcons[iconID], let image = IslandCustomIconCache.image(id: iconID, data: data) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
            } else if UIImage(named: iconID) != nil {
                Image(iconID)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
            } else {
                Image(systemName: IslandIconCatalog.symbol(for: iconID))
                    .font(.system(size: size * 0.78, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: size, height: size)
            }
        }
    }
}

// MARK: - 系统托管的动态文本

/// 由系统驱动的时钟文本，严格按组件设置显示：
/// - 「时:分」只显示到分钟，「时:分:秒」才显示秒，不会额外加秒；
/// - 实时活动（环境值 `islandTickingClock == true`）：
///   - iOS 18+：`IslandLiveTimeText`，系统在分钟 / 秒边界自动刷新，挂后台 / 锁屏后仍继续走动；
///   - iOS 17：系统只提供带秒的 `Text(timerInterval:)`，无法既不带秒又后台自动走，
///     这里退化为按设置的静态时间（回到 App 或零点刷新时校正）；
/// - 桌面小组件：`.time` 样式（到分钟）或计时文本（到秒），由系统按分钟刷新。
///
/// 仅用于小组件扩展 / 实时活动（`live == true`）。
struct IslandSystemClockText: View {
    /// 是否显示秒（组件日期格式为「时:分:秒」时为 true）
    var showsSeconds: Bool = false

    /// 是否处于实时活动（灵动岛 / 锁屏）
    @Environment(\.islandTickingClock) private var ticking

    var body: some View {
        if ticking {
            if #available(iOS 18.0, *) {
                // iOS 18+：系统托管当前时间，按设置输出「时:分」/「时:分:秒」
                IslandLiveTimeText(showsSeconds: showsSeconds)
            } else if showsSeconds {
                // iOS 17：秒格式用计时文本，格式一致且后台可走
                Text(timerInterval: Self.todayRange(), countsDown: false, showsHours: true)
            } else {
                // iOS 17：不显示秒只能显示静态时间（格式与设置一致）
                Text(IslandDateFormat.timeHM.text(for: Date()))
            }
        } else if showsSeconds {
            // 桌面小组件：计时区间到秒
            Text(timerInterval: Self.todayRange(), countsDown: false, showsHours: true)
        } else {
            // 桌面小组件：系统按分钟刷新，默认只显示到分钟
            Text(Date(), style: .time)
        }
    }

    /// 本地时区「今天零点 → 明天零点」的时间区间
    static func todayRange(now: Date = Date()) -> ClosedRange<Date> {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86400)
        return start...end
    }
}

/// iOS 18+ 系统托管的实时时钟文本（`TimeDataSource`）。
///
/// 与 `Text(Date(), style: .time)` 不同，它由系统按格式的离散边界持续推进：
/// - 只有「时:分」时每分钟刷新一次，不会显示秒；
/// - 含秒时每秒刷新；
/// - App 挂后台 / 锁屏后依然有效，无需实时活动推送或 App 唤醒。
@available(iOS 18.0, *)
struct IslandLiveTimeText: View {
    /// 是否显示秒（对应组件设置「时:分:秒」）
    var showsSeconds: Bool = false

    var body: some View {
        Text(TimeDataSource<Date>.currentDate, format: Self.style(showsSeconds: showsSeconds))
    }

    /// 与 App 内 `IslandDateFormat` 一致的格式：中文、公历、当前时区，24 小时制
    static func style(showsSeconds: Bool) -> Date.FormatStyle {
        var style = Date.FormatStyle(
            date: nil,
            time: nil,
            locale: Locale(identifier: "zh_CN"),
            calendar: Calendar(identifier: .gregorian),
            timeZone: .current
        )
        .hour(.twoDigits(amPM: .omitted))
        .minute()
        if showsSeconds {
            style = style.second()
        }
        return style
    }
}

/// 主数值文本：App 内预览（`live == false`）显示按 `date` 计算出的静态文案；
/// 实时活动 / 桌面小组件（`live == true`）中，时钟与含时间的日期交给 `IslandSystemClockText`
/// （按组件设置显示，不带多余的秒），其它类型保持与设置一致的静态文案。
struct IslandPrimaryTextView: View {
    /// 组件配置
    let spec: IslandComponent
    /// 计算静态文案使用的时刻（实时活动为最近一次状态更新时间）
    let date: Date
    /// 是否处于系统托管环境（实时活动 / 桌面小组件）
    var live: Bool = false
    /// 展开态中过长的日期 / 时钟回退为月日，避免挤压布局
    var fallbackToMonthDay: Bool = false
    /// 字体
    var font: Font
    /// 文字颜色
    var color: Color
    /// 行数限制
    var lineLimit: Int = 1
    /// 最小缩放比例
    var minimumScaleFactor: CGFloat = 0.5

    var body: some View {
        Group {
            if live {
                liveContent
            } else {
                Text(staticText)
            }
        }
        .font(font.monospacedDigit())
        .foregroundStyle(color)
        .lineLimit(lineLimit)
        .minimumScaleFactor(minimumScaleFactor)
    }

    /// 当前时刻对应的静态文案
    private var info: IslandRenderInfo { spec.renderInfo(at: date) }

    /// 静态文案：展开态对过长的日期 / 时钟回退为月日；
    /// 「月日 + 时间」在展开态只保留时间（月日已由左侧副标题显示），避免被回退成只剩月日、丢掉时间
    private var staticText: String {
        if fallbackToMonthDay, spec.kind == .date, spec.dateFormat == .monthDayTime {
            return IslandDateFormat.timeHM.text(for: date)
        }
        if fallbackToMonthDay, (spec.kind == .date || spec.kind == .clock) {
            return info.primary.count > 8 ? info.monthDayText : info.primary
        }
        return info.primary
    }

    /// 系统托管环境下的内容：只有时钟与含时间的日期交给系统时钟，
    /// 倒计时保持设置里的「N 天 / 已到达」（不额外显示秒），其余仍用静态文案
    @ViewBuilder
    private var liveContent: some View {
        if fallbackToMonthDay, spec.kind == .date, spec.dateFormat == .monthDayTime {
            // 展开态「月日 + 时间」：月日已在左侧副标题，这里只显示时间（按设置到分钟，挂后台仍持续走动）
            IslandSystemClockText()
        } else if fallbackToMonthDay, (spec.kind == .date || spec.kind == .clock), info.primary.count > 8 {
            Text(info.monthDayText)
        } else {
            switch spec.kind {
            case .clock:
                IslandSystemClockText(showsSeconds: spec.dateFormat == .timeHMS)
            case .date:
                switch spec.dateFormat {
                case .timeHM:
                    IslandSystemClockText()
                case .timeHMS:
                    IslandSystemClockText(showsSeconds: true)
                case .monthDayTime:
                    // 日期部分静态（跨天由零点刷新更新），时间部分按设置仅显示到分钟
                    HStack(spacing: 0) {
                        Text(info.monthDayText + " ")
                        IslandSystemClockText()
                    }
                default:
                    Text(staticText)
                }
            default:
                Text(staticText)
            }
        }
    }
}

// MARK: - 组件卡片（App 内预览 / 锁屏实时活动 / 桌面小组件共用）

/// 灵动岛组件卡片：按组件配置渲染成一张圆角渐变卡片。
/// - `compact == true` 时尺寸更紧凑（用于桌面小号小组件与工坊网格预览）。
/// - `live == true` 时表示运行在实时活动 / 桌面小组件中，时钟与倒计时等交给系统持续刷新。
struct IslandCardView: View {
    let spec: IslandComponent
    let date: Date
    var compact: Bool = false
    /// 是否使用系统托管的动态文本（实时活动 / 桌面小组件中为 true）
    var live: Bool = false

    private var palette: IslandPalette { spec.palette }
    private var cornerRadius: CGFloat { compact ? 22 : 28 }

    var body: some View {
        let info = spec.renderInfo(at: date)
        return ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: palette.backgroundColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            decoration
            content(info: info)
                .padding(compact ? 12 : 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.55), lineWidth: 1)
        )
    }

    /// 背景装饰光斑：使用径向渐变模拟柔光，比模糊滤镜开销低得多，滑动更顺滑
    private var decoration: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [palette.accentColor.opacity(0.24), palette.accentColor.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: compact ? 48 : 65
                    )
                )
                .frame(width: compact ? 96 : 130, height: compact ? 96 : 130)
                .offset(x: compact ? 54 : 72, y: compact ? 50 : 64)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.5), Color.white.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: compact ? 27 : 36
                    )
                )
                .frame(width: compact ? 54 : 72, height: compact ? 54 : 72)
                .offset(x: compact ? -56 : -70, y: compact ? -54 : -66)
        }
        .allowsHitTesting(false)
    }

    // MARK: - 内容分发

    @ViewBuilder
    private func content(info: IslandRenderInfo) -> some View {
        switch spec.kind {
        case .icons:
            iconsContent(info: info)
        case .calendar:
            calendarContent(info: info)
        case .date, .countdown, .clock, .text:
            standardContent(info: info)
        }
    }

    /// 标准排版：标题行 + 主文案 + 副文案
    private func standardContent(info: IslandRenderInfo) -> some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 6) {
            headerRow(info: info, iconSize: compact ? 16 : 20)
            Spacer(minLength: 0)
            IslandPrimaryTextView(
                spec: spec,
                date: date,
                live: live,
                font: .system(size: primarySize(length: info.primary.count), weight: .bold, design: .rounded),
                color: palette.textColor,
                lineLimit: 1,
                minimumScaleFactor: 0.45
            )
            if !info.secondary.isEmpty {
                Text(info.secondary)
                    .font(.system(size: compact ? 10 : 11, weight: .medium, design: .rounded))
                    .foregroundStyle(palette.secondaryColor)
                    .lineLimit(compact ? 1 : 2)
                    .minimumScaleFactor(0.6)
            }
        }
    }

    private func primarySize(length: Int) -> CGFloat {
        if compact {
            return length > 10 ? 18 : 22
        }
        if spec.kind == .text {
            return length > 8 ? 22 : 28
        }
        return length > 12 ? 22 : 30
    }

    /// 双图标排版
    private func iconsContent(info: IslandRenderInfo) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                iconBubble(spec.leadingIcon, size: compact ? 28 : 38)
                Spacer(minLength: 0)
                if let badge = info.badge {
                    badgePill(badge)
                }
                iconBubble(spec.trailingIcon, size: compact ? 28 : 38)
            }
            Spacer(minLength: 0)
            if !info.primary.isEmpty {
                Text(info.primary)
                    .font(.system(size: compact ? 13 : 16, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            if !info.secondary.isEmpty {
                Text(info.secondary)
                    .font(.system(size: compact ? 9 : 11, weight: .medium))
                    .foregroundStyle(palette.secondaryColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
    }

    /// 农历日历排版：大号公历日 + 农历 + 干支生肖 + 节日节气角标
    private func calendarContent(info: IslandRenderInfo) -> some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 6) {
            HStack(spacing: 6) {
                IslandIconView(iconID: spec.leadingIcon, size: compact ? 16 : 20, tint: palette.accentColor)
                Text("\(info.monthDayText) · \(info.weekdayFull)")
                    .font(.system(size: compact ? 10 : 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.secondaryColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Spacer(minLength: 0)
                if let badge = info.badge {
                    badgePill(badge)
                }
            }
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: compact ? 8 : 10) {
                Text(info.dayNumber)
                    .font(.system(size: compact ? 38 : 50, weight: .heavy, design: .rounded))
                    .foregroundStyle(palette.textColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                VStack(alignment: .leading, spacing: 2) {
                    Text(info.lunarText)
                        .font(.system(size: compact ? 12 : 16, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.textColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("\(info.ganZhiZodiac) · \(info.weekdayShort)")
                        .font(.system(size: compact ? 9 : 11, weight: .medium))
                        .foregroundStyle(palette.secondaryColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }
            }
        }
    }

    // MARK: - 小组件

    /// 卡片顶部标题行：图标 + 组件名 + 角标
    private func headerRow(info: IslandRenderInfo, iconSize: CGFloat) -> some View {
        HStack(spacing: 6) {
            IslandIconView(iconID: spec.leadingIcon, size: iconSize, tint: palette.accentColor)
            Text(spec.name.isEmpty ? spec.kind.title : spec.name)
                .font(.system(size: compact ? 10 : 12, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.secondaryColor)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let badge = info.badge {
                badgePill(badge)
            }
        }
    }

    /// 节日 / 节气角标
    private func badgePill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: compact ? 8 : 10, weight: .bold, design: .rounded))
            .foregroundStyle(palette.accentColor)
            .padding(.horizontal, compact ? 6 : 8)
            .padding(.vertical, compact ? 3 : 4)
            .background(Color.white.opacity(0.7), in: Capsule())
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    /// 图标气泡
    private func iconBubble(_ id: String, size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.72))
                .frame(width: size + 12, height: size + 12)
            IslandIconView(iconID: id, size: size, tint: palette.accentColor)
        }
    }
}

// MARK: - 灵动岛实时活动零件（紧凑态 / 展开态）

/// 紧凑态文本：固定宽度，日期等短文本不会把灵动岛胶囊撑成很长的黑条。
/// 实时活动中时钟 / 含时间的日期交给 `IslandSystemClockText`：按组件设置显示
/// （「时:分」不带秒，「时:分:秒」才到秒），iOS 18+ 由系统持续刷新、挂后台也不停。
struct IslandCompactText: View {
    let spec: IslandComponent
    let date: Date
    /// 是否处于实时活动 / 桌面小组件（系统托管环境）
    var live: Bool = false

    /// 紧凑态静态文本固定宽度：约等于「12/31」「16:25」的自然宽度
    static let fixedWidth: CGFloat = 44
    /// 紧凑态带秒文本宽度：放得下「16:25:33」这样的 8 个字符
    static let tickingWidth: CGFloat = 58

    /// 是否需要使用系统托管的时钟文本：时钟组件，以及带时间的日期格式
    private var usesLiveClock: Bool {
        if spec.kind == .clock { return true }
        guard spec.kind == .date else { return false }
        return spec.dateFormat == .timeHM || spec.dateFormat == .timeHMS || spec.dateFormat == .monthDayTime
    }

    /// 当前是否显示秒（只有设置成「时:分:秒」时才需要更宽的固定宽度）
    private var rendersSeconds: Bool {
        usesLiveClock && spec.dateFormat == .timeHMS
    }

    var body: some View {
        Group {
            if live && usesLiveClock {
                // 按设置显示：时:分 不出秒，时:分:秒 才到秒；实时活动里由系统持续刷新
                IslandSystemClockText(showsSeconds: spec.dateFormat == .timeHMS)
            } else {
                Text(spec.compactTrailingText(at: date))
                    // 系统允许实时活动在「数据更新时」播放不超过 2 秒的过渡动画：
                    // 数值变化时用数字滚动过渡，是灵动岛里少数能真正跑起来的动效
                    .contentTransition(.numericText(countsDown: false))
                    .animation(.snappy(duration: 0.45), value: spec.compactTrailingText(at: date))
            }
        }
        .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
        .foregroundStyle(spec.palette.accentColor)
        .lineLimit(1)
        .minimumScaleFactor(rendersSeconds ? 0.72 : 0.6)
        .frame(width: rendersSeconds ? Self.tickingWidth : Self.fixedWidth, alignment: .center)
    }
}

/// 紧凑态图标：尺寸跟随环境中的「灵动岛图标大小」设置
struct IslandCompactIcon: View {
    let spec: IslandComponent
    /// true 时显示副图标（双图标组件的右侧图标）
    var usesTrailingIcon: Bool = false
    /// 显式指定尺寸（例如最小态固定 15pt）；nil 时取环境设置
    var sizeOverride: CGFloat? = nil

    @Environment(\.islandIconSize) private var iconSize

    var body: some View {
        IslandIconView(
            iconID: usesTrailingIcon ? spec.trailingIcon : spec.leadingIcon,
            size: sizeOverride ?? iconSize,
            tint: spec.palette.accentColor
        )
    }
}

/// 紧凑态左侧：默认显示组件图标；「图标在右」布局时显示文字信息
struct IslandCompactLeading: View {
    let spec: IslandComponent
    let date: Date
    /// 是否使用系统托管文本（实时活动中为 true）
    var live: Bool = false

    @ViewBuilder
    var body: some View {
        if spec.isIconTrailing {
            IslandCompactText(spec: spec, date: date, live: live)
        } else {
            IslandCompactIcon(spec: spec)
        }
    }
}

/// 紧凑态右侧：默认显示简短文本；「图标在右」布局时显示图标
struct IslandCompactTrailing: View {
    let spec: IslandComponent
    let date: Date
    /// 是否使用系统托管文本（实时活动中为 true）
    var live: Bool = false

    @ViewBuilder
    var body: some View {
        if spec.isIconTrailing {
            IslandCompactIcon(spec: spec)
        } else if spec.kind == .icons {
            IslandCompactIcon(spec: spec, usesTrailingIcon: true)
        } else {
            IslandCompactText(spec: spec, date: date, live: live)
        }
    }
}

/// 展开态左侧：图标 + 组件名 + 农历/节气摘要
struct IslandExpandedLeading: View {
    let spec: IslandComponent
    let date: Date

    /// 图标大小设置（默认 18pt → 图标 21pt、圆底 34pt）
    @Environment(\.islandIconSize) private var iconSize

    var body: some View {
        let info = spec.renderInfo(at: date)
        return HStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(spec.palette.accentColor.opacity(0.22))
                    .frame(width: iconSize + 16, height: iconSize + 16)
                IslandIconView(iconID: spec.leadingIcon, size: iconSize + 3, tint: spec.palette.accentColor)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(spec.name.isEmpty ? spec.kind.title : spec.name)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(islandExpandedSubtitle(spec: spec, info: info))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.64))
                    .lineLimit(1)
            }
        }
    }
}

/// 展开态图标块副标题：节日角标 / 日期与农历
private func islandExpandedSubtitle(spec: IslandComponent, info: IslandRenderInfo) -> String {
    if let badge = info.badge {
        return "\(info.lunarText) · \(badge)"
    }
    return "\(info.monthDayText) \(info.weekdayShort) · \(info.lunarText)"
}

/// 展开态右侧：核心数值（日历显示大号日，双图标显示右侧图标，其它显示简短值）
struct IslandExpandedTrailing: View {
    let spec: IslandComponent
    let date: Date
    /// 是否使用系统托管文本（实时活动中为 true）
    var live: Bool = false
    /// 对齐方式：默认靠右；「图标在右」布局时放到左侧区域，使用 .leading
    var alignment: HorizontalAlignment = .trailing

    @Environment(\.islandIconSize) private var iconSize

    var body: some View {
        let info = spec.renderInfo(at: date)
        return VStack(alignment: alignment, spacing: 2) {
            if spec.kind == .calendar {
                Text(info.dayNumber)
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundStyle(spec.palette.accentColor)
                    .lineLimit(1)
                Text(info.weekdayShort)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.64))
            } else if spec.kind == .icons {
                IslandIconView(iconID: spec.trailingIcon, size: iconSize + 4, tint: spec.palette.accentColor)
            } else {
                IslandPrimaryTextView(
                    spec: spec,
                    date: date,
                    live: live,
                    fallbackToMonthDay: true,
                    font: .system(size: 16, weight: .bold, design: .rounded),
                    color: spec.palette.accentColor,
                    lineLimit: 1,
                    minimumScaleFactor: 0.6
                )
                if spec.kind == .date {
                    Text(info.weekdayShort)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.64))
                        .lineLimit(1)
                } else if spec.kind == .clock {
                    // 时钟的副标题用星期，农历留给图标块，避免两处重复
                    Text(info.weekdayShort)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.64))
                        .lineLimit(1)
                } else {
                    Text(info.lunarText)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.64))
                        .lineLimit(1)
                }
            }
        }
    }
}

/// 展开态右侧图标块（「图标在右」布局）：组件名 + 图标，整体右对齐
struct IslandExpandedReversedTrailing: View {
    let spec: IslandComponent
    let date: Date

    @Environment(\.islandIconSize) private var iconSize

    var body: some View {
        let info = spec.renderInfo(at: date)
        HStack(spacing: 6) {
            VStack(alignment: .trailing, spacing: 1) {
                Text(spec.name.isEmpty ? spec.kind.title : spec.name)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(reversedSubtitle(info: info))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.64))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .layoutPriority(1)
            ZStack {
                Circle()
                    .fill(spec.palette.accentColor.opacity(0.22))
                    .frame(width: iconSize + 14, height: iconSize + 14)
                IslandIconView(iconID: spec.leadingIcon, size: iconSize + 2, tint: spec.palette.accentColor)
            }
        }
    }

    /// 反向布局图标块的副标题：优先给最短的等价文案，避免在窄区域里被截断
    private func reversedSubtitle(info: IslandRenderInfo) -> String {
        switch spec.kind {
        case .clock:
            // 日期已由底部区域展示，这里只放月日
            return info.monthDayText
        case .date:
            return info.weekdayShort
        case .countdown:
            return info.lunarText
        case .icons, .text:
            let sub = info.secondary.trimmingCharacters(in: .whitespacesAndNewlines)
            return sub.isEmpty ? info.lunarText : sub
        case .calendar:
            return info.lunarText
        }
    }
}

/// 展开态左侧区域：按组件布局自动分发（默认图标 + 名称；「图标在右」时显示数值信息）
struct IslandExpandedLeadingSlot: View {
    let spec: IslandComponent
    let date: Date
    /// 是否使用系统托管文本（实时活动中为 true）
    var live: Bool = false

    var body: some View {
        Group {
            if spec.isIconTrailing {
                IslandExpandedTrailing(spec: spec, date: date, live: live, alignment: .leading)
            } else {
                IslandExpandedLeading(spec: spec, date: date)
            }
        }
        // 展开态卡片上内容贴边会被系统圆角裁到，统一往内收一点
        .padding(.leading, 8)
    }
}

/// 展开态右侧区域：按组件布局自动分发（默认数值信息；「图标在右」时显示组件名 + 图标）
struct IslandExpandedTrailingSlot: View {
    let spec: IslandComponent
    let date: Date
    /// 是否使用系统托管文本（实时活动中为 true）
    var live: Bool = false

    var body: some View {
        Group {
            if spec.isIconTrailing {
                IslandExpandedReversedTrailing(spec: spec, date: date)
            } else {
                IslandExpandedTrailing(spec: spec, date: date, live: live)
            }
        }
        // 展开态卡片上内容贴边会被系统圆角裁到，统一往内收一点
        .padding(.trailing, 8)
    }
}

/// 展开态底部：说明文案 + 节日/节气角标
struct IslandExpandedBottom: View {
    let spec: IslandComponent
    let date: Date

    var body: some View {
        let info = spec.renderInfo(at: date)
        return HStack(spacing: 8) {
            Text(bottomLine(info: info))
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            if let badge = info.badge {
                Text(badge)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(spec.palette.accentColor, in: Capsule())
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 6)
    }

    private func bottomLine(info: IslandRenderInfo) -> String {
        switch spec.kind {
        case .icons:
            let base = info.primary
            return info.secondary.isEmpty ? base : (base + " · " + info.secondary)
        case .text:
            return info.secondary
        case .date:
            return info.secondary
        case .calendar:
            return "\(info.ganZhiZodiac) · \(info.weekdayFull)"
        case .countdown:
            return info.secondary
        case .clock:
            return info.secondary
        }
    }
}
