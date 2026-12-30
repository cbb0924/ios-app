import SwiftUI

/// 模块页签宿主：为每个页签维护独立的导航栈。
///
/// 三个页签的视图树会同时保留（通过透明度与命中测试切换），这样切换页签时
/// 不会丢失各自的滚动位置与导航状态；侧边栏的"返回上一级"直接作用于当前页签。
struct ModuleTabHost<Root: View>: View {
    @EnvironmentObject private var router: ModuleRouter
    let tab: ModuleTab
    private let root: () -> Root

    init(tab: ModuleTab, @ViewBuilder root: @escaping () -> Root) {
        self.tab = tab
        self.root = root
    }

    var body: some View {
        let isActive = router.selectedTab == tab
        NavigationStack(path: router.binding(for: tab)) {
            root()
                .navigationDestination(for: DetailPayload.self) { payload in
                    ModuleDetailView(payload: payload)
                }
        }
        .opacity(isActive ? 1 : 0)
        .allowsHitTesting(isActive)
        .accessibilityHidden(!isActive)
        .zIndex(isActive ? 1 : 0)
    }
}
