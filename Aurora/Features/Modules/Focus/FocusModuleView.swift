import SwiftUI

/// 专注模块根视图：三页签 + 悬浮页签栏 + 模块专属侧边栏。
struct FocusModuleView: View {
    @EnvironmentObject private var router: ModuleRouter
    @ObservedObject var runtime: FocusRuntime

    private let theme = ModuleTheme.focus

    var body: some View {
        ZStack(alignment: .bottom) {
            ModuleBackground(theme: theme)

            ZStack {
                ModuleTabHost(tab: .focusHome) {
                    FocusHomeView(runtime: runtime)
                }
                ModuleTabHost(tab: .focusTasks) {
                    FocusTasksView(runtime: runtime)
                }
                ModuleTabHost(tab: .focusMe) {
                    FocusMeView(runtime: runtime)
                }
            }

            AuroraTabBar()
                .padding(.horizontal, 20)
                .padding(.bottom, 6)
        }
        .overlay {
            SidebarOverlay(moduleID: .focus) {
                FocusSidebarContent(runtime: runtime)
            }
        }
        .environment(\.auroraTheme, theme)
        .tint(theme.accent)
    }
}
