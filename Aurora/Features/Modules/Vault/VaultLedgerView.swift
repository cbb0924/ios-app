import SwiftUI

/// 账本模块 · 账单页
struct VaultLedgerView: View {
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime

    @State private var showAddSheet = false
    @State private var editingTransaction: VaultTransaction?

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

            if !runtime.transactions.isEmpty {
                Text("长按任意账单可编辑、置顶或删除")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
            }

            if runtime.transactions.isEmpty {
                AuroraCard(padding: 20) {
                    VStack(spacing: 10) {
                        Image(systemName: "doc.badge.plus")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(theme.accent)
                        Text("还没有账单记录")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("点击右上角 + 记一笔，支出和收入都可以记录，数据只保存在本机")
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else if runtime.filteredTransactions.isEmpty {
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
            AddTransactionSheet(runtime: runtime, defaultIncome: runtime.filterIndex == 2)
        }
        .sheet(item: $editingTransaction) { item in
            AddTransactionSheet(runtime: runtime, editing: item)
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
                HStack(spacing: 4) {
                    if item.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(theme.accent)
                    }
                    Text(item.title)
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(1)
                }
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
                    transactionMenuItems(item)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                        .frame(width: 28, height: 18)
                }
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .contextMenu {
            transactionMenuItems(item)
        }
    }

    @ViewBuilder
    private func transactionMenuItems(_ item: VaultTransaction) -> some View {
        Button {
            editingTransaction = item
        } label: {
            Label("编辑", systemImage: "square.and.pencil")
        }
        Button {
            runtime.toggleTransactionPin(item)
        } label: {
            Label(item.isPinned ? "取消置顶" : "置顶", systemImage: item.isPinned ? "pin.slash" : "pin")
        }
        Button(role: .destructive) {
            runtime.deleteTransaction(item)
        } label: {
            Label("删除", systemImage: "trash")
        }
    }
}

/// 记一笔 / 编辑账单弹层
struct AddTransactionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime
    let editing: VaultTransaction?

    @State private var title: String
    @State private var amountText: String
    @State private var category: VaultCategory
    @State private var isIncome: Bool
    @State private var date: Date

    init(runtime: VaultRuntime, editing: VaultTransaction? = nil, defaultIncome: Bool = false) {
        self.runtime = runtime
        self.editing = editing
        _title = State(initialValue: editing?.title ?? "")
        _amountText = State(initialValue: editing.map { Self.formatAmount($0.amount) } ?? "")
        _category = State(initialValue: editing?.category ?? (defaultIncome ? .salary : .food))
        _isIncome = State(initialValue: editing?.isIncome ?? defaultIncome)
        _date = State(initialValue: editing?.date ?? Date())
    }

    private static func formatAmount(_ value: Double) -> String {
        if value == value.rounded() {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
    }

    private var parsedAmount: Double? {
        let value = Double(amountText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let value, value > 0 else { return nil }
        return value
    }

    private var categoryOptions: [VaultCategory] {
        VaultCategory.options(isIncome: isIncome)
    }

    private var typeBinding: Binding<Int> {
        Binding(
            get: { isIncome ? 1 : 0 },
            set: { newValue in
                let income = newValue == 1
                guard income != isIncome else { return }
                isIncome = income
                let options = VaultCategory.options(isIncome: income)
                if !options.contains(category) {
                    category = options.first ?? .other
                }
            }
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        PillSelector(
                            options: ["支出", "收入"],
                            selection: typeBinding
                        )

                        AuroraTextField(placeholder: isIncome ? "名称，例如：本月工资" : "名称，例如：午餐", text: $title)
                        AuroraTextField(placeholder: "金额（元）", text: $amountText, keyboard: .decimalPad)

                        HStack {
                            Image(systemName: "calendar")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(theme.accent)
                            Text("日期")
                                .font(theme.font(.subheadline, weight: .medium))
                                .foregroundStyle(theme.textPrimary)
                            Spacer()
                            DatePicker("", selection: $date, displayedComponents: .date)
                                .labelsHidden()
                                .datePickerStyle(.compact)
                                .tint(theme.accent)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(theme.track.opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(theme.cardBorder, lineWidth: 1)
                        )

                        VStack(alignment: .leading, spacing: 8) {
                            Text(isIncome ? "收入分类" : "支出分类")
                                .font(theme.font(.caption, weight: .semibold))
                                .foregroundStyle(theme.textSecondary)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                                ForEach(categoryOptions) { item in
                                    categoryChip(item)
                                }
                            }
                        }

                        Button {
                            guard let amount = parsedAmount else { return }
                            save(amount: amount)
                        } label: {
                            Label(editing == nil ? "保存这笔记录" : "保存修改", systemImage: "checkmark.circle.fill")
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
            .navigationTitle(editing == nil ? "记一笔" : "编辑账单")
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

    private func save(amount: Double) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = trimmed.isEmpty ? category.title : trimmed
        if editing != nil {
            var updated = editing!
            updated.title = finalTitle
            updated.category = category
            updated.amount = amount
            updated.isIncome = isIncome
            updated.date = date
            runtime.updateTransaction(updated)
        } else {
            runtime.addTransaction(
                title: finalTitle,
                category: category,
                amount: amount,
                isIncome: isIncome,
                date: date
            )
        }
        dismiss()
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
