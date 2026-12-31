import SwiftUI

/// 分类详情：该分类的支出占比与全部记录
struct VaultCategoryDetail: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme
    let referenceID: String

    @State private var editingItem: VaultTransaction?

    private var runtime: VaultRuntime? { env.runtime as? VaultRuntime }
    private var category: VaultCategory { VaultCategory(rawValue: referenceID) ?? .other }
    private var items: [VaultTransaction] {
        runtime?.transactions(in: category) ?? []
    }
    private var total: Double {
        runtime?.total(for: category) ?? 0
    }
    private var share: Double {
        guard let runtime, runtime.monthExpense > 0 else { return 0 }
        return min(1, total / runtime.monthExpense)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AuroraCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 16) {
                        ZStack {
                            RingProgressView(
                                progress: share,
                                lineWidth: 10,
                                colors: [theme.accent, theme.accentSecondary],
                                track: theme.track
                            )
                            .frame(width: 92, height: 92)
                            VStack(spacing: 0) {
                                Text("\(Int(share * 100))%")
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundStyle(theme.textPrimary)
                                    .monospacedDigit()
                                Text("占比")
                                    .font(theme.font(.caption2))
                                    .foregroundStyle(theme.textTertiary)
                            }
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Image(systemName: category.symbol)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Color(hex: category.tintHex))
                                Text(category.title)
                                    .font(.system(size: 19, weight: .bold, design: theme.fontDesign))
                                    .foregroundStyle(theme.textPrimary)
                            }
                            Text(runtime?.currency(total) ?? "¥0.00")
                                .font(.system(size: 26, weight: .bold, design: .serif))
                                .foregroundStyle(theme.textPrimary)
                            Text("共 \(items.count) 笔记录")
                                .font(theme.font(.caption))
                                .foregroundStyle(theme.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }

            AuroraCard(padding: 14) {
                VStack(spacing: 0) {
                    if items.isEmpty {
                        Text("还没有这个分类的记录")
                            .font(theme.font(.subheadline))
                            .foregroundStyle(theme.textSecondary)
                            .padding(.vertical, 18)
                    } else {
                        ForEach(items) { item in
                            row(item)
                                .contentShape(Rectangle())
                                .contextMenu {
                                    Button {
                                        editingItem = item
                                    } label: {
                                        Label("编辑", systemImage: "square.and.pencil")
                                    }
                                    Button {
                                        runtime?.toggleTransactionPin(item)
                                    } label: {
                                        Label(item.isPinned ? "取消置顶" : "置顶", systemImage: item.isPinned ? "pin.slash" : "pin")
                                    }
                                    Button(role: .destructive) {
                                        runtime?.deleteTransaction(item)
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                            if item.id != items.last?.id {
                                Divider().overlay(theme.cardBorder)
                            }
                        }
                    }
                }
            }
        }
        .sheet(item: $editingItem) { item in
            if let runtime {
                AddTransactionSheet(runtime: runtime, editing: item)
            }
        }
    }

    private func row(_ item: VaultTransaction) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    if item.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(theme.accent)
                    }
                    Text(item.title)
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                }
                Text(runtime?.timeText(item.date) ?? "")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
            }
            Spacer(minLength: 6)
            Text((item.isIncome ? "+" : "-") + (runtime?.currency(item.amount) ?? "¥0.00"))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(item.isIncome ? theme.success : theme.textPrimary)
                .monospacedDigit()
        }
        .padding(.vertical, 9)
    }
}

/// 账户详情：账户卡片 + 本月收支 + 最近记录
struct VaultAccountDetail: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme
    let referenceID: String

    private var runtime: VaultRuntime? { env.runtime as? VaultRuntime }
    private var account: VaultAccount? {
        runtime?.account(withID: referenceID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let account, let runtime {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: account.colorHex), Color(hex: account.secondaryHex)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Circle()
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 180, height: 180)
                        .offset(x: 200, y: -70)
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(account.name)
                                    .font(.system(size: 18, weight: .bold, design: .serif))
                                    .foregroundStyle(.white)
                                Text(account.subtitle)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.7))
                            }
                            Spacer()
                            Image(systemName: account.symbol)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.9))
                        }
                        Text(runtime.currency(account.balance))
                            .font(.system(size: 34, weight: .bold, design: .serif))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("账户余额")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(20)
                }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: Color(hex: account.colorHex).opacity(0.35), radius: 16, x: 0, y: 10)

                HStack(spacing: 12) {
                    StatTile(
                        title: "本月支出",
                        value: runtime.shortCurrency(runtime.monthExpense),
                        unit: "",
                        symbol: "arrow.up.right.circle.fill",
                        tint: theme.danger
                    )
                    StatTile(
                        title: "本月收入",
                        value: runtime.shortCurrency(runtime.monthIncome),
                        unit: "",
                        symbol: "arrow.down.left.circle.fill",
                        tint: theme.success
                    )
                }

                AuroraCard(padding: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "最近记录", subtitle: "最近 4 笔账单")
                        if recentItems.isEmpty {
                            Text("还没有账单记录")
                                .font(theme.font(.subheadline))
                                .foregroundStyle(theme.textSecondary)
                                .padding(.vertical, 10)
                        } else {
                            ForEach(recentItems) { item in
                                HStack(spacing: 10) {
                                    ZStack {
                                        Circle()
                                            .fill(Color(hex: item.category.tintHex).opacity(0.16))
                                            .frame(width: 34, height: 34)
                                        Image(systemName: item.category.symbol)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(Color(hex: item.category.tintHex))
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.title)
                                            .font(theme.font(.subheadline, weight: .medium))
                                            .foregroundStyle(theme.textPrimary)
                                            .lineLimit(1)
                                        Text("\(item.category.title) · \(runtime.timeText(item.date))")
                                            .font(theme.font(.caption2))
                                            .foregroundStyle(theme.textTertiary)
                                    }
                                    Spacer(minLength: 6)
                                    Text((item.isIncome ? "+" : "-") + runtime.currency(item.amount))
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundStyle(item.isIncome ? theme.success : theme.textPrimary)
                                        .monospacedDigit()
                                }
                            }
                        }
                    }
                }
            } else {
                AuroraCard {
                    Text("账户不存在或已被删除")
                        .font(theme.font(.subheadline))
                        .foregroundStyle(theme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
        }
    }

    private var recentItems: [VaultTransaction] {
        guard let runtime else { return [] }
        return Array(
            runtime.transactions
                .sorted { lhs, rhs in
                    if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
                    return lhs.date > rhs.date
                }
                .prefix(4)
        )
    }
}
