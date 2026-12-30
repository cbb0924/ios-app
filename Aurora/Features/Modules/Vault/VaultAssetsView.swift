import SwiftUI

/// 账户卡片（横向滚动的银行卡样式）
struct VaultAccountCard: View {
    @Environment(\.auroraTheme) private var theme
    let account: VaultAccount
    let balanceText: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: account.colorHex), Color(hex: account.secondaryHex)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 130, height: 130)
                .offset(x: 140, y: -46)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(account.name)
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: account.symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                }
                Spacer(minLength: 8)
                Text(balanceText)
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(account.subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.top, 4)
            }
            .padding(16)
        }
        .frame(width: 228, height: 134)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color(hex: account.colorHex).opacity(0.35), radius: 12, x: 0, y: 8)
    }
}

/// 账本模块 · 资产页
struct VaultAssetsView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime

    /// 支出构成条目
    private struct CategoryShare: Identifiable {
        let id: String
        let category: VaultCategory
        let total: Double
        let ratio: Double
    }

    private var categoryShares: [CategoryShare] {
        let ranking = runtime.categoryRanking.prefix(4)
        let maxTotal = ranking.first?.total ?? 1
        return ranking.map { item in
            CategoryShare(
                id: item.category.rawValue,
                category: item.category,
                total: item.total,
                ratio: maxTotal > 0 ? item.total / maxTotal : 0
            )
        }
    }

    var body: some View {
        ModulePage(
            eyebrow: "VAULT · 账本",
            title: "资产总览",
            subtitle: "\(runtime.syncTip) · 更新于 \(runtime.timeText(runtime.lastSyncedAt))"
        ) {
            heroCard
            accountsSection
            budgetCard
            trendCard
            categoryCard
        }
    }

    // MARK: - 总资产卡片

    private var heroCard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x143D2F), Color(hex: 0x0A241C)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .fill(Color(hex: 0xE8C980, alpha: 0.22))
                .frame(width: 170, height: 170)
                .blur(radius: 24)
                .offset(x: 210, y: -70)
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("总资产（元）")
                        .font(theme.font(.caption, weight: .medium))
                        .foregroundStyle(Color(hex: 0xE8C980))
                    Spacer()
                    Image(systemName: "banknote.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xE8C980))
                }
                Text(runtime.currency(runtime.totalAssets))
                    .font(.system(size: 36, weight: .bold, design: .serif))
                    .foregroundStyle(Color(hex: 0xF8ECCF))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                HStack(spacing: 20) {
                    miniStat(title: "本月收入", value: runtime.currency(runtime.monthIncome, showSign: true), tint: Color(hex: 0x8FE0B8))
                    miniStat(title: "本月支出", value: runtime.currency(runtime.monthExpense, showSign: true), tint: Color(hex: 0xF3B5A8))
                    Spacer(minLength: 0)
                }
            }
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous))
        .shadow(color: Color(hex: 0x0A241C).opacity(0.35), radius: 18, x: 0, y: 10)
    }

    private func miniStat(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
                .monospacedDigit()
        }
    }

    // MARK: - 账户列表

    private var accountsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "我的账户", subtitle: "共 \(runtime.accounts.count) 个账户")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(runtime.accounts) { account in
                        Button {
                            Haptics.selection()
                            router.push(.vaultAccount(account))
                        } label: {
                            VaultAccountCard(account: account, balanceText: runtime.shortCurrency(account.balance))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 6)
            }
        }
    }

    // MARK: - 预算

    private var budgetCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("本月预算")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                    Text(runtime.isOverBudget ? "已超支" : "已用 \(Int(runtime.budgetProgress * 100))%")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(runtime.isOverBudget ? theme.danger : theme.accent)
                        .monospacedDigit()
                }
                ProgressBar(
                    value: runtime.budgetProgress,
                    height: 10,
                    colors: runtime.isOverBudget ? [theme.danger, theme.danger] : [theme.accent, theme.accentSecondary],
                    track: theme.track
                )
                HStack {
                    Text("支出 \(runtime.currency(runtime.monthExpense))")
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                    Spacer()
                    Text("预算 \(runtime.currency(runtime.monthlyBudget))")
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textTertiary)
                }
            }
        }
    }

    // MARK: - 支出趋势

    private var trendCard: some View {
        AuroraCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "近 6 个月支出", subtitle: "单位：元")
                BarChartView(
                    values: runtime.monthlySpend,
                    labels: ["3月", "4月", "5月", "6月", "7月", "8月"],
                    highlightIndex: max(0, runtime.monthlySpend.count - 1)
                )
            }
        }
    }

    // MARK: - 支出构成

    private var categoryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "支出构成", subtitle: "按分类查看全部记录")
            AuroraCard(padding: 16) {
                VStack(spacing: 12) {
                    ForEach(categoryShares) { share in
                        Button {
                            Haptics.selection()
                            router.push(.vaultCategory(share.category))
                        } label: {
                            categoryRow(share)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func categoryRow(_ share: CategoryShare) -> some View {
        let tint = Color(hex: share.category.tintHex)
        return HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.16))
                    .frame(width: 34, height: 34)
                Image(systemName: share.category.symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(share.category.title)
                        .font(theme.font(.subheadline, weight: .medium))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                    Text(runtime.currency(share.total))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                }
                ProgressBar(
                    value: share.ratio,
                    height: 6,
                    colors: [tint, tint.opacity(0.55)],
                    track: theme.track
                )
            }
        }
        .contentShape(Rectangle())
    }
}
