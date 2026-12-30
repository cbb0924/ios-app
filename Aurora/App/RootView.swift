import SwiftUI

/// 应用根视图：承载当前模块、切换过渡层、轻提示、侧边栏设置弹层与切换确认弹窗。
struct RootView: View {
    @EnvironmentObject private var env: AppEnvironment

    /// 切换确认弹窗的绑定
    private var switchDialogBinding: Binding<Bool> {
        Binding(
            get: { env.pendingSwitch != nil },
            set: { newValue in
                if !newValue { env.pendingSwitch = nil }
            }
        )
    }

    var body: some View {
        ZStack {
            ModuleContainerView()

            if let info = env.switchInfo {
                ModuleSwitchOverlay(info: info)
                    .transition(.opacity)
                    .zIndex(50)
            }

            ToastOverlay()
                .zIndex(60)
        }
        .animation(.easeInOut(duration: 0.25), value: env.switchInfo)
        .preferredColorScheme(env.theme.isDark ? .dark : .light)
        .sheet(isPresented: $env.sidebarSettingsPresented) {
            SidebarSettingsSheet()
                .environmentObject(env)
                .environment(\.auroraTheme, env.theme)
                .preferredColorScheme(env.theme.isDark ? .dark : .light)
        }
        .confirmationDialog(
            env.switchConfirmTitle,
            isPresented: switchDialogBinding,
            titleVisibility: .visible
        ) {
            Button("立即切换") {
                Haptics.impact(.medium)
                env.confirmPendingSwitch()
            }
            Button("取消", role: .cancel) {
                env.pendingSwitch = nil
            }
        } message: {
            Text(env.switchConfirmMessage)
        }
        .onOpenURL { url in
            env.handleDeepLink(url)
        }
    }
}
