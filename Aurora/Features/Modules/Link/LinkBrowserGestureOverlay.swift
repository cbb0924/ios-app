import SwiftUI

/// 外链内置浏览器的边缘「返回上一级」手势层。
///
/// 只在屏幕左右边缘的窄条内识别向内拖动，中间区域完全留给网页自己滚动 / 点击：
/// - 左边缘向右滑（松手且越过阈值）：网页后退上一级
/// - 右边缘向左滑（松手且越过阈值）：同样后退上一级（已去掉前进手势）
///
/// 拖动过程中在贴着手指 y 坐标的那一侧弹出磨砂玻璃胶囊把手：胶囊从屏幕边缘滑出，
/// 内部圆环的进度随拖动距离填充，越过阈值时圆环闭合、变成就绪态并给出轻触觉；
/// 松手后才执行后退，未达阈值只回弹不执行。网页没有上一页时把手显示为灰色不可用态。
struct LinkBrowserGestureOverlay: View {

    /// 当前网页是否可以后退（决定把手是否显示为可用状态）
    let canGoBack: Bool
    /// 后退上一级
    let onBack: () -> Void

    @Environment(\.auroraTheme) private var theme

    /// 手势坐标空间名称（由 `LinkBrowserView` 的容器绑定）
    static let coordinateSpaceName = "link-browser-gesture-space"

    /// 边缘热区厚度：只占屏幕边缘向内这一小条，避免影响网页中部滑动
    private let zoneThickness: CGFloat = 22
    /// 松手触发动作所需的拖动距离
    private let triggerDistance: CGFloat = 68
    /// 把手胶囊尺寸
    private let handleSize = CGSize(width: 46, height: 118)

    /// 当前正在进行的边缘手势（nil 表示没有）
    @State private var activeEdge: Edge?
    /// 拖动进度（0...1，到达 1 即达到触发阈值）
    @State private var progress: CGFloat = 0
    /// 手指当前 y 坐标（用于把手纵向跟随手指）
    @State private var fingerY: CGFloat = 0
    /// 是否已经越过阈值（用来只触发一次触觉）
    @State private var didCrossThreshold = false

    private enum Edge: Equatable {
        case leading, trailing
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                // 左右两个边缘热区：只覆盖边缘窄条，中部触摸直接穿透给下面的 WebView
                sideZone(.leading, size: proxy.size)
                sideZone(.trailing, size: proxy.size)

                // 拖动指示把手（不接收触摸）
                indicator(in: proxy.size)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    // MARK: - 边缘热区

    private func sideZone(_ edge: Edge, size: CGSize) -> some View {
        Color.clear
            .frame(width: zoneThickness, height: size.height)
            .contentShape(Rectangle())
            .gesture(dragGesture(edge))
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity,
                alignment: edge == .leading ? .leading : .trailing
            )
    }

    // MARK: - 拖动处理

    private func dragGesture(_ edge: Edge) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named(Self.coordinateSpaceName))
            .onChanged { value in
                let dx = value.translation.width
                let dy = value.translation.height
                // 朝屏幕内侧的位移（左边缘向右为正，右边缘向左为正）
                let inward = edge == .leading ? dx : -dx

                // 方向不对（例如贴着边缘上下滚动网页）：不显示把手、不记录进度
                guard inward > 0, inward >= abs(dy) * 0.8 else {
                    if activeEdge == edge {
                        activeEdge = nil
                        progress = 0
                        didCrossThreshold = false
                    }
                    return
                }

                // 拖动为直接跟手操作，不做隐式动画，避免把手滞后于手指
                let clamped = min(inward / triggerDistance, 1)
                activeEdge = edge
                progress = clamped
                fingerY = value.location.y

                if clamped >= 1, !didCrossThreshold {
                    didCrossThreshold = true
                    if canGoBack { Haptics.impact(.light) }
                } else if clamped < 1, didCrossThreshold {
                    didCrossThreshold = false
                }
            }
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                let inward = edge == .leading ? dx : -dx
                let triggered = inward >= triggerDistance
                    && inward >= abs(dy) * 0.8
                    && activeEdge == edge
                    && canGoBack

                didCrossThreshold = false
                dismissHandle(for: edge)
                guard triggered else { return }
                Haptics.impact(.medium)
                onBack()
            }
    }

    /// 松手后让把手按弹簧滑出屏幕，动画结束后再清掉状态
    private func dismissHandle(for edge: Edge) {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            progress = 0
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 380_000_000)
            if activeEdge == edge, progress == 0 {
                activeEdge = nil
            }
        }
    }

    // MARK: - 指示把手

    @ViewBuilder
    private func indicator(in size: CGSize) -> some View {
        if let edge = activeEdge, progress > 0 {
            handle(edge: edge, in: size)
                .allowsHitTesting(false)
        }
    }

    /// 贴边弹出的磨砂玻璃胶囊：圆环进度 + 返回箭头，中心 y 跟随手指
    private func handle(edge: Edge, in size: CGSize) -> some View {
        let ready = progress >= 1 && canGoBack
        let width = handleSize.width
        let height = handleSize.height
        let inset: CGFloat = 10
        // 胶囊从屏幕外侧滑入，最终停在距离边缘 inset 的位置
        let startCenter: CGFloat = -width / 2 - 6
        let endCenter: CGFloat = inset + width / 2
        let leadingCenter = startCenter + (endCenter - startCenter) * progress
        let centerX = edge == .leading ? leadingCenter : size.width - leadingCenter
        let margin: CGFloat = 18
        let minY = height / 2 + margin
        let maxY = max(minY, size.height - height / 2 - margin)
        let centerY = min(max(fingerY, minY), maxY)

        return ZStack {
            // 玻璃胶囊底
            Capsule(style: .continuous)
                .fill(.regularMaterial)
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.55), lineWidth: 0.8)
                )
                .shadow(color: Color.black.opacity(0.18), radius: 16, x: 0, y: 8)

            // 圆形进度环 + 返回箭头
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.1), lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(ringColor(ready: ready), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Circle()
                    .fill(circleStyle)
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(.white)
            }
            .frame(width: 34, height: 34)
        }
        .frame(width: width, height: height)
        .scaleEffect(ready ? 1.05 : 1)
        .opacity(min(1, progress / 0.22))
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: ready)
        .position(x: centerX, y: centerY)
    }

    /// 圆环颜色：可用时为主题色，不可用（没有上一页）时为灰色
    private func ringColor(ready: Bool) -> Color {
        guard canGoBack else { return Color.primary.opacity(0.3) }
        return ready ? theme.accent : theme.accent.opacity(0.85)
    }

    /// 内圆填充：可用时为主题渐变，不可用时为灰色
    private var circleStyle: AnyShapeStyle {
        guard canGoBack else { return AnyShapeStyle(Color.primary.opacity(0.35)) }
        return AnyShapeStyle(theme.gradient)
    }
}
