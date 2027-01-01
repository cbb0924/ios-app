import SwiftUI

/// 侧边栏浮层。
///
/// 覆盖在模块所有页面（含导航压栈后的详情页）之上，负责：
/// - 显示可自由拖动的悬浮手柄；松手后自动吸附到最近的左 / 右边缘
/// - 支持"向内滑动 / 轻点"展开侧边栏，面板可左右两侧滑出
/// - 面板展开后支持向右 / 向左拖动收起，点击遮罩收起
/// - 面板内容由各模块通过 `content` 闭包注入（每个模块的侧边栏都不一样）
struct SidebarOverlay<Content: View>: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @StateObject private var controller = SidebarController()

    // 手柄拖动位移
    @State private var dragTranslation: CGSize = .zero
    @State private var isDraggingHandle = false
    // 面板拖动收起位移
    @State private var panelDrag: CGFloat = 0

    let moduleID: ModuleID
    private let content: () -> Content

    init(moduleID: ModuleID, @ViewBuilder content: @escaping () -> Content) {
        self.moduleID = moduleID
        self.content = content
    }

    private var settings: SettingsStore { env.settings }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if settings.sidebarEnabled {
                    if controller.isOpen {
                        dimLayer
                    }
                    panelLayer(size: proxy.size)
                    if !controller.isOpen {
                        handleLayer(size: proxy.size)
                            .transition(.opacity)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .animation(.spring(response: 0.46, dampingFraction: 0.86), value: controller.isOpen)
            .animation(.spring(response: 0.46, dampingFraction: 0.86), value: controller.side)
        }
        .ignoresSafeArea(.keyboard)
        .environmentObject(controller)
        .onChange(of: settings.sidebarEnabled) { _, enabled in
            if !enabled { controller.close() }
        }
        .onChange(of: controller.isOpen) { _, open in
            if open { panelDrag = 0 }
        }
    }

    // MARK: - 遮罩

    private var dimLayer: some View {
        Color.black
            .opacity(env.theme.isDark ? 0.55 : 0.32)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                closePanel()
            }
            .transition(.opacity)
    }

    // MARK: - 面板层

    private func panelLayer(size: CGSize) -> some View {
        let panelWidth = min(326, size.width * 0.84)
        // 面板高度收短一些，上下留出呼吸感，内容仍可滚动
        let panelHeight = min(max(size.height * 0.78, 440), 660)
        let hiddenOffset: CGFloat = controller.side == .left ? -(panelWidth + 70) : (panelWidth + 70)
        let baseOffset: CGFloat = controller.isOpen ? 0 : hiddenOffset
        return HStack(spacing: 0) {
            if controller.side == .right { Spacer(minLength: 0) }
            SidebarPanel(
                moduleID: moduleID,
                onClose: { closePanel() },
                onSettings: {
                    closePanel()
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 220_000_000)
                        env.sidebarSettingsPresented = true
                    }
                },
                onCollapse: { closePanel() },
                onBack: { handleBack() }
            ) {
                content()
            }
            .frame(width: panelWidth, height: panelHeight)
            .offset(x: baseOffset + panelDrag)
            .allowsHitTesting(controller.isOpen)
            .simultaneousGesture(panelDragGesture(panelWidth: panelWidth))
            if controller.side == .left { Spacer(minLength: 0) }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
    }

    /// 面板水平拖动收起手势（允许与内部纵向滚动共存）
    private func panelDragGesture(panelWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                guard controller.isOpen else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                // 纵向滚动占主导时不响应，避免干扰列表滚动
                guard abs(dx) > abs(dy) else { return }
                switch controller.side {
                case .left:
                    panelDrag = dx < 0 ? dx : dx * 0.12
                case .right:
                    panelDrag = dx > 0 ? dx : dx * 0.12
                }
            }
            .onEnded { value in
                guard controller.isOpen else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > abs(dy) else { return }
                let predicted = value.predictedEndTranslation.width - dx
                let closingLeft = controller.side == .left && (dx < -panelWidth * 0.26 || predicted < -panelWidth * 0.5)
                let closingRight = controller.side == .right && (dx > panelWidth * 0.26 || predicted > panelWidth * 0.5)
                if closingLeft || closingRight {
                    closePanel()
                } else {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        panelDrag = 0
                    }
                }
            }
    }

    // MARK: - 手柄层

    private func handleLayer(size: CGSize) -> some View {
        let metrics = handleMetrics(in: size)
        let x = clamp(metrics.baseX + dragTranslation.width, lower: metrics.size / 2 + 2, upper: size.width - metrics.size / 2 - 2)
        let y = clamp(metrics.baseY + dragTranslation.height, lower: metrics.size / 2 + 2, upper: size.height - metrics.size / 2 - 2)
        return SidebarHandleView(
            moduleID: moduleID,
            side: settings.handleSide,
            isDragging: isDraggingHandle,
            size: metrics.size
        )
        .opacity(effectiveHandleOpacity)
        .scaleEffect(isDraggingHandle ? 1.08 : 1)
        .position(x: x, y: y)
        .gesture(handleGesture(size: size))
    }

    /// 手柄实际透明度：拖动时略微提亮，避免透明度调得很低时拖动看不清
    private var effectiveHandleOpacity: Double {
        isDraggingHandle ? min(1, settings.handleOpacity + 0.22) : settings.handleOpacity
    }

    /// 计算手柄停靠在边缘时的基准位置
    private func handleMetrics(in size: CGSize) -> (size: CGFloat, baseX: CGFloat, baseY: CGFloat, travel: CGFloat) {
        let handleSize = CGFloat(settings.handleSize)
        let inset: CGFloat = 6
        let baseX: CGFloat = settings.handleSide == .left
            ? inset + handleSize / 2
            : size.width - inset - handleSize / 2
        let travel = max(1, size.height - handleSize - 16)
        let baseY = 8 + handleSize / 2 + CGFloat(settings.handleY) * travel
        return (handleSize, baseX, baseY, travel)
    }

    /// 手柄手势：拖动跟手；松手吸附最近边缘；朝内滑动或轻点展开面板
    private func handleGesture(size: CGSize) -> some Gesture {
        // 使用全局坐标空间，避免手柄跟随移动时本地坐标系跟着变化，导致位移计算不准、无法吸附到最近一侧
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { value in
                if !isDraggingHandle {
                    isDraggingHandle = true
                    Haptics.impact(.light)
                }
                dragTranslation = value.translation
            }
            .onEnded { value in
                isDraggingHandle = false
                let tx = value.translation.width
                let ty = value.translation.height
                let moved = hypot(tx, ty)
                let currentSide = settings.handleSide
                let metrics = handleMetrics(in: size)
                let upperY = size.height - metrics.size / 2 - 2
                let lowerY = metrics.size / 2 + 2

                // 1) 轻点：展开当前停靠侧的侧边栏
                if moved < 8 {
                    Haptics.impact(.medium)
                    withAnimation(.spring(response: 0.46, dampingFraction: 0.86)) {
                        dragTranslation = .zero
                        controller.open(on: currentSide)
                    }
                    return
                }

                // 2) 先根据松手位置判断是否换边：跨过屏幕中线就吸附到另一侧，
                //    这样从左往右拖手柄时不会被误判成"向内滑动展开侧边栏"
                let minX = metrics.size / 2 + 2
                let maxX = size.width - metrics.size / 2 - 2
                let finalX = clamp(metrics.baseX + tx, lower: minX, upper: maxX)
                let newSide: SidebarSide = finalX < size.width / 2 ? .left : .right
                let clampedY = clamp(metrics.baseY + ty, lower: lowerY, upper: upperY)
                let newFraction = Double(clamp((clampedY - 8 - metrics.size / 2) / metrics.travel, lower: 0, upper: 1))
                if newSide != currentSide {
                    Haptics.impact(.soft)
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) {
                        dragTranslation = .zero
                        settings.handleSide = newSide
                        settings.handleY = newFraction
                    }
                    return
                }

                // 3) 同侧朝屏幕内侧横向滑动超过阈值：左滑 / 右滑唤出侧边栏
                let inward = currentSide == .left ? tx : -tx
                if inward > 64 && abs(tx) > abs(ty) * 0.9 {
                    Haptics.impact(.medium)
                    withAnimation(.spring(response: 0.46, dampingFraction: 0.86)) {
                        dragTranslation = .zero
                        controller.open(on: currentSide)
                    }
                    return
                }

                // 4) 同侧其它情况：松手后吸附回当前边缘，并记录新的纵向位置
                Haptics.impact(.soft)
                withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                    settings.handleY = newFraction
                    dragTranslation = .zero
                }
            }
    }

    // MARK: - 行为

    private func closePanel() {
        withAnimation(.spring(response: 0.44, dampingFraction: 0.88)) {
            controller.close()
            panelDrag = 0
        }
    }

    private func handleBack() {
        // 统一走 router.handleBack()：页面可以安装拦截器（例如外链内置浏览器先回退网页历史）
        if router.handleBack() {
            Haptics.impact(.light)
            closePanel()
        } else {
            Haptics.notify(.warning)
            env.toast.show("已在「\(moduleID.displayName)」首页，没有上一级了", symbol: "exclamationmark.circle.fill")
        }
    }
}
