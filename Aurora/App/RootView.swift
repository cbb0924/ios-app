import SwiftUI

/// 应用根视图：承载当前模块、切换过渡层、轻提示、侧边栏设置弹层与切换确认弹窗。
struct RootView: View {
    @EnvironmentObject private var env: AppEnvironment

    var body: some View {
        ZStack {
            ModuleContainerView()

            if let target = env.pendingSwitch {
                ModuleSwitchConfirmDialog(
                    from: env.activeModule,
                    target: target,
                    message: env.switchConfirmMessage,
                    onCancel: {
                        withAnimation(.easeOut(duration: 0.2)) {
                            env.pendingSwitch = nil
                        }
                    },
                    onConfirm: {
                        Haptics.impact(.medium)
                        env.confirmPendingSwitch()
                    }
                )
                .zIndex(40)
                .transition(.opacity)
            }

            if let info = env.switchInfo {
                ModuleSwitchOverlay(info: info)
                    .transition(.opacity)
                    .zIndex(50)
            }

            ToastOverlay()
                .zIndex(60)
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.86), value: env.pendingSwitch)
        .animation(.easeInOut(duration: 0.25), value: env.switchInfo)
        .preferredColorScheme(env.theme.isDark ? .dark : .light)
        .sheet(isPresented: $env.sidebarSettingsPresented) {
            SidebarSettingsSheet()
                .environmentObject(env)
                .environment(\.auroraTheme, env.theme)
                .preferredColorScheme(env.theme.isDark ? .dark : .light)
        }
        .onOpenURL { url in
            env.handleDeepLink(url)
        }
    }
}
