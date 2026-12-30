import SwiftUI

/// 律动模块根视图：三页签 + 悬浮页签栏 + 模块专属侧边栏。
struct PulseModuleView: View {
    @EnvironmentObject private var env: AppEnvironment
    @ObservedObject var runtime: PulseRuntime

    private let theme = ModuleTheme.pulse

    var body: some View {
        ZStack(alignment: .bottom) {
            ModuleBackground(theme: theme)

            ZStack {
                ModuleTabHost(tab: .pulseDashboard) {
                    PulseDashboardView(runtime: runtime)
                }
                ModuleTabHost(tab: .pulseWorkouts) {
                    PulseWorkoutsView(runtime: runtime)
                }
                ModuleTabHost(tab: .pulseMe) {
                    PulseMeView(runtime: runtime)
                }
            }

            AuroraTabBar()
                .padding(.horizontal, 20)
                .padding(.bottom, 6)
        }
        .overlay {
            SidebarOverlay(moduleID: .pulse) {
                PulseSidebarContent(runtime: runtime)
            }
        }
        .environment(\.auroraTheme, theme)
        .tint(theme.accent)
        .onChange(of: runtime.completionMessage) { _, message in
            guard let message else { return }
            env.toast.show(message, symbol: "checkmark.circle.fill")
            runtime.completionMessage = nil
        }
    }
}
