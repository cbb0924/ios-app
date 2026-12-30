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
                name: "陈小北",
                role: "精打细算 · 已记账 86 天",
                badge: "Vip",
                stats: [
                    ProfileStat(title: "总资产", value: runtime.shortCurrency(runtime.totalAssets)),
                    ProfileStat(title: "本月支出", value: runtime.shortCurrency(runtime.monthExpense)),
                    ProfileStat(title: "本月收入", value: runtime.shortCurrency(runtime.monthIncome))
                ]
            )
            ModuleSwitcherSection()
            SidebarSettingSection()
            preferencesCard
            syncCard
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

    // MARK: - 同步状态

    private var syncCard: some View {
        AuroraCard(padding: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 34, height: 34)
                    .background(theme.accent.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text("账户同步")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text("\(runtime.syncTip) · 最近同步 \(runtime.timeText(runtime.lastSyncedAt))")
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
