import ActivityKit
import SwiftUI
import WidgetKit

/// 灵动岛 / 锁屏实时活动。
///
/// 主 App 通过 `ActivityKit` 发起活动，本扩展负责渲染：
/// - 灵动岛展开态（左右区域 + 底部进度条）
/// - 灵动岛紧凑态与最小态
/// - 锁屏 / 通知中心横幅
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
                        Text(context.state.valueText)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(accentColor(for: context.attributes))
                            .monospacedDigit()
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
                        progressBar(progress: context.state.progress, attributes: context.attributes)
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(accentColor(for: context.attributes))
            } compactTrailing: {
                Text(context.state.valueText)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(accentColor(for: context.attributes))
                    .monospacedDigit()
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

    // MARK: - 展开态进度条

    private func progressBar(progress: Double, attributes: AuroraActivityAttributes) -> some View {
        let clamped = min(max(progress, 0), 1)
        let colors = [accentColor(for: attributes), secondaryColor(for: attributes)]
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.16))
                Capsule()
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(6, proxy.size.width * CGFloat(clamped)))
            }
        }
        .frame(height: 6)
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
                            .frame(width: max(6, proxy.size.width * CGFloat(min(max(context.state.progress, 0), 1))))
                    }
                }
                .frame(height: 5)
                .padding(.top, 2)
            }
            VStack(alignment: .trailing, spacing: 1) {
                Text(context.state.valueText)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
                    .monospacedDigit()
                Text(context.state.unit)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(16)
    }
}
