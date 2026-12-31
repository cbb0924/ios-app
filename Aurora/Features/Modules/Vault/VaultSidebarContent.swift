import SwiftUI

/// 账本模块专属的侧边栏内容
struct VaultSidebarContent: View {
    @EnvironmentObject private var router: ModuleRouter
    @EnvironmentObject private var sidebar: SidebarController
    @ObservedObject var runtime: VaultRuntime

    var body: some View {
        SidebarSection("预算管理") {
            SidebarSliderRow(
                symbol: "yensign.circle.fill",
                title: "月度预算",
                value: $runtime.monthlyBudget,
                range: 2000...20000,
                step: 500,
                valueText: runtime.shortCurrency(runtime.monthlyBudget)
            )
            SidebarInfoRow(
                symbol: "chart.pie.fill",
                title: "本月已用",
                value: "\(runtime.currency(runtime.monthExpense))（\(Int(runtime.budgetProgress * 100))%）"
            )
            SidebarToggleRow(
                symbol: "bell.badge.fill",
                title: "超支提醒",
                subtitle: "超过预算时提醒",
                isOn: $runtime.budgetAlertEnabled
            )
        }

        SidebarSection("快捷入口") {
            SidebarActionRow(
                symbol: "plus.circle.fill",
                title: "去记一笔",
                subtitle: "打开账单页新增记录",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .vaultLedger
                    }
                }
            )
            SidebarActionRow(
                symbol: "creditcard.fill",
                title: runtime.sortedAccounts.first?.name ?? "账户详情",
                subtitle: runtime.accounts.isEmpty ? "还没有账户，去资产页添加一个" : "查看账户余额与最近记录",
                action: {
                    sidebar.close()
                    if let account = runtime.sortedAccounts.first {
                        router.push(.vaultAccount(account))
                    } else {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            router.selectedTab = .vaultAssets
                        }
                    }
                }
            )
        }

        SidebarSection("运行状态") {
            SidebarInfoRow(symbol: "cpu", title: "活跃后台资源", value: "\(runtime.activeResourceCount) 项")
            SidebarInfoRow(symbol: "clock", title: "模块运行时长", value: runtime.uptimeText)
            SidebarInfoRow(symbol: "list.bullet.rectangle", title: "账单条数", value: "\(runtime.transactions.count) 条")
        }
    }
}
