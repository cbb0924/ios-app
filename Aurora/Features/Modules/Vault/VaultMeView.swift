import SwiftUI

/// 账本模块 · 我的页签
struct VaultMeView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime

    var body: some View {
        ModulePage(
            eyebrow: "VAULT · 我的",
            title: "我的",
            subtitle: "管理模块、侧边栏与记账偏好"
        ) {
            ProfileHeaderCard(
                name: "我的账本",
                role: "已记账 \(runtime.recordDays) 天 · 共 \(runtime.transactions.count) 笔",
                badge: "Lv.\(1 + runtime.transactions.count / 10)",
                stats: [
                    ProfileStat(title: "总资产", value: runtime.shortCurrency(runtime.totalAssets)),
                    ProfileStat(title: "本月支出", value: runtime.shortCurrency(runtime.monthExpense)),
                    ProfileStat(title: "本月收入", value: runtime.shortCurrency(runtime.monthIncome))
                ]
            )
            ModuleSwitcherSection()
            LaunchPreferenceSection()
            SidebarSettingSection()
            preferencesCard
            dataCard
            DataBackupCard(
                module: .vault,
                summary: "\(runtime.transactions.count) 笔账单 · \(runtime.accounts.count) 个账户 · 预算 \(runtime.shortCurrency(runtime.monthlyBudget))",
                exportData: { try runtime.makeBackupData() },
                importData: { try runtime.restoreBackup($0) }
            )
            ChangelogEntryCard { router.push(.changelog()) }
            aboutCard
        }
    }

    // MARK: - 记账偏好

    private var preferencesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "记账偏好")
            AuroraCard(padding: 16) {
                VStack(spacing: 12) {
                    SidebarSliderRow(
                        symbol: "yensign.circle.fill",
                        title: "月度预算",
                        value: $runtime.monthlyBudget,
                        range: 2000...20000,
                        step: 500,
                        valueText: runtime.shortCurrency(runtime.monthlyBudget)
                    )
                    Divider().overlay(theme.cardBorder)
                    SidebarToggleRow(
                        symbol: "bell.badge.fill",
                        title: "超支提醒",
                        subtitle: "本月支出超过预算时提醒我",
                        isOn: $runtime.budgetAlertEnabled
                    )
                }
            }
        }
    }

    // MARK: - 本地数据

    private var dataCard: some View {
        AuroraCard(padding: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 34, height: 34)
                    .background(theme.accent.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text("本地数据")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text("\(runtime.insightTip) · 最近保存 \(runtime.timeText(runtime.lastSavedAt))")
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - 关于

    private var aboutCard: some View {
        Button {
            router.push(.about(.vault))
        } label: {
            AuroraCard(padding: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    Text("关于 \(ModuleID.vault.displayName)")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
