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
                    color: accentColor(for: context.attributes)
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
struct AuroraCountdownText: View {
    let state: AuroraActivityAttributes.ContentState
    let size: CGFloat
    let color: Color

    var body: some View {
        Group {
            if let start = state.countdownStart, let end = state.countdownEnd, end > start {
                Text(timerInterval: start...end, countsDown: true)
                    .font(.system(size: size, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            } else {
                Text(state.valueText)
                    .font(.system(size: size, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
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
