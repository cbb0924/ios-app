import Foundation

/// 侧边栏开关状态控制器（每个模块视图树各自持有一份）。
@MainActor
final class SidebarController: ObservableObject {

    /// 侧边栏面板是否展开
    @Published var isOpen = false

    /// 面板当前从哪一侧滑出
    @Published var side: SidebarSide = .left

    /// 从指定一侧展开
    func open(on side: SidebarSide) {
        self.side = side
        self.isOpen = true
    }

    /// 收起面板
    func close() {
        isOpen = false
    }

    /// 切换展开 / 收起
    func toggle(on side: SidebarSide) {
        if isOpen {
            close()
        } else {
            open(on: side)
        }
    }
}
