import SwiftUI

/// 外链模块根视图：三页签（首页 / 配置 / 我的）+ 悬浮页签栏 + 模块专属侧边栏。
struct LinkModuleView: View {
    @ObservedObject var runtime: LinkRuntime

    private let theme = ModuleTheme.link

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

            AuroraTabBar()
                .padding(.horizontal, 20)
                .padding(.bottom, 6)
        }
        .overlay {
            SidebarOverlay(moduleID: .link) {
                LinkSidebarContent(runtime: runtime)
            }
        }
        .environment(\.auroraTheme, theme)
        .tint(theme.accent)
    }
}
