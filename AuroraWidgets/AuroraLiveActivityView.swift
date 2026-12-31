import ActivityKit
import SwiftUI
import WidgetKit

/// 灵动岛 / 锁屏实时活动。
///
/// 主 App 通过 `ActivityKit` 发起活动，本扩展负责渲染：
/// - 灵动岛展开态（左右区域 + 底部进度条）
/// - 灵动岛紧凑态与最小态
/// - 锁屏 / 通知中心横幅
///
/// 计时类内容（例如专注番茄钟）由 App 传入倒计时起止时间，视图改用系统托管的
/// `Text(timerInterval:countsDown:)` 与 `ProgressView(timerInterval:countsDown:)`：
/// 数字与进度由系统逐秒渲染，**App 退到后台被挂起后仍会继续走**，同时 App 也不再需要每秒更新实时活动。
struct AuroraLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AuroraActivityAttributes.self) { context in
            AuroraLockScreenView(context: context)
                .activityBackgroundTint(Color.black.opacity(0.6))
                .activitySystemActionForegroundColor(Color.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: context.state.symbol)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(accentColor(for: context.attributes))
                        Text(context.attributes.sessionName)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 0) {
                        AuroraCountdownText(
                            state: context.state,
                            size: 17,
                            color: accentColor(for: context.attributes)
                        )
                        Text(context.state.unit)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(context.state.subtitle)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                        AuroraCountdownProgress(
                            state: context.state,
                            accent: accentColor(for: context.attributes),
                            secondary: secondaryColor(for: context.attributes)
                        )
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(accentColor(for: context.attributes))
            } compactTrailing: {
                AuroraCountdownText(
                    state: context.state,
                    size: 13,
                    color: accentColor(for: context.attributes),
                    compact: true
                )
            } minimal: {
                Image(systemName: context.state.symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(accentColor(for: context.attributes))
            }
            .keylineTint(accentColor(for: context.attributes))
            .widgetURL(URL(string: "aurora://module/\(context.attributes.moduleRaw)"))
        }
    }

    // MARK: - 颜色

    private func accentColor(for attributes: AuroraActivityAttributes) -> Color {
        let module = ModuleID(rawValue: attributes.moduleRaw) ?? .focus
        return Color(hex: module.accentHex)
    }

    private func secondaryColor(for attributes: AuroraActivityAttributes) -> Color {
        let module = ModuleID(rawValue: attributes.moduleRaw) ?? .focus
        return Color(hex: module.secondaryHex)
    }
}

/// 锁屏 / 通知中心上的实时活动横幅
struct AuroraLockScreenView: View {
    let context: ActivityViewContext<AuroraActivityAttributes>

    private var module: ModuleID {
        ModuleID(rawValue: context.attributes.moduleRaw) ?? .focus
    }

    private var accent: Color { Color(hex: module.accentHex) }
    private var secondary: Color { Color(hex: module.secondaryHex) }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [accent, secondary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 46, height: 46)
                Image(systemName: context.state.symbol)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Color(hex: module.onAccentHex))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(context.state.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(context.state.subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(1)
                AuroraCountdownProgress(state: context.state, accent: accent, secondary: secondary)
                    .padding(.top, 2)
            }
            VStack(alignment: .trailing, spacing: 1) {
                AuroraCountdownText(state: context.state, size: 20, color: accent)
                Text(context.state.unit)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(16)
    }
}

// MARK: - 系统托管倒计时

/// 倒计时文本：如果活动状态里带有有效的起止时间，就用系统托管的计时文本渲染
/// （`Text(timerInterval:countsDown:)`，由系统逐秒更新，App 挂起后依然继续走）；
/// 否则回退为静态的 `valueText`（例如心率 "72"、已用时 "03:21"）。
///
/// 注意：iOS 27 起竖屏灵动岛紧凑态宽度会随内容弹性伸缩，而 `Text(timerInterval:)`
/// 会"吃满"系统给出的可用宽度，直接把灵动岛撑成一条很长的黑条。因此紧凑态下改用
/// 「隐藏的等宽参考文本 + 覆盖其上的计时文本」：参考文本决定真实宽度，计时文本恰好盖住它，
/// 灵动岛就能保持默认的胶囊长度，同时秒数仍然由系统逐秒跳动。
struct AuroraCountdownText: View {
    let state: AuroraActivityAttributes.ContentState
    let size: CGFloat
    let color: Color
    /// 是否用于灵动岛紧凑态（需要收缩到内容自身宽度）
    var compact: Bool = false

    private var font: Font { .system(size: size, weight: .bold, design: .rounded) }

    var body: some View {
        Group {
            if let start = state.countdownStart, let end = state.countdownEnd, end > start {
                if compact {
                    compactTimer(start: start, end: end)
                } else {
                    timerText(start: start, end: end)
                }
            } else if compact {
                Text(state.valueText)
                    .font(font)
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            } else {
                Text(state.valueText)
                    .font(font)
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
    }

    /// 系统托管的倒计时文本（普通尺寸，交给系统布局）
    private func timerText(start: Date, end: Date) -> some View {
        Text(timerInterval: start...end, countsDown: true)
            .font(font)
            .foregroundStyle(color)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }

    /// 紧凑态计时文本：用隐藏参考文本撑出准确宽度，计时文本作为 overlay 盖在上面
    private func compactTimer(start: Date, end: Date) -> some View {
        // 与运行时格式保持一致：1 小时内显示 MM:SS，超过 1 小时显示 H:MM:SS
        let reference = (end.timeIntervalSince(start) >= 3600) ? "0:00:00" : "00:00"
        return Text(reference)
            .font(font)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .hidden()
            .overlay(
                Text(timerInterval: start...end, countsDown: true)
                    .font(font)
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .lineLimit(1)
            )
            .clipped()
    }
}

/// 进度条：与倒计时类似，有起止时间时使用系统托管的计时进度，否则使用静态进度
struct AuroraCountdownProgress: View {
    let state: AuroraActivityAttributes.ContentState
    let accent: Color
    let secondary: Color

    var body: some View {
        Group {
            if let start = state.countdownStart, let end = state.countdownEnd, end > start {
                ProgressView(timerInterval: start...end, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.linear)
                .tint(accent)
                .frame(maxWidth: .infinity)
            } else {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.16))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [accent, secondary],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(6, proxy.size.width * CGFloat(min(max(state.progress, 0), 1))))
                    }
                }
                .frame(height: 5)
            }
        }
    }
}
