import SwiftUI

/// 账本模块根视图：三页签 + 通栏页签栏 + 模块专属侧边栏。
struct VaultModuleView: View {
    @ObservedObject var runtime: VaultRuntime

    private let theme = ModuleTheme.vault

    var body: some View {
        ZStack(alignment: .bottom) {
            ModuleBackground(theme: theme)

            ZStack {
                ModuleTabHost(tab: .vaultAssets) {
                    VaultAssetsView(runtime: runtime)
                }
                ModuleTabHost(tab: .vaultLedger) {
                    VaultLedgerView(runtime: runtime)
                }
                ModuleTabHost(tab: .vaultMe) {
                    VaultMeView(runtime: runtime)
                }
            }

            AuroraTabBar()
        }
        .overlay {
            SidebarOverlay(moduleID: .vault) {
                VaultSidebarContent(runtime: runtime)
            }
        }
        .environment(\.auroraTheme, theme)
        .tint(theme.accent)
    }
}
