import SwiftUI

// MARK: - 灵动岛动效风格

/// 灵动岛胶囊留白区域的动效风格。
///
/// 紧凑态灵动岛的胶囊总长度由系统固定（左右两端各约 52pt + 中间传感器区），
/// 文字长短无法改变胶囊长度，因此只能在两端的留白处叠加轻量动效，
/// 让没有内容的黑色区域不再空荡。每个组件可单独选择风格。
enum IslandAnimationStyle: String, Codable, CaseIterable, Identifiable {
    /// 不播放动效
    case none
    /// 呼吸：光晕缓慢明暗，内容轻微起伏
    case breathe
    /// 涟漪：光环从中心向外扩散
    case ripple
    /// 漂浮：内容上下浮动，光斑横向漂移
    case float
    /// 流光：柔光斜向扫过留白区域
    case shimmer
    /// 极光：渐变色光缓慢旋转
    case aurora

    var id: String { rawValue }

    /// 选项标题
    var title: String {
        switch self {
        case .none: return "无动效"
        case .breathe: return "呼吸"
        case .ripple: return "涟漪"
        case .float: return "漂浮"
        case .shimmer: return "流光"
        case .aurora: return "极光"
        }
    }

    /// 选项说明
    var detail: String {
        switch self {
        case .none: return "保持静态，不播放任何动效"
        case .breathe: return "光晕缓慢明暗，图标轻微呼吸"
        case .ripple: return "两圈光环从中心向外扩散"
        case .float: return "图标上下浮动，光斑左右漂移"
        case .shimmer: return "一道柔光斜向扫过留白区域"
        case .aurora: return "渐变色光缓慢旋转"
        }
    }

    /// 选项图标（SF Symbol）
    var symbol: String {
        switch self {
        case .none: return "slash.circle"
        case .breathe: return "wind"
        case .ripple: return "dot.radiowaves.left.and.right"
        case .float: return "arrow.up.and.down"
        case .shimmer: return "sparkles"
        case .aurora: return "circle.hexagongrid.fill"
        }
    }

    /// 动画一个完整周期的时长（秒）
    var period: Double {
        switch self {
        case .none: return 1
        case .breathe: return 2.8
        case .ripple: return 2.4
        case .float: return 3.2
        case .shimmer: return 2.6
        case .aurora: return 7.0
        }
    }
}

// MARK: - 动效容器

/// 把一段紧凑态内容包进「留白动效」里。
///
/// - 动效由 `TimelineView(.animation)` 按系统时间推进，不需要 App 每秒唤醒；
/// - 开启「减弱动态效果」时自动退回静态内容，符合无障碍要求；
/// - 尺寸固定为 46×34pt，正好落在灵动岛紧凑态单侧区域（约 52×36pt）内，不会撑大胶囊。
struct IslandAnimatedSlot<Content: View>: View {
    /// 动效风格
    let style: IslandAnimationStyle
    /// 强调色（取组件配色的主色）
    let accent: Color
    /// 被包裹的内容
    @ViewBuilder var content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if style == .none || reduceMotion {
            content()
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { context in
                let phase = Self.phase(at: context.date, period: style.period)
                ZStack {
                    decoration(phase: phase)
                    content()
                        .scaleEffect(contentScale(phase: phase))
                        .offset(y: contentOffset(phase: phase))
                        .rotationEffect(.degrees(contentRotation(phase: phase)))
                }
                .frame(width: 46, height: 34)
            }
        }
    }

    /// 当前时间落在周期内的进度（0..<1）
    private static func phase(at date: Date, period: Double) -> Double {
        let t = date.timeIntervalSinceReferenceDate
        let v = (t / max(period, 0.1)).truncatingRemainder(dividingBy: 1)
        return v < 0 ? v + 1 : v
    }

    // MARK: - 背景动效

    @ViewBuilder
    private func decoration(phase p: Double) -> some View {
        switch style {
        case .none:
            EmptyView()
        case .breathe:
            breatheDecoration(p)
        case .ripple:
            rippleDecoration(p)
        case .float:
            floatDecoration(p)
        case .shimmer:
            shimmerDecoration(p)
        case .aurora:
            auroraDecoration(p)
        }
    }

    /// 呼吸：两层椭圆光晕明暗起伏
    @ViewBuilder
    private func breatheDecoration(_ p: Double) -> some View {
        let s = 0.5 + 0.5 * sin(p * 2 * .pi)
        ZStack {
            Ellipse()
                .fill(accent.opacity(0.10 + 0.14 * s))
                .frame(width: 36, height: 28)
                .scaleEffect(0.82 + 0.24 * s)
            Ellipse()
                .stroke(accent.opacity(0.14 + 0.20 * s), lineWidth: 1)
                .frame(width: 34, height: 28)
                .scaleEffect(0.86 + 0.18 * s)
        }
    }

    /// 涟漪：两圈错开相位的椭圆光环向外扩散并淡出
    @ViewBuilder
    private func rippleDecoration(_ p: Double) -> some View {
        ZStack {
            ForEach(0..<2, id: \.self) { index in
                let q = (p + Double(index) / 2.0).truncatingRemainder(dividingBy: 1)
                Ellipse()
                    .stroke(accent.opacity((1 - q) * 0.55), lineWidth: 1.2)
                    .frame(width: 28, height: 24)
                    .scaleEffect(0.6 + 0.85 * q)
            }
        }
    }

    /// 漂浮：一团柔光在留白处左右漂移
    @ViewBuilder
    private func floatDecoration(_ p: Double) -> some View {
        let drift = sin(p * 2 * .pi)
        Ellipse()
            .fill(
                RadialGradient(
                    colors: [accent.opacity(0.30), accent.opacity(0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: 17
                )
            )
            .frame(width: 34, height: 28)
            .offset(x: drift * 7)
    }

    /// 流光：一道柔光斜向扫过留白区域
    @ViewBuilder
    private func shimmerDecoration(_ p: Double) -> some View {
        // 前 70% 的时间用来扫过，剩余时间留白停顿，节奏更自然
        let sweep = min(max(p / 0.7, 0), 1)
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [accent.opacity(0), accent.opacity(0.55), accent.opacity(0)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(width: 16, height: 44)
            .rotationEffect(.degrees(18))
            .offset(x: -26 + 52 * sweep)
            .opacity(sin(Double.pi * sweep))
            .frame(width: 46, height: 34)
            .clipped()
    }

    /// 极光：渐变色光缓慢旋转
    @ViewBuilder
    private func auroraDecoration(_ p: Double) -> some View {
        Ellipse()
            .fill(
                AngularGradient(
                    colors: [
                        accent.opacity(0.0),
                        accent.opacity(0.50),
                        accent.opacity(0.0),
                        accent.opacity(0.34),
                        accent.opacity(0.0)
                    ],
                    center: .center
                )
            )
            .frame(width: 36, height: 30)
            .rotationEffect(.degrees(p * 360))
    }

    // MARK: - 内容随动

    /// 内容缩放：仅呼吸风格轻微起伏
    private func contentScale(phase p: Double) -> CGFloat {
        guard style == .breathe else { return 1 }
        let s = 0.5 + 0.5 * sin(p * 2 * .pi)
        return 1 + 0.05 * CGFloat(s)
    }

    /// 内容纵向偏移：仅漂浮风格上下浮动
    private func contentOffset(phase p: Double) -> CGFloat {
        guard style == .float else { return 0 }
        return sin(p * 2 * .pi) * 1.6
    }

    /// 内容倾斜：仅漂浮风格轻微摆动
    private func contentRotation(phase p: Double) -> Double {
        guard style == .float else { return 0 }
        return sin(p * 2 * .pi + .pi / 2) * 3
    }
}
