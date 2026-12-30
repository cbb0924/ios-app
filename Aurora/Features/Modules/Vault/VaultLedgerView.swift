import SwiftUI

/// 账本模块 · 账单页
struct VaultLedgerView: View {
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime

    @State private var showAddSheet = false

    private let filterOptions = ["全部", "支出", "收入"]

    var body: some View {
        ModulePage(
            eyebrow: "VAULT · 账单",
            title: "账单明细",
            subtitle: "本月支出 \(runtime.currency(runtime.monthExpense)) · 收入 \(runtime.currency(runtime.monthIncome))"
        ) {
            HStack(spacing: 10) {
                PillSelector(options: filterOptions, selection: $runtime.filterIndex)
                Button {
                    Haptics.impact(.light)
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(theme.onAccent)
                        .frame(width: 46, height: 46)
                        .background(theme.gradient, in: Circle())
                        .shadow(color: theme.accent.opacity(0.35), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("记一笔")
            }

            if runtime.filteredTransactions.isEmpty {
                AuroraCard(padding: 20) {
                    Text("这个筛选条件下还没有记录，点击右上角 + 记一笔吧")
                        .font(theme.font(.subheadline))
                        .foregroundStyle(theme.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
            } else {
                AuroraCard(padding: 14) {
                    VStack(spacing: 0) {
                        ForEach(runtime.filteredTransactions) { item in
                            transactionRow(item)
                            if item.id != runtime.filteredTransactions.last?.id {
                                Divider().overlay(theme.cardBorder)
                            }
                        }
                    }
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: runtime.transactions)
        .sheet(isPresented: $showAddSheet) {
            AddTransactionSheet(runtime: runtime)
        }
    }

    // MARK: - 单条账单

    private func transactionRow(_ item: VaultTransaction) -> some View {
        let tint = Color(hex: item.category.tintHex)
        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.16))
                    .frame(width: 42, height: 42)
                Image(systemName: item.category.symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                Text("\(item.category.title) · \(runtime.timeText(item.date))")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 3) {
                Text((item.isIncome ? "+" : "-") + runtime.currency(item.amount))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(item.isIncome ? theme.success : theme.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                Menu {
                    Button(role: .destructive) {
                        runtime.deleteTransaction(item)
                    } label: {
                        Label("删除记录", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                        .frame(width: 28, height: 18)
                }
            }
        }
        .padding(.vertical, 8)
    }
}

/// 记一笔弹层
struct AddTransactionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime

    @State private var title = ""
    @State private var amountText = ""
    @State private var category: VaultCategory = .food
    @State private var isIncome = false

    private var parsedAmount: Double? {
        let value = Double(amountText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let value, value > 0 else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        AuroraTextField(placeholder: "名称，例如：午餐", text: $title)
                        AuroraTextField(placeholder: "金额（元）", text: $amountText, keyboard: .decimalPad)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("分类")
                                .font(theme.font(.caption, weight: .semibold))
                                .foregroundStyle(theme.textSecondary)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                                ForEach(VaultCategory.allCases) { item in
                                    categoryChip(item)
                                }
                            }
                        }

                        HStack {
                            Text("类型")
                                .font(theme.font(.subheadline, weight: .medium))
                                .foregroundStyle(theme.textPrimary)
                            Spacer()
                            PillSelector(
                                options: ["支出", "收入"],
                                selection: Binding(
                                    get: { isIncome ? 1 : 0 },
                                    set: { isIncome = ($0 == 1) }
                                )
                            )
                            .frame(width: 160)
                        }

                        Button {
                            guard let amount = parsedAmount else { return }
                            runtime.addTransaction(
                                title: title,
                                category: category,
                                amount: amount,
                                isIncome: isIncome
                            )
                            dismiss()
                        } label: {
                            Label("保存这笔记录", systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
                        .disabled(parsedAmount == nil)
                        .opacity(parsedAmount == nil ? 0.5 : 1)
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("记一笔")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .tint(theme.accent)
        }
        .presentationDetents([.large])
    }

    private func categoryChip(_ item: VaultCategory) -> some View {
        let isSelected = item == category
        return Button {
            Haptics.selection()
            category = item
        } label: {
            VStack(spacing: 6) {
                Image(systemName: item.symbol)
                    .font(.system(size: 15, weight: .semibold))
                Text(item.title)
                    .font(theme.font(.caption2, weight: .semibold))
            }
            .foregroundStyle(isSelected ? theme.onAccent : theme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                isSelected
                    ? AnyShapeStyle(theme.gradient)
                    : AnyShapeStyle(theme.track.opacity(0.5)),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }
}
