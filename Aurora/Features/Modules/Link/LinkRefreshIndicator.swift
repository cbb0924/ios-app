import SwiftUI

/// 外链内置浏览器的下拉刷新指示器（磨砂玻璃胶囊）。
///
/// 贴在网页顶部安全区下方：把网页滑到最顶部后继续往下拉时，胶囊从上方滑入，
/// 圆环进度与箭头旋转跟随拉动距离；拉过阈值后提示「松开刷新」并闭合圆环，
/// 松手即刷新网页；刷新过程中显示转圈与「正在刷新…」，完成后自动收起。
struct LinkRefreshIndicator: View {

    /// 下拉进度（0...1，1 表示已达到触发阈值）
    let progress: CGFloat
    /// 是否正在刷新
    let isRefreshing: Bool

    @Environment(\.auroraTheme) private var theme

    /// 是否已拉过阈值、等待松手
    private var ready: Bool {
        progress >= 1 && !isRefreshing
    }

    var body: some View {
        Group {
            if isRefreshing || progress > 0 {
                pill
                    // 下拉阶段从上方滑入，拖动距离越大越完整露出；刷新阶段停在原位
                    .offset(y: isRefreshing ? 0 : -44 * (1 - progress))
                    .opacity(isRefreshing ? 1 : min(1, progress / 0.3))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: isRefreshing)
        .allowsHitTesting(false)
    }

    // MARK: - 胶囊

    private var pill: some View {
        HStack(spacing: 8) {
            indicator
            Text(title)
                .font(theme.font(.footnote, weight: .semibold))
                .foregroundStyle(ready ? theme.accent : theme.textPrimary)
                .lineLimit(1)
        }
        .padding(.leading, 11)
        .padding(.trailing, 15)
        .frame(height: 38)
        .background(.regularMaterial, in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.white.opacity(0.55), lineWidth: 0.8)
        )
        .shadow(color: Color.black.opacity(0.16), radius: 14, x: 0, y: 6)
    }

    private var title: String {
        if isRefreshing { return "正在刷新…" }
        return ready ? "松开刷新" : "下拉刷新"
    }

    // MARK: - 进度圆环 / 转圈

    @ViewBuilder
    private var indicator: some View {
        if isRefreshing {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(theme.accent)
                .scaleEffect(0.78)
                .frame(width: 22, height: 22)
        } else {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.12), lineWidth: 2)
                Circle()
                    .trim(from: 0, to: min(progress, 1))
                    .stroke(theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "arrow.down")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(theme.accent)
                    // 下拉时箭头随进度旋转，拉过阈值后指向正上方
                    .rotationEffect(.degrees(progress * 180))
            }
            .frame(width: 22, height: 22)
        }
    }
}
