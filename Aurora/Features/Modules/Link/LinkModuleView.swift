import SwiftUI

/// 外链模块根视图：三页签（首页 / 配置 / 我的）+ 悬浮页签栏 + 模块专属侧边栏。
///
/// 进入内置浏览器页面（`.linkWeb`）时隐藏底部页签栏，让网页铺满下方空间；
/// 浏览器的后退 / 前进 / 刷新按钮放在顶部导航栏右上角，不遮挡网页内容。
struct LinkModuleView: View {
    @EnvironmentObject private var router: ModuleRouter
    @ObservedObject var runtime: LinkRuntime

    private let theme = ModuleTheme.link

    /// 当前页签是否正停留在内置浏览器页面
    private var isBrowserPresented: Bool {
        router.currentPath.contains { $0.template == .linkWeb }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ModuleBackground(theme: theme)

            ZStack {
                ModuleTabHost(tab: .linkHome) {
                    LinkHomeView(runtime: runtime)
                }
                ModuleTabHost(tab: .linkConfig) {
                    LinkConfigView(runtime: runtime)
                }
                ModuleTabHost(tab: .linkMe) {
                    LinkMeView(runtime: runtime)
                }
            }

            if !isBrowserPresented {
                AuroraTabBar()
                    .padding(.horizontal, 20)
                    .padding(.bottom, 6)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: isBrowserPresented)
        .overlay {
            SidebarOverlay(moduleID: .link) {
                LinkSidebarContent(runtime: runtime)
            }
        }
        .environment(\.auroraTheme, theme)
        .tint(theme.accent)
    }
}
