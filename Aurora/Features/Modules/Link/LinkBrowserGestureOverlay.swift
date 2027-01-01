import SwiftUI

/// 外链内置浏览器的边缘手势层。
///
/// 只在屏幕边缘的窄条内识别拖动，中间区域完全留给网页自己滚动 / 点击，
/// 不会影响网页内置的滑动操作：
/// - 左边缘向右滑（松手且越过阈值）：后退
/// - 右边缘向左滑（松手且越过阈值）：前进
/// - 顶部边缘向下拉（松手且越过阈值）：刷新
///
/// 拖动过程中在对应边缘、跟随手指当前 y 坐标（顶部刷新跟随 x 坐标）显示半透明把柄，
/// 越过阈值时把柄变为主题色并给出轻触觉；松手后才真正执行动作，未达阈值只回弹不执行。
struct LinkBrowserGestureOverlay: View {

    /// 后退（左边缘右滑）
    let onBack: () -> Void
    /// 前进（右边缘左滑）
    let onForward: () -> Void
    /// 刷新（顶部边缘下拉）
    let onRefresh: () -> Void

    @Environment(\.auroraTheme) private var theme

    /// 手势坐标空间名称（由 `LinkBrowserView` 的容器绑定）
    static let coordinateSpaceName = "link-browser-gesture-space"

    /// 边缘热区厚度：只占屏幕边缘向内这一小条，避免影响网页中部滑动
    private let zoneThickness: CGFloat = 20
    /// 松手触发动作所需的拖动距离
    private let triggerDistance: CGFloat = 72

    /// 当前正在进行的边缘手势（nil 表示没有）
    @State private var activeMode: EdgeMode?
    /// 拖动进度（0...1，到达 1 即达到触发阈值）
    @State private var progress: CGFloat = 0
    /// 手指当前位置（用于把柄跟随 y / x 坐标）
    @State private var fingerLocation: CGPoint = .zero
    /// 是否已经越过阈值（用来只触发一次触觉）
    @State private var didCrossThreshold = false

    private enum EdgeMode: Equatable {
        case back, forward, refresh
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                // 三个边缘热区：只覆盖边缘窄条，中部触摸直接穿透给下面的 WebView
                sideZone(.back, size: proxy.size, alignment: .leading)
                sideZone(.forward, size: proxy.size, alignment: .trailing)
                topZone(size: proxy.size)

                // 拖动指示把柄（不接收触摸）
                indicator(in: proxy.size)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    // MARK: - 边缘热区

    /// 左右两侧的竖向热区
    private func sideZone(_ mode: EdgeMode, size: CGSize, alignment: Alignment) -> some View {
        Color.clear
            .frame(width: zoneThickness, height: size.height)
            .contentShape(Rectangle())
            .gesture(dragGesture(mode))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }

    /// 顶部横向热区（下拉刷新）
    private func topZone(size: CGSize) -> some View {
        Color.clear
            .frame(width: size.width, height: zoneThickness)
            .contentShape(Rectangle())
            .gesture(dragGesture(.refresh))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - 拖动处理

    private func dragGesture(_ mode: EdgeMode) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named(Self.coordinateSpaceName))
            .onChanged { value in
                let dx = value.translation.width
                let dy = value.translation.height
                let distance: CGFloat
                let isDirectionValid: Bool

                switch mode {
                case .back:
                    isDirectionValid = dx > 0 && dx >= abs(dy) * 0.8
                    distance = dx
                case .forward:
                    isDirectionValid = dx < 0 && -dx >= abs(dy) * 0.8
                    distance = -dx
                case .refresh:
                    isDirectionValid = dy > 0 && dy >= abs(dx) * 0.8
                    distance = dy
                }

                // 方向不对（例如贴着边缘上下滚动网页）：不显示指示、不记录进度
                guard isDirectionValid else {
                    if activeMode == mode {
                        activeMode = nil
                        progress = 0
                        didCrossThreshold = false
                    }
                    return
                }

                let clamped = min(max(distance / triggerDistance, 0), 1)
                withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.82)) {
                    activeMode = mode
                    progress = clamped
                    fingerLocation = value.location
                }

                if clamped >= 1, !didCrossThreshold {
                    didCrossThreshold = true
                    Haptics.impact(.light)
                } else if clamped < 1, didCrossThreshold {
                    didCrossThreshold = false
                }
            }
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                let triggered: Bool
                switch mode {
                case .back:
                    triggered = dx >= triggerDistance && dx >= abs(dy) * 0.8
                case .forward:
                    triggered = -dx >= triggerDistance && -dx >= abs(dy) * 0.8
                case .refresh:
                    triggered = dy >= triggerDistance && dy >= abs(dx) * 0.8
                }

                let shouldTrigger = triggered && activeMode == mode
                didCrossThreshold = false
                // 松手：把柄先回弹消失，再执行动作
                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                    activeMode = nil
                    progress = 0
                }
                guard shouldTrigger else { return }
                Haptics.impact(.medium)
                switch mode {
                case .back:
                    onBack()
                case .forward:
                    onForward()
                case .refresh:
                    onRefresh()
                }
            }
    }

    // MARK: - 指示把柄

    @ViewBuilder
    private func indicator(in size: CGSize) -> some View {
        if let mode = activeMode, progress > 0 {
            let ready = progress >= 1
            switch mode {
            case .back:
                sideHandle(symbol: "chevron.right", edge: .leading, size: size, ready: ready)
            case .forward:
                sideHandle(symbol: "chevron.left", edge: .trailing, size: size, ready: ready)
            case .refresh:
                topHandle(size: size, ready: ready)
            }
        }
    }

    /// 左右把柄：贴边露出，中心 y 跟随手指当前 y 坐标
    private func sideHandle(
        symbol: String,
        edge: HorizontalEdge,
        size: CGSize,
        ready: Bool
    ) -> some View {
        let width: CGFloat = 30
        let height: CGFloat = 96
        let corner: CGFloat = 26
        let reveal = width * progress
        let margin: CGFloat = 16
        let minY = height / 2 + margin
        let maxY = max(minY, size.height - height / 2 - margin)
        let centerY = min(max(fingerLocation.y, minY), maxY)

        let radii: RectangleCornerRadii = edge == .leading
            ? RectangleCornerRadii(topLeading: 0, bottomLeading: 0, bottomTrailing: corner, topTrailing: corner)
            : RectangleCornerRadii(topLeading: corner, bottomLeading: corner, bottomTrailing: 0, topTrailing: 0)
        let centerX: CGFloat = edge == .leading ? reveal - width / 2 : size.width - reveal + width / 2

        return UnevenRoundedRectangle(cornerRadii: radii, style: .continuous)
            .fill(ready ? AnyShapeStyle(theme.accent) : AnyShapeStyle(Color.black.opacity(0.62)))
            .frame(width: width, height: height)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .scaleEffect(ready ? 1.08 : 0.9)
                    .animation(.spring(response: 0.24, dampingFraction: 0.7), value: ready)
            }
            .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
            .position(x: centerX, y: centerY)
            .allowsHitTesting(false)
    }

    /// 顶部把柄：贴顶露出，中心 x 跟随手指当前 x 坐标
    private func topHandle(size: CGSize, ready: Bool) -> some View {
        let width: CGFloat = 104
        let height: CGFloat = 30
        let corner: CGFloat = 24
        let reveal = height * progress
        let margin: CGFloat = 16
        let minX = width / 2 + margin
        let maxX = max(minX, size.width - width / 2 - margin)
        let centerX = min(max(fingerLocation.x, minX), maxX)
        let centerY = reveal - height / 2

        let radii = RectangleCornerRadii(
            topLeading: 0,
            bottomLeading: corner,
            bottomTrailing: corner,
            topTrailing: 0
        )

        return UnevenRoundedRectangle(cornerRadii: radii, style: .continuous)
            .fill(ready ? AnyShapeStyle(theme.accent) : AnyShapeStyle(Color.black.opacity(0.62)))
            .frame(width: width, height: height)
            .overlay {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .rotationEffect(.degrees(progress * 180))
                    .scaleEffect(ready ? 1.08 : 0.92)
                    .animation(.spring(response: 0.24, dampingFraction: 0.7), value: ready)
            }
            .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
            .position(x: centerX, y: centerY)
            .allowsHitTesting(false)
    }
}
